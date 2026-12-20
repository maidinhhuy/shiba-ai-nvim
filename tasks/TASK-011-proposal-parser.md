---
task_id: "TASK-011"
feature: "F002"
title: "proposal/parser: tách khối đề xuất"
depends_on: ["TASK-009"]
worktree_branch: "agent/task-011"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/proposal/parser.lua"
    - "tests/proposal_parser_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-011 — proposal/parser: tách khối đề xuất

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/proposal/parser.lua`
- `tests/proposal_parser_spec.lua`

## Mục tiêu
Hiện thực `proposal/parser.lua` đúng hợp đồng `design.md` (mục Đề xuất): `parse(text)` và `summarize(blocks)`. Thuần.
- Test các ca: một `diff` + một `new-file` (lấy văn bản ghép từ lượt trả lời trong S-1: dùng nội dung cụ thể viết thẳng trong test, không đọc fixture jsonl); văn bản không có khối nào (`blocks={}`, `prose` nguyên văn); khối ` ```lua ` thường nằm trong `prose` và không thành khối đề xuất; khối `diff` không đóng → lỗi `proposal.unclosed` và **không** trả khối nào; `diff` thiếu `path=` → `proposal.bad_block`; `new-file` có nhiều dòng; `mockup-op` được nhận diện (`kind="mockup-op"`, `path=nil`); hai khối cùng `path` tính một file trong `summarize`.
- Đếm `added/removed`: bỏ qua dòng `+++`/`---`/`@@`; dòng ngữ cảnh (bắt đầu khoảng trắng) không tính.
- Ca đối kháng: rào ` ``` ` nằm trong thân khối (ví dụ dòng ` ```` ` 4 dấu hoặc rào có thụt đầu dòng) không được đóng khối sớm; văn bản có `\r\n`; `path=` chứa khoảng trắng ở cuối bị cắt; văn bản rất dài (≥ 1 MB) chạy dưới 1 giây.
- Lưu ý: khối chỉ mở bằng rào đứng **đầu dòng** đúng ba backtick.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B3). Không file nào ngoài danh sách bị đổi.
