---
task_id: "TASK-015"
feature: "F002"
title: "chat/history: lưu và phục hồi lịch sử"
depends_on: ["TASK-009"]
worktree_branch: "agent/task-015"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/chat/history.lua"
    - "tests/chat_history_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-015 — chat/history: lưu và phục hồi lịch sử

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/chat/history.lua`
- `tests/chat_history_spec.lua`

## Mục tiêu
Hiện thực `chat/history.lua` đúng hợp đồng `design.md` (mục Chat). Dùng `shiba.store.fsio` (`write_atomic`, đọc) và `vim.uv`/`vim.fn.glob`; không viết tay logic ghi nguyên tử khác.
- Test trên thư mục tạm: lưu 3 lượt rồi `load` trả đúng thứ tự `seq`, văn bản nguyên vẹn (kể cả có dòng `<!-- ... -->` trong thân, nhiều dòng trống, ký tự Unicode tiếng Việt, không có `\n` cuối), `status`/`ts` khớp.
- Lượt `status="stopped"` và `"error"` còn nguyên sau khi tải lại.
- Tệp tên sai (`abc.md`), tệp rỗng, tệp thiếu dòng đầu → bỏ qua, `warnings` có `chat.restore.skipped` kèm tên tệp; phần còn lại vẫn tải.
- `next_seq({})` = 1; sau 3 lượt = 4. `feature` chứa `/` hoặc `..` bị từ chối `(nil, err)` (không ghi ra ngoài thư mục chat).
- Không để tệp `.tmp` sau khi lưu.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B7). Không file nào ngoài danh sách bị đổi.
