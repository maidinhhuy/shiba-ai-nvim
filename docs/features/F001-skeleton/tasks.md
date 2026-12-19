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

## Nghiệm thu
| AC | Kết quả | Bằng chứng |
|---|---|---|
| A1–A7 | | |
