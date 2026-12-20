---
task_id: "TASK-016"
feature: "F002"
title: "chat/buffers: log, ô nhập, phím, stream"
depends_on: ["TASK-009"]
worktree_branch: "agent/task-016"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/chat/buffers.lua"
    - "lua/shiba/ui/hl.lua"
    - "tests/chat_buffers_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-016 — chat/buffers: log, ô nhập, phím, stream

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/chat/buffers.lua`
- `lua/shiba/ui/hl.lua`
- `tests/chat_buffers_spec.lua`

## Mục tiêu
Hiện thực `chat/buffers.lua` đúng hợp đồng `design.md` (mục Chat/buffers) và `ui/hl.lua` (định nghĩa group `ShibaRole`, `ShibaItem`, `ShibaErr`, `ShibaDim` bằng `nvim_set_hl` với `link` tới group chuẩn `Title`, `Underlined`, `DiagnosticError`, `Comment`, có `default = true`).
- Dùng `shiba.keymaps.buffer_local` cho phím log (log là buffer `nomodifiable`); ô nhập modifiable nên đặt phím bằng `vim.keymap.set` buffer-local, ghi chú trong mã vì sao đây là ngoại lệ có chủ đích (PRD FR-8).
- Test trong nvim headless (tạo cửa sổ thật): `open` tạo đúng hai buffer tên `shiba://chat/F000` và `.../input`, log `nomodifiable` và `filetype=shibachat`, input cho sửa; không có phím đơn **toàn cục** (`nvim_get_keymap` không tăng); phím của log nằm `buffer=1`; gọi `open` lần hai cùng feature dùng lại cùng buffer.
- `append_turn_header`, `append_text` (stream: nối vào dòng cuối khi chưa có `\n`; nhiều đoạn nhỏ cho cùng văn bản như một lần), `append_item` (một dòng, `<CR>` trên dòng đó gọi `handlers.on_item` với đúng `item`; trên dòng thường thì không gọi).
- Không cướp con trỏ: đặt con trỏ log ở dòng 1 khi đã có > 20 dòng rồi append → con trỏ vẫn ở dòng 1; đặt ở dòng cuối → theo dõi dòng cuối. Log không bao giờ để `modifiable` sau khi hàm trả về (kể cả khi có lỗi bên trong: dùng `pcall`).
- `]u`/`[u` nhảy đúng giữa các header lượt (mô phỏng bằng `vim.cmd("normal ]u")`). `<CR>` ở Normal trong input gọi `on_send` với đúng văn bản (nhiều dòng nối `\n`); `<CR>` ở Insert xuống dòng, không gọi `on_send`. `<C-c>` ở Normal gọi `on_stop`. `clear_input`, `close` đóng cửa sổ và `is_open` trả `false`.
- Winbar: log hiện `chat.hint.log` (và `chat.status.running` khi `view_busy(view,true)`), input hiện `chat.hint.input`.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B8). Không file nào ngoài danh sách bị đổi.
