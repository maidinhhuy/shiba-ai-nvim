---
task_id: "TASK-017"
feature: "F002"
title: "chat/session: gửi, dừng, chạy lại, phục hồi, dòng Đề xuất"
depends_on: ["TASK-009", "TASK-011", "TASK-012", "TASK-013", "TASK-014", "TASK-015", "TASK-016"]
worktree_branch: "agent/task-017"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/chat/session.lua"
    - "tests/chat_session_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-017 — chat/session: gửi, dừng, chạy lại, phục hồi, dòng Đề xuất

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/chat/session.lua`
- `tests/chat_session_spec.lua`

## Mục tiêu
Hiện thực `chat/session.lua` đúng hợp đồng `design.md` (mục Chat/session), nối `chat.buffers`, `chat.history`, `providers.context`, `providers.run_turn`, `proposal.parser`, `proposal.validate`. `root` là thư mục gốc repo; lịch sử ở `<root>/.shiba`.
- Test với `proc.set_backend(proc.fake_backend{...})` phát lại stream S-1 (đọc 27 dòng từ `tests/fixtures/stream-S1.jsonl`); trả lại backend thật sau mỗi test. Tạo repo tạm bằng `vim.fn.tempname()` có sẵn `a.txt` (nội dung `hello`).
- `send("sửa a.txt")`: log có header `user` và `ai`, văn bản AI đầy đủ, `history` lưu 2 lượt `ok`; lượt AI có khối `diff path=a.txt` + `new-file path=notes.txt` hợp lệ → có một dòng Đề xuất `chat.proposal.pending` với `2 file (+2 −1)` (tính theo `summarize` của văn bản fixture: kiểm đúng số nhận được, không bịa); `on_item` trên dòng đó gọi `notify` với `chat.proposal.no_diff`.
- Đang bận: `send` lần hai → thông báo `chat.busy`, không thêm lượt. Tin nhắn rỗng/chỉ khoảng trắng → bỏ qua.
- `stop()` giữa chừng (dùng backend giả có độ trễ hoặc `kill` ngay sau dòng text đầu): lượt AI lưu `status="stopped"`, phần đã stream còn trong log, dòng `chat.status.stopped`, và có thể `send` tiếp ngay sau đó.
- Lỗi: script giả có `result.is_error` → log hiện `chat.status.error`; lượt AI lưu `status="error"`. Timeout (mã 124) → `chat.status.timeout`. Thiếu CLI (`executable_check` giả `false`) → thông báo `error.provider.missing`, log không treo ở trạng thái bận.
- Khối đề xuất sai (đường dẫn `../x`, hoặc khối không đóng) → dòng `chat.proposal.rejected` kèm lý do (dùng `i18n.t(err.key, err.detail)`), **không** có dòng `chat.proposal.pending`.
- `rerun()`: chạy lại tin nhắn người dùng cuối, thay lượt `ai` cuối (history vẫn đúng 2 lượt, không nhân đôi `user`); chưa có lượt nào → `chat.rerun.none`.
- Đóng rồi `open` lại (cùng repo tạm): log phục hồi đúng các lượt, tệp hỏng bị bỏ qua kèm `chat.restore.skipped`; lượt cũ `stopped/error` hiển thị đúng nhãn trạng thái.
- Prompt gửi đi chứa tin nhắn hiện tại và lịch sử (kiểm bằng cách bắt `cmd` trong backend giả); `@a.txt` đưa nội dung `hello` vào prompt, `@.env` thì không.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B9). Không file nào ngoài danh sách bị đổi.
