---
task_id: "TASK-024"
feature: "F003"
title: "chat/session: mở Diff từ dòng đề xuất, phục hồi dòng đề xuất"
depends_on: ["TASK-020", "TASK-021", "TASK-022", "TASK-023"]
worktree_branch: "agent/task-024"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/chat/session.lua"
    - "tests/chat_diff_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-024 — chat/session: mở Diff từ dòng đề xuất, phục hồi dòng đề xuất

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không bao giờ chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F003-diff-review/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F003-diff-review/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán) và các module hiện có liên quan: `lua/shiba/proposal/*.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/chat/*.lua`, `lua/shiba/keymaps.lua`.

## File được phép sửa
- `lua/shiba/chat/session.lua`
- `tests/chat_diff_spec.lua`

## Mục tiêu
Nối Diff vào `chat/session.lua` (mục "Lịch sử và Chat"). Giữ nguyên mọi hành vi F002 (test cũ `tests/chat_session_spec.lua` có thể cần chỉnh nhỏ nếu `on_item` đổi: được phép sửa **chỉ** phần test về `chat.proposal.no_diff`, đặt trong `tests/chat_diff_spec.lua` thay vì sửa file test cũ nếu có thể; nếu bắt buộc phải sửa file test cũ thì báo trong ghi chú commit — nhưng file đó không nằm trong danh sách được sửa, nên hãy làm cho test cũ vẫn xanh bằng cách giữ khoá `chat.proposal.no_diff` được dùng khi **không** dựng được plan).
- `on_item` của dòng đề xuất: `apply.plan(root, item.blocks, env)`; lỗi → thông báo lỗi, không mở view. Thành công: `restore_states(plan, history.load_review(...))`, rồi `diffview.open(plan, ops)` với `ops.accept = apply.accept` (bọc `env`), `ops.reject = apply.reject`, `ops.on_change` = `history.save_review(export_states)` + thêm một dòng đề xuất mới ở cuối log theo `counts` (`chat.proposal.partial` khi còn hunk chờ và đã duyệt ≥ 1, `chat.proposal.reviewed` khi hết hunk chờ), `ops.on_close` = lưu lần cuối. Nếu đề xuất có khối `mockup-op`, thông báo `diff.note.mockup_op` một lần khi mở.
- Phục hồi: khi `open` lại từ lịch sử, mỗi lượt `ai` có `status="ok"` mà parse/validate ra đề xuất → thêm đúng **một** dòng đề xuất cho lượt đó, nội dung theo `counts` (sau `restore_states` từ `load_review`): chưa duyệt gì → `chat.proposal.pending`; một phần → `chat.proposal.partial`; hết chờ → `chat.proposal.reviewed`. Đề xuất bị từ chối (đường dẫn xấu) hiện `chat.proposal.rejected` như trước.
- API mới `M.open_last_proposal()`: mở Diff cho đề xuất gần nhất trong phiên; không có → `notify chat.diff.none`. Khi đang `busy` vẫn mở được (đọc, không ảnh hưởng stream).
- Test (Provider giả phát lại S-1, repo tạm có `a.txt`=`hello`): gửi → dòng `pending` (2 file); gọi `on_item` → có tab Diff; mô phỏng `a` trên hunk `a.txt` → `a.txt` thành `hi`, `notes.txt` **chưa** tạo; `r` trên hunk `new-file` → `notes.txt` không tạo; `q` → về tab chat; log có dòng `reviewed 1 chấp nhận, 1 từ chối`; đóng/mở lại phiên → dòng đề xuất là `reviewed` (không phải `pending`) và `a.txt` vẫn `hi`; sửa `a.txt` bằng tay giữa chừng rồi `a` → bị bỏ, đĩa không đổi; `open_last_proposal` khi chưa có → `chat.diff.none`.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (C6, C7). Không file nào ngoài danh sách bị đổi.
