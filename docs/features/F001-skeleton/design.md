# F001 — Khung plugin · Design

Theo `docs/architecture/shiba-ai-nvim.md` §2–§6. Điểm riêng của feature này:

- **Test runner tự viết** (`tests/run.lua`): nạp `tests/*_spec.lua`, cung cấp `describe/it/assert_eq/assert_truthy`, thoát mã khác 0 khi có test đỏ; chạy bằng `nvim --headless -u tests/minimal_init.lua -l tests/run.lua`. Lý do: không phụ thuộc mạng/plugin trong worktree của harness. Có thể đổi sang mini.test sau mà không đổi spec nếu giữ API `describe/it`.
- **`proc.run(cmd, opts, on_done)`**: `opts = {cwd, stdin, timeout, on_stdout}`; trả handle có `kill()`; callback `on_stdout`/`on_done` luôn qua `vim.schedule`. `proc.set_backend(fake)` cho test; backend giả nhận bảng kịch bản `{stdout_lines, code}`.
- **`fsio.write_atomic(path, data)`**: ghi `path..".tmp"` rồi `vim.uv.fs_rename`; `fsio.read(path)`. Lỗi trả `(nil, {code, key, detail})`.
- **`state`**: `state.load(root, feature)` validate `schema_version == 1`, trường bắt buộc (`steps`, `project_id`); `state.save`. `root = <repo>/.shiba`.
- **Lỗi** có dạng `{code, key, detail}` với `key` là khoá i18n (`error.state.schema`…).
- **`health`**: dùng `vim.health.*`; mỗi phụ thuộc một hàm kiểm riêng để test bằng backend giả.
- **S-2:** so sánh treesitter `html` (nếu parser có sẵn) với parser tự viết tối thiểu; tiêu chí: lọc đúng `<script>`/`on*`, giữ `<script src>` Tailwind CDN và `data-goto`, không bị lách bằng chữ hoa/thoát; quyết định ghi ở `docs/spikes/S-2.md`.
