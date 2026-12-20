---
task_id: "TASK-014"
feature: "F002"
title: "providers/init: run_turn với tiến trình thật và giả"
depends_on: ["TASK-009", "TASK-010"]
worktree_branch: "agent/task-014"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/providers/init.lua"
    - "lua/shiba/proc.lua"
    - "tests/provider_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-014 — providers/init: run_turn với tiến trình thật và giả

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**. Chỉ dùng khoá i18n có trong `docs/features/F002-chat-slice/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F002-chat-slice/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên và kiểu trả về**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán), các module hiện có liên quan trong `lua/shiba/`.

## File được phép sửa
- `lua/shiba/providers/init.lua`
- `lua/shiba/proc.lua`
- `tests/provider_spec.lua`

## Mục tiêu
Hiện thực `providers/init.lua`: `run_turn(prompt, opts, h)` đúng hợp đồng `design.md`. Dùng `providers.claude` và `proc.run`; đọc `config.get().provider`/`timeout_ms` nếu `opts.timeout_ms` không có.
- Test bằng `proc.set_backend(proc.fake_backend{stdout_lines = <27 dòng của tests/fixtures/stream-S1.jsonl>, code = 0})` (nhớ trả lại backend thật ở cuối mỗi test): `on_text` nhận các đoạn theo thứ tự, ghép lại bằng `res.text`; `on_done` đúng một lần với `status="ok"`, `duration_ms` số.
- Dòng `result` có `is_error=true` → `status="error"` kèm `error`. Sự kiện `rate_limit` bị từ chối → `status="error"`, `error` nêu nguyên nhân giới hạn. Mã thoát ≠ 0 mà không có `result` → `status="error"` với `stderr` trong `error`.
- `handle.kill()` trước khi xong → `status="stopped"`, `res.text` giữ phần đã nhận. Mã thoát 124 → `status="timeout"`.
- Lệnh `claude` không tồn tại: kiểm `vim.fn.executable("claude")` **trước**; khi không có → `(nil, err)` với `key="error.provider.missing"`. Test bằng cách đặt `opts.executable_check = function() return false end` (tham số kiểm tra bơm vào để test).
- **Kiểm stdin:** thêm một test dùng tiến trình thật `{"sh","-c","cat; echo done"}` qua `proc.run` mà **không** truyền `stdin`; nó phải kết thúc trong < 2 giây (nghĩa là stdin không treo). Nếu test này treo/đỏ thì sửa `lua/shiba/proc.lua` (được phép sửa) để mặc định đóng stdin khi `opts.stdin == nil`, **không** làm hỏng test hiện có trong `tests/proc_spec.lua`. Prompt luôn đi qua argv, không qua stdin (xem S-1 mục "Lưu ý 1").

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (B6). Không file nào ngoài danh sách bị đổi.
