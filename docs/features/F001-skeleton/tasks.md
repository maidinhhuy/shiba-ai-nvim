# F001 — Khung plugin · Tasks

PRD: [`prd.md`](./prd.md) · Design: [`design.md`](./design.md)

> **Trước khi chạy harness:** tạo repo `shiba-ai-nvim`, copy `prd.md` (sản phẩm), `docs/architecture/shiba-ai-nvim.md` thành `docs/PRD.md` và `docs/ARCHITECTURE.md` của repo mới, copy các file `tasks/TASK-*.md` dưới đây vào `tasks/`, commit lên nhánh tích hợp. Harness hiện có (`harness.py`, gán cứng `cargo`) cần chỉnh nhánh tích hợp và lệnh worker/verify tối thiểu cho Lua trước lần chạy đầu (việc này không thuộc F001).

## Bảng task
| ID | Việc | depends_on | allowed_write | AC |
|---|---|---|---|---|
| TASK-001 | Scaffold + test runner headless | — | `Makefile`, `tests/run.lua`, `tests/minimal_init.lua`, `tests/smoke_spec.lua`, `.gitignore`, `lua/shiba/.gitkeep` | A1 |
| TASK-002 | `proc.run` + backend giả | 001 | `lua/shiba/proc.lua`, `tests/proc_spec.lua` | A2 |
| TASK-003 | `fsio` + `state` | 001 | `lua/shiba/store/fsio.lua`, `lua/shiba/store/state.lua`, `tests/store_spec.lua` | A3 |
| TASK-004 | `i18n` (vi, en) | 001 | `lua/shiba/i18n/init.lua`, `lua/shiba/i18n/vi.lua`, `lua/shiba/i18n/en.lua`, `tests/i18n_spec.lua` | A5 |
| TASK-005 | `config`, `keymaps`, `setup`, `plugin/shiba.lua` | 001, 004 | `lua/shiba/init.lua`, `lua/shiba/config.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/notify.lua`, `plugin/shiba.lua`, `tests/config_spec.lua` | A4 |
| TASK-006 | `:checkhealth shiba` | 002, 005 | `lua/shiba/health.lua`, `tests/health_spec.lua` | A6 |
| TASK-008 | Bổ sung khoá i18n thiếu + test chặn khoá thô (phát hiện khi nghiệm thu A6) | 006 | `lua/shiba/i18n/vi.lua`, `lua/shiba/i18n/en.lua`, `tests/i18n_keys_spec.lua` | A5, A6 |
| TASK-007 | Spike S-2 parser HTML | 001 | `docs/spikes/S-2.md`, `tests/fixtures/html/*` | A7 |

Song song được sau 001: 002, 003, 004, 007 (không trùng `allowed_write`). 005 sau 004; 006 sau 002 và 005.

## Nghiệm thu (2026-12-19)
| AC | Kết quả | Bằng chứng |
|---|---|---|
| A1 | Đạt | `make test` 56 pass / 0 fail, không mạng; test chứng minh runner thoát khác 0 khi đỏ |
| A2 | Đạt | `tests/proc_spec.lua`: timeout 124, kill, đệm dòng, backend giả, lỗi spawn |
| A3 | Đạt | `tests/store_spec.lua`: ghi nguyên tử, sai schema/JSON hỏng bị từ chối |
| A4 | Đạt | `config_spec` + kiểm tay: 8 phím toàn cục đều `<leader>S…`, không phím đơn |
| A5 | Đạt | `i18n_spec` + `i18n_keys_spec` (TASK-008) chặn khoá thô và khoá thiếu |
| A6 | Đạt sau TASK-008 | `:checkhealth shiba` không còn khoá thô; `mockup-studio` chưa trong PATH báo đúng là ERROR |
| A7 | Đạt | `docs/spikes/S-2.md`: chọn bộ phân tích Lua tối thiểu, 9 fixture + 18 ca đối kháng |

Bài học: (1) scope guard của harness phải dùng `git status -uall` (đã sửa, commit 693d7ae); (2) khoá i18n do task này dùng nhưng task khác sở hữu file → thêm test quét khoá (TASK-008).
