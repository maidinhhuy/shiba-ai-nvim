---
task_id: "TASK-012"
feature: "F002"
title: "proposal/validate: allow-list đường dẫn"
depends_on: ["TASK-009", "TASK-011"]
worktree_branch: "agent/task-012"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/proposal/validate.lua"
    - "tests/proposal_validate_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-012 — proposal/validate: allow-list đường dẫn

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/proposal/validate.lua`
- `tests/proposal_validate_spec.lua`

## Mục tiêu
Hiện thực `proposal/validate.lua` đúng hợp đồng `design.md`: `check(blocks, root, realpath)`. Thuần; `realpath` do người gọi bơm vào (test dùng hàm giả, và một test dùng `vim.uv.fs_realpath` thật trên thư mục tạm `vim.fn.tempname()` có symlink).
- Test: đường dẫn hợp lệ (`lua/a.lua`, `docs/x.md`); rỗng; tuyệt đối (`/etc/passwd`); `../x`; `a/../../x`; `.git/config`; `.shiba/state.json`; `./.git/hooks/x`; `a/./.git/x` không bị chặn nhầm (chỉ thành phần đầu `.git`/`.shiba` bị chặn, nhưng kiểm cả sau chuẩn hoá `./`); symlink trong repo trỏ ra ngoài → `path_outside`; `new-file` vào thư mục chưa tồn tại dưới repo → hợp lệ (dùng cha gần nhất tồn tại); khối `mockup-op` bỏ qua; một khối xấu trong nhiều khối → cả lượt `false` kèm khối xấu trong `detail`.
- Khoá lỗi: `proposal.err.path_outside` hoặc `proposal.err.path_forbidden`.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B4). Không file nào ngoài danh sách bị đổi.
