#!/usr/bin/env python3
"""
Production-grade Local Agent Harness (100+ tasks):
- Parse Task Contracts (Markdown + YAML Frontmatter với depends_on)
- Validate DAG (chặn cycle & thiếu dependency)
- SQLite State Persistence (hỗ trợ Ctrl+C và chạy lại để Resume)
- Dynamic Scope Locking (không chạy song song 2 task đụng chung allowed_write)
- Worker Pool (git worktree độc lập + Scope Guard + Verification Loop)
- Continuous Merge Queue (asyncio.Lock -> rebase -> merge --no-ff vào integration branch)
- Cascade Blocking (task cha FAILED -> tự động BLOCK toàn bộ nhánh con)
"""

import asyncio
import fnmatch
import json
import os
import shutil
import sqlite3
import sys
from collections import defaultdict, deque
from pathlib import Path
from typing import Any
import yaml

# ================= CẤU HÌNH =================
CONTRACTS_DIR = Path("./tasks")               # Thư mục chứa các file TASK-*.md
WORKTREES_DIR = Path("./.worktrees")          # Thư mục chứa git worktree tạm
STATE_DB = Path("./.harness_state.db")        # File SQLite lưu trạng thái resume
INTEGRATION_BRANCH = "feat/epic-integration"  # Nhánh gom code cuốn chiếu
BASE_BRANCH = "main"                          # Nhánh gốc tạo integration branch
MAX_CONCURRENCY = 4                           # Số worker agy chạy song song tối đa
# Mỗi worker đang chạy giữ 1 "slot" => CARGO_TARGET_DIR riêng (slot0..N). Dùng chung 1 target giữa các worktree
# khiến binary test bị ghi đè lẫn nhau (cùng hash) => verify sai. Task nối tiếp trong cùng slot vẫn tái dùng dependency.
CARGO_TARGET_ROOT = Path.home() / ".cache" / "shiba-ai-nvim-target"  # không dùng cho Lua, giữ để không đổi mã harness

# Lệnh gọi worker (claude headless -p). Dự án Lua: cho phép make/nvim/test/ls/cat/grep; chặn git ghi (harness tự commit).
# LƯU Ý (E-H8/E-H11 sẽ sửa): bước merge còn chạy checkout/reset --hard trong working tree chính của repo này.
# Không làm việc trực tiếp trong repo này khi harness đang chạy.
AGY_CMD = (
    'claude -p "$(cat {prompt_file})" --permission-mode acceptEdits --strict-mcp-config '
    "--allowedTools 'Bash(make:*),Bash(nvim:*),Bash(test:*),Bash(ls:*),Bash(cat:*),Bash(grep:*)' "
    "--disallowedTools 'Bash(git commit:*),Bash(git add:*),Bash(git push:*),Bash(git reset:*),Bash(git checkout:*),Bash(git rebase:*),Bash(git merge:*)'"
)

# Lệnh kiểm tra nhanh sau khi merge vào nhánh integration (để rỗng [] nếu muốn bỏ qua)
POST_MERGE_VERIFY_CMDS: list[str] = [
    # "npm run typecheck",
]
# ============================================


