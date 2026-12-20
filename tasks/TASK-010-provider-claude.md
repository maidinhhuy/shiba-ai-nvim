---
task_id: "TASK-010"
feature: "F002"
title: "providers/claude: dựng lệnh và phân tích stream"
depends_on: ["TASK-009"]
worktree_branch: "agent/task-010"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/providers/claude.lua"
    - "tests/provider_claude_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-010 — providers/claude: dựng lệnh và phân tích stream

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/providers/claude.lua`
- `tests/provider_claude_spec.lua`

## Mục tiêu
Hiện thực `providers/claude.lua` đúng hợp đồng trong `design.md` (mục Provider): `build_cmd(prompt)` và `parse_stream_line(line)`. Thuần: không gọi `vim.api`/`vim.system`.
- Test dùng `tests/fixtures/stream-S1.jsonl` (đã có, 27 dòng): đọc từng dòng, đưa qua `parse_stream_line`, ghép các sự kiện `text`; kết quả phải bằng đúng văn bản AI trả lời (bắt đầu ` ```diff path=a.txt `, chứa ` ```new-file path=notes.txt `). Có đúng một sự kiện `done` với `ok=true`, `reason="completed"`.
- Test dòng JSON hỏng, dòng rỗng, `thinking_delta`, `signature_delta`, `assistant`, `system/init` → `nil`.
- Test `result` với `is_error=true` → `{type="done", ok=false, error=<chuỗi không rỗng>}` (tự dựng dòng JSON trong test).
- Test `rate_limit_event` có `rate_limit_info.status="allowed"` → `nil`; `"rejected"` (hoặc khác `allowed`) → `{type="rate_limit", status="rejected", resets_at=<số>}`. Dùng `vim.json.decode` (có sẵn), bắt lỗi bằng `pcall`.
- `build_cmd` trả bảng đúng thứ tự cờ như trong `design.md`, prompt là một phần tử duy nhất dù chứa khoảng trắng, xuống dòng, dấu nháy.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B1, B2). Không file nào ngoài danh sách bị đổi.
