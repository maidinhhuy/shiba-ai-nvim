---
task_id: "TASK-018"
feature: "F002"
title: "Nối vào plugin: lệnh, phím, tài liệu, e2e"
depends_on: ["TASK-017"]
worktree_branch: "agent/task-018"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/init.lua"
    - "lua/shiba/config.lua"
    - "lua/shiba/keymaps.lua"
    - "plugin/shiba.lua"
    - "README.md"
    - "tests/config_spec.lua"
    - "tests/e2e_chat_spec.lua"
    - "tests/wiring_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-018 — Nối vào plugin: lệnh, phím, tài liệu, e2e

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/init.lua`
- `lua/shiba/config.lua`
- `lua/shiba/keymaps.lua`
- `plugin/shiba.lua`
- `README.md`
- `tests/config_spec.lua`
- `tests/e2e_chat_spec.lua`
- `tests/wiring_spec.lua`

## Mục tiêu
Nối Chat vào plugin để dùng được thật.
- `config.lua`: thêm `keys.chat = "c"` (mặc định; `<leader>Sc`). Cập nhật `tests/config_spec.lua` cho khớp (vẫn không có phím đơn toàn cục).
- `plugin/shiba.lua`: `:Shiba` có `nargs="*"` và hoàn thành `chat`, `close`, `rerun`. `:Shiba chat` mở Chat; `:Shiba close`, `:Shiba rerun`. Lệnh không biết → thông báo ngắn (dùng khoá i18n sẵn có, ví dụ `error.unknown`). Vẫn **tải lười** (không `require` module nặng khi nạp plugin).
- `init.lua`: sau `setup`, đăng ký hành động qua `keymaps.register_action`: `chat` → mở Chat (root = thư mục làm việc `vim.fn.getcwd()`, feature `F000`), `close` → đóng, `rerun` → chạy lại. Nếu người dùng chưa `setup` mà gõ `:Shiba chat` thì dùng cấu hình mặc định (đừng lỗi).
- Đặt thông báo `chat.opened` khi mở lần đầu.
- `README.md`: thêm mục "Dùng thử" (cài bằng lazy.nvim, `setup`, `:Shiba chat`, các phím, `claude` phải đăng nhập, lưu ý mỗi lượt tốn token thật, Chat chưa áp được đề xuất).
- `tests/e2e_chat_spec.lua`: trong nvim headless, `setup{}`, đặt backend giả phát lại S-1, gọi `vim.cmd("Shiba chat")`, đặt văn bản vào input rồi gọi hành động gửi (mô phỏng `<CR>` Normal bằng `vim.api.nvim_feedkeys` hoặc `vim.cmd("normal \r")` trong cửa sổ input), chờ `vim.wait` đến khi log có dòng `chat.proposal.pending`; sau đó `<leader>Sq` đóng, `<leader>Sc` mở lại thấy lịch sử; `<leader>Sr` chạy lại. Một test `:Shiba chat` khi `claude` bị coi là thiếu → thông báo, không ném lỗi.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B10). Không file nào ngoài danh sách bị đổi.
