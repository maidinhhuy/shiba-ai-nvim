---
task_id: "TASK-031"
feature: "F004"
title: "ui/workspace: panel Feature và Steps"
depends_on: ["TASK-026", "TASK-028", "TASK-029"]
worktree_branch: "agent/task-031"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/ui/workspace.lua"
    - "tests/workspace_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-031 — ui/workspace: panel Feature và Steps

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F004-feature-gates/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F004-feature-gates/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §4.1, §5; các module hiện có liên quan: `lua/shiba/store/state.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/notify.lua`, `lua/shiba/i18n/init.lua`.

## File được phép sửa
- `lua/shiba/ui/workspace.lua`
- `tests/workspace_spec.lua`

## Mục tiêu
Hiện thực `ui/workspace.lua` đúng hợp đồng (mục `ui/confirm.lua, ui/statusline.lua, ui/workspace.lua`). Dùng `ui/statusline.chip` cho chip, `store.features`, `store.state`, `core.feature.display_status`, `keymaps.buffer_local`.
- Test (nvim headless, repo tạm): chưa có Feature → hiện `feature.none` và panel Steps trống (không ném lỗi); có Feature → dòng Feature `F001 · slug — tiêu đề`; 6 dòng Steps theo thứ tự, mỗi dòng có chip + tên Bước (`step.*` i18n) + trạng thái; Bước `stale` hiện lý do (`ws.reason.reopened`/`ws.reason.drift`); Bước hiện tại đang `working` có `prd.md` → hiện `chờ duyệt`; `ascii=true` đổi chip sang ASCII.
- Buffer `shiba://ws`: `nomodifiable`, `buftype=nofile`, `filetype=shibaws`; phím `a u c n s q` là buffer-local (`nvim_get_keymap` toàn cục không tăng); mỗi phím gọi đúng handler (`on_approve`, `on_reopen`, `on_chat`, `on_new`, `on_switch`) và `q` đóng; `refresh(view)` vẽ lại theo state mới trên đĩa; `open` lần hai dùng lại buffer; log/nội dung chỉ ghi qua một hàm bật `modifiable` tạm rồi tắt (kể cả khi lỗi, dùng `pcall`); winbar hiện `ws.hint`.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (D6). Không file nào ngoài danh sách bị đổi.
