---
task_id: "TASK-003"
feature: "F001"
title: "fsio và state"
depends_on: ["TASK-001"]
worktree_branch: "agent/task-003"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/store/fsio.lua"
    - "lua/shiba/store/state.lua"
    - "tests/store_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-003 — fsio và state

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước, test phải chạy headless và không dùng mạng.

## Đọc trước
- `docs/PRD.md` (đặc biệt §4 và FR liên quan), `docs/ARCHITECTURE.md` §3–§5 (quy tắc nhất quán).
- `docs/features/F001-skeleton/design.md`.

## File được phép sửa
- `lua/shiba/store/fsio.lua`
- `lua/shiba/store/state.lua`
- `tests/store_spec.lua`

## Mục tiêu
- `fsio.write_atomic(path, data)`: ghi `path..'.tmp'` rồi `vim.uv.fs_rename`; tạo thư mục cha; `fsio.read(path)`.
- `state.load(root, feature)` / `state.save(root, feature, st)` với `root = <repo>/.shiba`, file `root/<feature>/state.json` (JSON qua `vim.json`).
- Schema v1: `schema_version=1`, `project_id` (chuỗi), `steps` (bảng theo tên Bước: `status`, `fingerprint`), `waived` (bảng, có thể rỗng). Thiếu trường, sai kiểu, `schema_version` lạ hoặc JSON hỏng → `(nil, {code, key='error.state.schema', detail})`.
- `state.new(project_id)` trả trạng thái khởi tạo hợp lệ (6 Bước `mockup, prd, design, tasks, harness, acceptance`, mọi Bước `pending`).
- Test: ghi/đọc vòng tròn, file hỏng, sai schema, ghi không để lại `.tmp` khi thành công.

## Tiêu chí nghiệm thu
- Ghi nguyên tử (không còn `.tmp`), validate schema, lỗi có khoá i18n.
- `state.new` hợp lệ theo chính `state.load`.
