# shiba-ai-nvim

Plugin Neovim (Lua) cho quy trình spec-driven, mockup-first với AI. Đọc `docs/PRD.md` và `docs/ARCHITECTURE.md` trước khi làm.

## Quy trình
`prd → design → task → harness → nghiệm thu`, từng feature (`docs/features/F00x-*`). Mỗi bước người dùng duyệt rồi mới sang bước sau.

Nếu bạn là worker đang chạy một contract `TASK-*` thì chỉ làm theo contract đó, không `git commit`, chỉ sửa file trong `allowed_write`.

## Chạy
- Test: `make test` (headless, không mạng).
- Harness: `.venv/bin/python harness.py` (cần `.venv` có PyYAML). Tạo venv: `python3 -m venv .venv && .venv/bin/pip install pyyaml`.
- Chỉ chạy harness khi không làm việc trực tiếp trong repo này (xem ghi chú E-H8 trong `harness.py`).

## Quy ước mã
Xem `docs/ARCHITECTURE.md` §5. Logic thuần không gọi `vim.api`/`vim.system`; mọi tiến trình qua `proc.run`; callback `vim.system` phải `vim.schedule`.
