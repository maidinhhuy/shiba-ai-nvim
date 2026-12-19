# Spike S-1 — Provider không-ghi (claude CLI)

Ngày: 2026-12-19 · `claude` 2.1.353 · thư mục thử: thư mục tạm rỗng chứa `a.txt` ("hello").

## Kết quả: ĐẠT

Lệnh:
```
claude -p "<prompt>" --tools "" --setting-sources "" --strict-mcp-config \
  --no-session-persistence --output-format stream-json --verbose \
  --include-partial-messages < /dev/null
```
- `system/init` báo `tools: []` và `mcp_servers: []` → Provider **không có công cụ nào**, không MCP.
- Prompt yêu cầu "tạo notes.txt và sửa a.txt": AI **trả văn bản** gồm khối ` ```diff path=a.txt ` (unified diff hợp lệ) và ` ```new-file path=notes.txt `; sau lần chạy `a.txt` vẫn `hello` và không có `notes.txt` → **không ghi được file**.
- Stream: `stream_event` với `message_start`, `content_block_delta/text_delta` (văn bản), `thinking_delta` (bỏ qua), `message_stop`; kết thúc bằng `result` có `is_error`, `duration_ms`, `usage`, `total_cost_usd`, `permission_denials`. Plugin chỉ cần ghép `text_delta`, tách khối khi gặp rào ``` hoàn chỉnh, và đọc `result.is_error`/`terminal_reason` để báo lỗi.
- Fixture: `stream-fixture.jsonl` (đã ẩn đường dẫn). Dùng cho test phát lại của v0.1 (AC-1).

## Lưu ý cho design
1. **Luôn `< /dev/null`** hoặc truyền prompt qua stdin có chủ đích; nếu không CLI đợi 3 s và cảnh báo.
2. **`--setting-sources ""` + `--strict-mcp-config`** để không nạp hook/MCP/CLAUDE.md của người dùng làm đổi hành vi (và để không rò rỉ cấu hình). `--bare` không dùng được nếu người dùng đăng nhập OAuth (chỉ nhận `ANTHROPIC_API_KEY`).
3. Ngữ cảnh do **plugin dựng và đưa vào prompt** (Provider không đọc được file): áp danh sách chặn `.env*`, khoá, `*.pem` trước khi gửi.
4. Thời gian một lượt đơn giản ≈ 2,4 s; có sự kiện `rate_limit_event` cần xử lý (FR-9).
5. Chưa kiểm: lượt dài, prompt injection trong tài liệu (khối đề xuất giả), huỷ giữa stream bằng SIGINT, model khác `claude`. Việc này thuộc design/test.

## Định dạng đề xuất (chốt cho design)
- ` ```diff path=<relpath> ` unified diff; ` ```new-file path=<relpath> ` nội dung nguyên file; ` ```mockup-op ` một mảng JSON.
- Mỗi op mockup: `{ "op": "upsert-screen", "id": str, "title": str, "route": str, "device": "desktop|mobile|tablet", "html": str }`, `{ "op": "patch-screen", "id": str, "find": str, "replace": str }`, `{ "op": "delete-screen", "id": str }`, `{ "op": "link-flow", "from": str, "to": str, "label": str }`, `{ "op": "unlink-flow", "from": str, "to": str }`. `id` khớp `^[a-z0-9_-]{1,40}$`; phần còn lại validate theo kiểu; thừa trường → từ chối.
- Khối không đóng, `path` ngoài allow-list, hoặc JSON sai schema → từ chối **nguyên lượt đề xuất**.
