---
task_id: "TASK-006"
feature: "F001"
title: "checkhealth shiba"
depends_on: ["TASK-002", "TASK-005"]
worktree_branch: "agent/task-006"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/health.lua"
    - "tests/health_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-006 — checkhealth shiba

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước, test phải chạy headless và không dùng mạng.

## Đọc trước
- `docs/PRD.md` (đặc biệt §4 và FR liên quan), `docs/ARCHITECTURE.md` §3–§5 (quy tắc nhất quán).
- `docs/features/F001-skeleton/design.md`.

## File được phép sửa
- `lua/shiba/health.lua`
- `tests/health_spec.lua`

## Mục tiêu
`require('shiba.health').check()` dùng `vim.health.start/ok/warn/error`.
- Mỗi phụ thuộc một hàm kiểm riêng nhận `proc` (để test bằng backend giả): Neovim ≥ 0.10 (`vim.fn.has('nvim-0.10')`), `claude` (`--version`), `mockup-studio` (`help`), `git`, `docs/` được git theo dõi (`git ls-files docs`), `.shiba/` ghi được.
- Thiếu `claude`/`mockup-studio` là `error` kèm gợi ý cài; `docs/` chưa theo dõi là `warn`.
- Hàm kiểm trả `{level, msg, advice}`; `check()` chỉ in. Test kiểm hàm, không kiểm giao diện.

## Tiêu chí nghiệm thu
- Mỗi phụ thuộc có test đủ/thiếu bằng backend giả.
- Thông báo qua `i18n`.
