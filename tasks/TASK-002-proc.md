---
task_id: "TASK-002"
feature: "F001"
title: "proc.run và backend giả"
depends_on: ["TASK-001"]
worktree_branch: "agent/task-002"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/proc.lua"
    - "tests/proc_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-002 — proc.run và backend giả

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước, test phải chạy headless và không dùng mạng.

## Đọc trước
- `docs/PRD.md` (đặc biệt §4 và FR liên quan), `docs/ARCHITECTURE.md` §3–§5 (quy tắc nhất quán).
- `docs/features/F001-skeleton/design.md`.

## File được phép sửa
- `lua/shiba/proc.lua`
- `tests/proc_spec.lua`

## Mục tiêu
Hiện thực `proc.run(cmd, opts, on_done)` bọc `vim.system` (cmd là bảng chuỗi, không qua shell).
- `opts = {cwd, stdin, timeout, on_stdout}`; `on_stdout(line)` nhận từng **dòng hoàn chỉnh** (đệm phần dở), `on_done({code, signal, stderr})`.
- Mọi callback chạm UI chạy qua `vim.schedule`.
- Trả handle có `kill()`; `timeout` hết thì `code == 124`.
- `proc.set_backend(b)` cho test; `proc.fake_backend(script)` phát lại `{stdout_lines, stderr, code}`.
- Lỗi không chạy được lệnh trả `(nil, {code='spawn', key='error.proc.spawn', detail=...})`, không ném lỗi.
- Test: lệnh thật `echo`, timeout (`sleep`), kill, đệm dòng dở, backend giả.

## Tiêu chí nghiệm thu
- Đủ test cho echo, timeout=124, kill, đệm dòng, backend giả, lỗi spawn.
- Không gọi `:wait()` trong mã production.
