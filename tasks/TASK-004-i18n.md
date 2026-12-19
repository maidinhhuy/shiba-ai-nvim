---
task_id: "TASK-004"
feature: "F001"
title: "i18n vi/en"
depends_on: ["TASK-001"]
worktree_branch: "agent/task-004"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/i18n/init.lua"
    - "lua/shiba/i18n/vi.lua"
    - "lua/shiba/i18n/en.lua"
    - "tests/i18n_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-004 — i18n vi/en

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước, test phải chạy headless và không dùng mạng.

## Đọc trước
- `docs/PRD.md` (đặc biệt §4 và FR liên quan), `docs/ARCHITECTURE.md` §3–§5 (quy tắc nhất quán).
- `docs/features/F001-skeleton/design.md`.

## File được phép sửa
- `lua/shiba/i18n/init.lua`
- `lua/shiba/i18n/vi.lua`
- `lua/shiba/i18n/en.lua`
- `tests/i18n_spec.lua`

## Mục tiêu
- `i18n.t(key, ...)` dùng `string.format` khi có đối số; ngôn ngữ chọn từ `i18n.set_locale(l)` (mặc định rút từ `vim.v.lang`: `vi*` → `vi`, còn lại `en`).
- Thiếu khoá ở ngôn ngữ hiện tại → rơi về `en` → nếu vẫn thiếu trả chính khoá (không ném lỗi).
- `vi.lua` có đủ khoá nền cho: tên Bước, trạng thái (`pending`, `working`, `awaiting_approval`, `approved`, `stale`), lỗi (`error.proc.spawn`, `error.state.schema`, `error.studio.down`, `error.provider.missing`), thông báo health, nhãn `[y/N]`. `en.lua` có bản dịch tương ứng (có thể để trống một vài khoá để test fallback).
- Test: chọn locale, fallback hai tầng, format đối số, khoá không tồn tại.

## Tiêu chí nghiệm thu
- Fallback en → khoá thô, không crash.
- Tên Bước và trạng thái dùng đúng thuật ngữ Glossary của PRD (vi).
