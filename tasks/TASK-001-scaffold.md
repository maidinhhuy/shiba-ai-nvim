---
task_id: "TASK-001"
feature: "F001"
title: "Scaffold và test runner headless"
depends_on: []
worktree_branch: "agent/task-001"
max_retries: 3
scope:
  allowed_write:
    - "Makefile"
    - "tests/run.lua"
    - "tests/minimal_init.lua"
    - "tests/smoke_spec.lua"
    - ".gitignore"
    - "lua/shiba/.gitkeep"
verification:
  commands:
    - "make test"
---

# TASK-001 — Scaffold và test runner headless

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước, test phải chạy headless và không dùng mạng.

## Đọc trước
- `docs/PRD.md` (đặc biệt §4 và FR liên quan), `docs/ARCHITECTURE.md` §3–§5 (quy tắc nhất quán).
- `docs/features/F001-skeleton/design.md`.

## File được phép sửa
- `Makefile`
- `tests/run.lua`
- `tests/minimal_init.lua`
- `tests/smoke_spec.lua`
- `.gitignore`
- `lua/shiba/.gitkeep`

## Mục tiêu
Tạo khung repo và một test runner tự viết, không phụ thuộc plugin ngoài.
- `make test` chạy `nvim --headless -u tests/minimal_init.lua -l tests/run.lua`; thoát mã 0 khi mọi test xanh, mã khác 0 khi có test đỏ hoặc spec lỗi cú pháp.
- `tests/run.lua` nạp `tests/*_spec.lua`, cung cấp `describe`, `it`, `eq`, `truthy`, `falsy`, `raises`; in tóm tắt.
- `tests/minimal_init.lua` thêm repo vào `runtimepath`.
- `tests/smoke_spec.lua` có ít nhất một test xanh và chứng minh runner bắt được test đỏ (kiểm bằng một test về chính runner, không để repo đỏ).
- `.gitignore`: `.shiba/log/`, `.shiba/**/chat/`, `.shiba/**/snapshots/`, `.worktrees/`, `*.tmp`.

## Tiêu chí nghiệm thu
- `make test` xanh và không truy cập mạng.
- Spec đỏ làm `make test` thoát khác 0 (có test chứng minh).
