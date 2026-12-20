---
task_id: "TASK-029"
feature: "F004"
title: "ui/confirm và ui/statusline"
depends_on: ["TASK-026", "TASK-027", "TASK-028"]
worktree_branch: "agent/task-029"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/ui/confirm.lua"
    - "lua/shiba/ui/statusline.lua"
    - "tests/confirm_statusline_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-029 — ui/confirm và ui/statusline

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F004-feature-gates/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F004-feature-gates/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §4.1, §5; các module hiện có liên quan: `lua/shiba/store/state.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/notify.lua`, `lua/shiba/i18n/init.lua`.

## File được phép sửa
- `lua/shiba/ui/confirm.lua`
- `lua/shiba/ui/statusline.lua`
- `tests/confirm_statusline_spec.lua`

## Mục tiêu
Hiện thực `ui/confirm.lua` và `ui/statusline.lua` đúng hợp đồng (mục `ui/confirm.lua, ui/statusline.lua, ui/workspace.lua`).
- `confirm.ask(text, cb)`: bơm `vim.ui.input` giả trong test: `"y"`,`"Y"` → `cb(true)`; `""`, `"n"`, `"N"`, `"yes"`, `nil` (huỷ) → `cb(false)`; `cb` gọi **đúng một lần**; prompt chứa `gate.confirm.prompt` (`[y/N]`); văn bản nhiều dòng được hiển thị trước prompt (qua `vim.notify` hoặc nối vào prompt; ghi rõ lựa chọn trong mã).
- `statusline.chip(status, ascii)`: đủ 5 trạng thái ở cả Unicode và ASCII; chip luôn có **chữ** kèm ký hiệu (không chỉ ký hiệu). `segment`: `F004 · prd · chờ duyệt`, `F004 · mockup · đang làm`, `F004 · prd · lệch`, đã đóng → `F004 · đã đóng`, không Feature → `statusline.none`.
- `current_segment(root)`: dựng repo tạm bằng `store.features.create`, rồi duyệt/mở lại qua `core.feature` + `state.save` để kiểm chuỗi từng giai đoạn (có tệp `prd.md` trong thư mục Feature → `chờ duyệt`); thư mục không có `.shiba` → chuỗi `statusline.none`; `state.json` hỏng → trả chuỗi rỗng, **không ném lỗi**; cấu hình `ascii=true` đọc từ `shiba.config.get()`.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (D6). Không file nào ngoài danh sách bị đổi.
