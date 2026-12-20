---
task_id: "TASK-013"
feature: "F002"
title: "providers/context: dựng prompt và chặn file nhạy cảm"
depends_on: ["TASK-009"]
worktree_branch: "agent/task-013"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/providers/context.lua"
    - "tests/provider_context_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-013 — providers/context: dựng prompt và chặn file nhạy cảm

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/providers/context.lua`
- `tests/provider_context_spec.lua`

## Mục tiêu
Hiện thực `providers/context.lua` đúng hợp đồng `design.md` (mục Provider): `build(args)` và `is_sensitive(relpath)`. Thuần: không đọc đĩa (dùng `args.read_file`).
- `@path` trong `message` (token bắt đầu `@`, theo sau là đường dẫn không có khoảng trắng; bỏ dấu câu cuối như `.,;:)`) được mở rộng: nội dung đưa vào prompt trong khối có tiêu đề `### Tệp: <path>`. File nhạy cảm → không đọc, ghi `notes` `context.blocked`; đọc lỗi → `context.missing`; file > 100000 byte → cắt và `context.truncated`. Giữ nguyên `@path` trong tin nhắn hiển thị.
- Chống thoát: `@../x`, `@/etc/passwd`, `@.git/config`, `@.shiba/...` đều bị chặn (`context.blocked`), **không** gọi `read_file` cho chúng.
- Test `is_sensitive` cho từng mẫu trong `design.md` kèm ca đối chứng (`environment.md`, `keyboard.lua`, `docs/key-notes.md` **không** bị chặn).
- Test giới hạn: 30 lượt lịch sử → chỉ 10 lượt cuối; lượt dài bị cắt ≤ 4000 ký tự; tổng ≤ 200000 byte (cắt lịch sử cũ trước, tin nhắn hiện tại luôn còn nguyên).
- Prompt chứa hướng dẫn hệ thống đúng ý `design.md` (có chuỗi ` ```diff path= ` và ` ```new-file path= ` trong phần hướng dẫn, nói rõ không có công cụ).

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B5). Không file nào ngoài danh sách bị đổi.
