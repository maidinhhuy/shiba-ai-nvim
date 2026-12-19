---
task_id: "TASK-005"
feature: "F001"
title: "config, keymaps, setup"
depends_on: ["TASK-001", "TASK-004"]
worktree_branch: "agent/task-005"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/init.lua"
    - "lua/shiba/config.lua"
    - "lua/shiba/keymaps.lua"
    - "lua/shiba/notify.lua"
    - "plugin/shiba.lua"
    - "tests/config_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-005 — config, keymaps, setup

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước, test phải chạy headless và không dùng mạng.

## Đọc trước
- `docs/PRD.md` (đặc biệt §4 và FR liên quan), `docs/ARCHITECTURE.md` §3–§5 (quy tắc nhất quán).
- `docs/features/F001-skeleton/design.md`.

## File được phép sửa
- `lua/shiba/init.lua`
- `lua/shiba/config.lua`
- `lua/shiba/keymaps.lua`
- `lua/shiba/notify.lua`
- `plugin/shiba.lua`
- `tests/config_spec.lua`

## Mục tiêu
- `config.defaults`: `leader_prefix='<leader>S'`, `locale=nil`, `provider='claude'`, `timeout_ms=120000`, `ascii=false`, `keys` (bảng hành động → hậu tố: new=`n`, workspace=`w`, mockup=`m`, files=`f`, approve=`a`, reopen=`u`, rerun=`r`, close=`q`).
- `shiba.setup(opts)` gộp sâu `opts` lên mặc định, kiểm kiểu, áp locale cho `i18n`, đăng ký phím toàn cục **chỉ dạng `<leader>S…`** qua `keymaps.lua`.
- `keymaps.buffer_local(buf, maps)` tiện ích cho phím đơn trong buffer nomodifiable; không có phím đơn toàn cục.
- `notify.lua` bọc `vim.notify` dùng khoá i18n.
- `plugin/shiba.lua`: tải lười, không chạy `setup` nếu người dùng chưa gọi; định nghĩa lệnh `:Shiba` rỗng ở mức nền (sẽ mở rộng ở feature sau).
- Test: mặc định, ghi đè một phím, tiền tố khác, kiểu sai bị từ chối, không phím đơn toàn cục (quét `nvim_get_keymap`).

## Tiêu chí nghiệm thu
- Mọi phím toàn cục bắt đầu bằng tiền tố cấu hình; ghi đè được từng phím.
- Kiểu cấu hình sai trả lỗi có khoá i18n, không ném lỗi thô.
