---
task_id: "TASK-023"
feature: "F003"
title: "chat/history: lưu trạng thái duyệt"
depends_on: ["TASK-019"]
worktree_branch: "agent/task-023"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/chat/history.lua"
    - "tests/chat_review_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-023 — chat/history: lưu trạng thái duyệt

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không bao giờ chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F003-diff-review/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F003-diff-review/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán) và các module hiện có liên quan: `lua/shiba/proposal/*.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/chat/*.lua`, `lua/shiba/keymaps.lua`.

## File được phép sửa
- `lua/shiba/chat/history.lua`
- `tests/chat_review_spec.lua`

## Mục tiêu
Thêm `save_review(root, feature, seq, map)` và `load_review(root, feature, seq)` vào `chat/history.lua` đúng hợp đồng (mục "Lịch sử và Chat"). **Không đổi hành vi hiện có** của `save_turn`/`load`/`next_seq`; test cũ trong `tests/chat_history_spec.lua` phải vẫn xanh.
- Tệp `<root>/chat/<feature>/NNNN-review.json` (`NNNN` = `seq` 4 chữ số), ghi bằng `fsio.write_atomic`, giá trị `{["1:1"]="applied", ...}` mã hoá bằng `vim.json.encode`. `load_review`: không có tệp → `{}`; JSON hỏng hoặc không phải bảng → `{}`; chỉ giữ giá trị `"applied"`/`"rejected"`.
- `load` (phục hồi lượt) **phải bỏ qua** tệp `*-review.json` **mà không** sinh cảnh báo `chat.restore.skipped`.
- `feature` chứa `/` hoặc `..` → `(nil, err)` như `save_turn`. Không để tệp `.tmp`.
- Test: vòng tròn lưu/đọc; ghi đè; seq khác nhau độc lập; JSON hỏng; tệp review không lẫn vào danh sách lượt và không tạo cảnh báo; khoá lạ bị loại.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (C6). Không file nào ngoài danh sách bị đổi.