# ---------------- 1. SQLITE STATE STORE ----------------
class StateStore:
    def __init__(self, db_path: Path):
        self.conn = sqlite3.connect(db_path)
        self.conn.row_factory = sqlite3.Row
        self._init_schema()

    def _init_schema(self) -> None:
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS tasks (
                task_id TEXT PRIMARY KEY,
                status TEXT NOT NULL,
                attempts INTEGER DEFAULT 0,
                branch TEXT,
                last_error TEXT,
                updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                started_at TIMESTAMP DEFAULT NULL,
                finished_at TIMESTAMP DEFAULT NULL
            )
        """)
        # DB tạo bởi bản cũ chưa có hai cột thời gian chạy
        columns = {r["name"] for r in self.conn.execute("PRAGMA table_info(tasks)")}
        for name in ("started_at", "finished_at"):
            if name not in columns:
                self.conn.execute(f"ALTER TABLE tasks ADD COLUMN {name} TIMESTAMP DEFAULT NULL")
        self.conn.commit()

    def sync_contracts(self, contracts: dict[str, dict[str, Any]]) -> None:
        """Đồng bộ task mới vào DB và reset các task bị kẹt RUNNING (do crash/Ctrl+C) về PENDING."""
        cur = self.conn.cursor()
        for tid, c in contracts.items():
            branch = c["meta"].get("worktree_branch", f"agent/{tid.lower()}")
            cur.execute(
                "INSERT OR IGNORE INTO tasks (task_id, status, branch) VALUES (?, 'PENDING', ?)",
                (tid, branch),
            )
        # Nếu lần trước bị ngắt đột ngột, chuyển RUNNING -> PENDING để chạy lại
        cur.execute("UPDATE tasks SET status = 'PENDING' WHERE status = 'RUNNING'")
        self.conn.commit()

    def set_status(self, task_id: str, status: str, attempts: int | None = None, error: str | None = None) -> None:
        sets = ["status=?", "last_error=?", "updated_at=CURRENT_TIMESTAMP"]
        params: list[Any] = [status, error]
        if attempts is not None:
            sets.append("attempts=?")
            params.append(attempts)
        # attempts=0 là mở đầu một lượt chạy; retry trong lượt giữ nguyên started_at
        if status == "RUNNING" and attempts == 0:
            sets += ["started_at=CURRENT_TIMESTAMP", "finished_at=NULL"]
        elif status in ("MERGED", "FAILED"):
            sets.append("finished_at=CURRENT_TIMESTAMP")
        self.conn.execute(f"UPDATE tasks SET {', '.join(sets)} WHERE task_id=?", (*params, task_id))
        self.conn.commit()

    def get_all_statuses(self) -> dict[str, str]:
        rows = self.conn.execute("SELECT task_id, status FROM tasks").fetchall()
        return {r["task_id"]: r["status"] for r in rows}

    def summary(self) -> dict[str, int]:
        rows = self.conn.execute("SELECT status, COUNT(*) as cnt FROM tasks GROUP BY status").fetchall()
        return {r["status"]: r["cnt"] for r in rows}


# ---------------- 2. PARSE & DAG VALIDATION ----------------
def load_contracts(contracts_dir: Path) -> dict[str, dict[str, Any]]:
    contracts: dict[str, dict[str, Any]] = {}
    for f in sorted(contracts_dir.glob("*.md")):
        raw = f.read_text(encoding="utf-8")
        if not raw.startswith("---"):
            raise ValueError(f"{f.name}: Thiếu YAML frontmatter")
        parts = raw.split("---", 2)
        if len(parts) < 3:
            raise ValueError(f"{f.name}: YAML frontmatter không hợp lệ")
        meta = yaml.safe_load(parts[1])
        tid = meta["task_id"]
        if tid in contracts:
            raise ValueError(f"Trùng task_id: {tid}")
        meta.setdefault("depends_on", [])
        contracts[tid] = {"file": f, "meta": meta, "body": parts[2].strip()}
    return contracts


def validate_dag(contracts: dict[str, dict[str, Any]]) -> dict[str, list[str]]:
    """Kiểm tra dependency tồn tại và phát hiện vòng lặp (cycle). Trả về đồ thị children."""
    in_degree: dict[str, int] = {tid: 0 for tid in contracts}
    children: dict[str, list[str]] = defaultdict(list)

    for tid, c in contracts.items():
        for dep in c["meta"]["depends_on"]:
            if dep not in contracts:
                raise ValueError(f"[{tid}] phụ thuộc vào task không tồn tại: '{dep}'")
            children[dep].append(tid)
            in_degree[tid] += 1

    # Kahn's algorithm phát hiện cycle
    q = deque([tid for tid, deg in in_degree.items() if deg == 0])
    visited = 0
    while q:
        curr = q.popleft()
        visited += 1
        for nxt in children[curr]:
            in_degree[nxt] -= 1
            if in_degree[nxt] == 0:
                q.append(nxt)

    if visited != len(contracts):
        raise ValueError("❌ Phát hiện vòng lặp phụ thuộc (Cycle) trong DAG!")

    print(f"✅ DAG hợp lệ: {len(contracts)} tasks, không có cycle.")
    return children


# ---------------- 3. SHELL & GIT HELPERS ----------------
async def run_shell(cmd: str, cwd: Path, env: dict[str, str] | None = None) -> tuple[int, str, str]:
    proc = await asyncio.create_subprocess_shell(
        cmd,
        cwd=str(cwd),
        env=env,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    stdout, stderr = await proc.communicate()
    return (
        proc.returncode or 0,
        stdout.decode("utf-8", errors="replace").strip(),
        stderr.decode("utf-8", errors="replace").strip(),
    )


async def ensure_integration_branch(repo_root: Path) -> None:
    """Đảm bảo nhánh integration tồn tại để gom code cuốn chiếu."""
    code, _, _ = await run_shell(f'git rev-parse --verify "{INTEGRATION_BRANCH}"', repo_root)
    if code != 0:
        c2, _, err = await run_shell(
            f'git branch "{INTEGRATION_BRANCH}" "{BASE_BRANCH}"', repo_root
        )
        if c2 != 0:
            raise RuntimeError(f"Không thể tạo nhánh {INTEGRATION_BRANCH}: {err}")
        print(f"🌿 Đã tạo nhánh integration mới: {INTEGRATION_BRANCH} từ {BASE_BRANCH}")


async def setup_worktree(repo_root: Path, branch: str, wt_path: Path) -> None:
    """Tạo worktree từ commit MỚI NHẤT của INTEGRATION_BRANCH."""
    if wt_path.exists():
        await run_shell(f'git worktree remove --force "{wt_path}"', repo_root)
        shutil.rmtree(wt_path, ignore_errors=True)
    await run_shell(f'git branch -D "{branch}"', repo_root)

    code, _, err = await run_shell(
        f'git worktree add -b "{branch}" "{wt_path}" "{INTEGRATION_BRANCH}"',
        repo_root,
    )
    if code != 0:
        raise RuntimeError(f"Lỗi tạo worktree {branch}: {err}")


async def cleanup_worktree(repo_root: Path, wt_path: Path) -> None:
    if wt_path.exists():
        await run_shell(f'git worktree remove --force "{wt_path}"', repo_root)
        shutil.rmtree(wt_path, ignore_errors=True)


async def check_scope_guard(wt_path: Path, allowed_patterns: list[str]) -> list[str]:
    # -uall: liệt kê từng file trong thư mục mới chưa theo dõi (nếu không git gộp thành "dir/" và guard báo nhầm)
    code, out, _ = await run_shell("git status --porcelain -uall", wt_path)
    if code != 0 or not out:
        return []
    violations = []
    for line in out.splitlines():
        # run_shell() đã .strip() toàn bộ output nên dòng đầu có thể mất dấu cách ' M path' -> 'M path'.
        changed = line[2:].lstrip().strip('"')
        if changed.startswith(".harness_prompt_"):
            continue
        if not any(fnmatch.fnmatch(changed, pat) or changed == pat for pat in allowed_patterns):
            violations.append(changed)
    return violations


async def revert_violations(wt_path: Path, violations: list[str]) -> None:
    for f in violations:
        fp = wt_path / f
        code, _, _ = await run_shell(f'git ls-files --error-unmatch "{f}"', wt_path)
        if code == 0:
            await run_shell(f'git checkout -- "{f}"', wt_path)
        elif fp.exists():
            if fp.is_dir() and not fp.is_symlink():
                shutil.rmtree(fp, ignore_errors=True)  # thư mục untracked (vd .serena/) không unlink được trên macOS
            else:
                fp.unlink()


async def run_verifications(wt_path: Path, commands: list[str], env: dict[str, str] | None = None) -> tuple[bool, str]:
    for cmd in commands:
        code, out, err = await run_shell(cmd, wt_path, env)
        if code != 0:
            return False, f"Command failed: `{cmd}` (exit {code})\nSTDOUT:\n{out}\nSTDERR:\n{err}"
    return True, "OK"


# ---------------- 4. DAG ORCHESTRATOR ----------------
class HarnessOrchestrator:
    def __init__(self, repo_root: Path, contracts: dict[str, dict[str, Any]], children: dict[str, list[str]], store: StateStore):
        self.repo_root = repo_root
        self.contracts = contracts
        self.children = children
        self.store = store
        self.merge_lock = asyncio.Lock()
        self.active_files: set[str] = set()  # Khóa file đang được worker khác sửa
        self.running_tasks: set[asyncio.Task] = set()
        self.slots: asyncio.Queue[int] = asyncio.Queue()
        for i in range(MAX_CONCURRENCY):
            self.slots.put_nowait(i)

    def _get_allowed_files(self, tid: str) -> set[str]:
        return {str(Path(p)) for p in self.contracts[tid]["meta"].get("scope", {}).get("allowed_write", [])}

    def _cascade_block(self, failed_tid: str) -> None:
        """Đánh dấu BLOCKED cho toàn bộ task con phụ thuộc vào failed_tid."""
        q = deque(self.children.get(failed_tid, []))
        statuses = self.store.get_all_statuses()
        while q:
            child = q.popleft()
            if statuses.get(child) == "PENDING":
                self.store.set_status(child, "BLOCKED", error=f"Blocked by parent {failed_tid}")
                statuses[child] = "BLOCKED"
                print(f"⛔ [{child}] -> BLOCKED (do task cha {failed_tid} thất bại)")
                q.extend(self.children.get(child, []))

    def _pick_ready_tasks(self, free_slots: int) -> list[str]:
        """Chọn các task PENDING đã đủ điều kiện depends_on == MERGED và không đụng file đang chạy."""
        if free_slots <= 0:
            return []
        statuses = self.store.get_all_statuses()
        picked: list[str] = []

        for tid, c in self.contracts.items():
            if len(picked) >= free_slots:
                break
            if statuses.get(tid) != "PENDING":
                continue
            deps = c["meta"]["depends_on"]
            if not all(statuses.get(d) == "MERGED" for d in deps):
                continue

            req_files = self._get_allowed_files(tid)
            if req_files & self.active_files:
                continue  # Đang có worker khác sửa trùng file, đợi lượt sau

            self.active_files.update(req_files)
            picked.append(tid)
        return picked

    async def _merge_into_integration(self, tid: str, branch: str, wt_path: Path) -> tuple[bool, str]:
        """Continuous Merge Queue được bảo vệ bởi asyncio.Lock."""
        async with self.merge_lock:
            print(f"🔀 [{tid}] Đang vào Merge Queue -> {INTEGRATION_BRANCH}...")
            # 1. Rebase nhánh worker lên commit mới nhất của integration
            code, _, err = await run_shell(f'git rebase "{INTEGRATION_BRANCH}"', wt_path)
            if code != 0:
                await run_shell("git rebase --abort", wt_path)
                return False, f"Rebase conflict với {INTEGRATION_BRANCH}:\n{err}"

            # 2. Chuyển repo chính sang INTEGRATION_BRANCH và merge --no-ff
            c_co, _, err_co = await run_shell(f'git checkout "{INTEGRATION_BRANCH}"', self.repo_root)
            if c_co != 0:
                return False, f"Không thể checkout {INTEGRATION_BRANCH}: {err_co}"

            c_m, _, err_m = await run_shell(
                f'git merge --no-ff "{branch}" -m "merge({tid}): integrate {branch}"',
                self.repo_root,
            )
            if c_m != 0:
                await run_shell("git merge --abort", self.repo_root)
                return False, f"Merge conflict:\n{err_m}"

            # 3. Post-merge verification (build/typecheck toàn cục nếu có cấu hình)
            if POST_MERGE_VERIFY_CMDS:
                ok, log = await run_verifications(self.repo_root, POST_MERGE_VERIFY_CMDS)
                if not ok:
                    await run_shell("git reset --hard HEAD~1", self.repo_root)
                    return False, f"Post-merge verification failed (đã rollback):\n{log}"

            return True, "Merged successfully"

    async def _run_worker(self, tid: str) -> None:
        contract = self.contracts[tid]
        meta = contract["meta"]
        branch = meta.get("worktree_branch", f"agent/{tid.lower()}")
        max_retries = int(meta.get("max_retries", 3))
        allowed_write = meta.get("scope", {}).get("allowed_write", [])
        verify_cmds = meta.get("verification", {}).get("commands", [])
        wt_path = WORKTREES_DIR / tid
        slot = await self.slots.get()
        env = {**os.environ, "CARGO_TARGET_DIR": str(CARGO_TARGET_ROOT / f"slot{slot}")}

        self.store.set_status(tid, "RUNNING", attempts=0)
        print(f"🚀 [{tid}] Bắt đầu trên worktree '{branch}'")

        try:
            await setup_worktree(self.repo_root, branch, wt_path)
            feedback = ""

            for attempt in range(1, max_retries + 1):
                self.store.set_status(tid, "RUNNING", attempts=attempt)
                prompt_content = contract["body"]
                if feedback:
                    prompt_content += (
                        f"\n\n# RETRY FEEDBACK (Attempt {attempt})\n"
                        f"Sửa triệt để lỗi sau và KHÔNG đụng file ngoài `allowed_write`:\n```\n{feedback}\n```"
                    )

                prompt_file = wt_path / f".harness_prompt_{attempt}.md"
                prompt_file.write_text(prompt_content, encoding="utf-8")

                # 1. Gọi agy
                code, _, err = await run_shell(AGY_CMD.format(prompt_file=prompt_file.name), wt_path, env)
                if code != 0:
                    feedback = f"agy exited with {code}:\n{err}"
                    print(f"⚠️  [{tid}] agy crash (attempt {attempt}), retry...")
                    continue

                # 2. Scope Guard
                violations = await check_scope_guard(wt_path, allowed_write)
                if violations:
                    await revert_violations(wt_path, violations)
                    feedback = f"SCOPE_VIOLATION: Đã sửa file ngoài allowed_write: {violations}. Đã revert."
                    print(f"🛑 [{tid}] Vi phạm scope: {violations}, retry...")
                    continue

                # 3. Verification Gate
                passed, verify_log = await run_verifications(wt_path, verify_cmds, env)
                if not passed:
                    feedback = verify_log
                    print(f"❌ [{tid}] Verify fail (attempt {attempt}), retry...")
                    continue

                # 4. Commit trên worktree
                for p in wt_path.glob(".harness_prompt_*.md"):
                    p.unlink(missing_ok=True)
                await run_shell("git add -A", wt_path)
                await run_shell(f'git commit -m "feat({tid}): {meta.get("title", "done")}"', wt_path)

                # 5. Đẩy vào Continuous Merge Queue
                merged, merge_msg = await self._merge_into_integration(tid, branch, wt_path)
                if merged:
                    self.store.set_status(tid, "MERGED", attempts=attempt, error=None)
                    await cleanup_worktree(self.repo_root, wt_path)
                    print(f"✅ [{tid}] MERGED thành công sau {attempt} lần thử.")
                    return
                else:
                    feedback = merge_msg
                    print(f"🔥 [{tid}] Merge Queue reject (attempt {attempt}): {merge_msg[:120]}")
                    # Reset commit tạm để agent sửa conflict/lỗi trên lần retry tới
                    await run_shell("git reset --soft HEAD~1", wt_path)

            # Hết lượt retry -> FAILED & Cascade BLOCK
            self.store.set_status(tid, "FAILED", attempts=max_retries, error=feedback[:1000])
            print(f"💀 [{tid}] FAILED sau {max_retries} lần thử.")
            self._cascade_block(tid)

        except Exception as e:
            self.store.set_status(tid, "FAILED", error=str(e))
            print(f"💀 [{tid}] Lỗi hệ thống: {e}")
            self._cascade_block(tid)
        finally:
            self.active_files.difference_update(self._get_allowed_files(tid))
            self.slots.put_nowait(slot)

    async def run(self) -> None:
        await ensure_integration_branch(self.repo_root)
        WORKTREES_DIR.mkdir(exist_ok=True)

        while True:
            free_slots = MAX_CONCURRENCY - len(self.running_tasks)
            ready = self._pick_ready_tasks(free_slots)

            for tid in ready:
                t = asyncio.create_task(self._run_worker(tid))
                self.running_tasks.add(t)
                t.add_done_callback(self.running_tasks.discard)

            if not self.running_tasks:
                break  # Không còn task nào đang chạy và cũng không còn task nào ready

            await asyncio.wait(self.running_tasks, return_when=asyncio.FIRST_COMPLETED)

        print("\n================ TỔNG KẾT HARNESS ================")
        print(json.dumps(self.store.summary(), indent=2, ensure_ascii=False))


# ---------------- 5. ENTRYPOINT ----------------
async def main() -> None:
    repo_root = Path.cwd()
    if not (repo_root / ".git").exists():
        print("❌ Chạy script từ thư mục gốc của Git repository.")
        sys.exit(1)

    contracts = load_contracts(CONTRACTS_DIR)
    if not contracts:
        print(f"❌ Không tìm thấy file .md nào trong {CONTRACTS_DIR}/")
        sys.exit(1)

    children = validate_dag(contracts)
    store = StateStore(STATE_DB)
    store.sync_contracts(contracts)

    orchestrator = HarnessOrchestrator(repo_root, contracts, children, store)
    await orchestrator.run()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\n⏸️  Đã tạm dừng Harness. Chạy lại `python3 harness.py` để Resume từ SQLite.")
