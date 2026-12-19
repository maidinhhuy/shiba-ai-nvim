---
task_id: "TASK-008"
feature: "F001"
title: "Bổ sung khoá i18n còn thiếu và test chặn khoá thô"
depends_on: ["TASK-006"]
worktree_branch: "agent/task-008"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/i18n/vi.lua"
    - "lua/shiba/i18n/en.lua"
    - "tests/i18n_keys_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-008 — Bổ sung khoá i18n còn thiếu và test chặn khoá thô

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test headless, không dùng mạng.

## Đọc trước
- `docs/features/F001-skeleton/prd.md` (AC A5, A6), `docs/ARCHITECTURE.md` §4.7 và §5.
- `lua/shiba/health.lua`, `lua/shiba/i18n/*.lua`, `lua/shiba/config.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/store/*.lua`.

## File được phép sửa
- `lua/shiba/i18n/vi.lua`
- `lua/shiba/i18n/en.lua`
- `tests/i18n_keys_spec.lua`

## Mục tiêu
`:checkhealth shiba` đang in khoá thô (ví dụ `health.git.ok`, `health.studio.advice`) vì `vi.lua` và `en.lua` thiếu khoá mà `health.lua` dùng. Thêm các khoá còn thiếu và một test để lỗi này không tái diễn.

Khoá đang thiếu ở **cả** `vi` và `en` (kiểm lại bằng test, danh sách này có thể chưa đủ): `error.config.type`, `error.keymap.buffer`, `error.keymap.modifiable`, `health.claude.advice`, `health.docs.advice`, `health.docs.ok`, `health.docs.untracked`, `health.git.advice`, `health.git.missing`, `health.git.ok`, `health.nvim.advice`, `health.shiba.advice`, `health.shiba.ok`, `health.shiba.unwritable`, `health.studio.advice`.

- Đọc nơi mỗi khoá được dùng để biết đối số `string.format` (ví dụ `health.git.ok` nhận phiên bản, `health.shiba.unwritable` nhận đường dẫn) và viết chuỗi cho khớp; `vi` bằng tiếng Việt, `en` bằng tiếng Anh; lời khuyên (`*.advice`) nêu việc cần làm cụ thể (cài gì, chạy gì).
- Khoá động có tiền tố (ví dụ `error.fsio.` + mã) thì thêm từng khoá cụ thể mà mã hiện có sinh ra.
- Test `tests/i18n_keys_spec.lua`: quét `lua/shiba/**/*.lua` bằng `vim.fn.glob`/đọc file, rút các khoá dạng `t("a.b.c")`, `i18n.t("a.b.c")`, `key = "a.b.c"`; khẳng định mỗi khoá (không kể tiền tố kết thúc bằng `.`) có ở **cả** `vi` và `en`; và test thứ hai: không giá trị nào trong `vi`/`en` bằng chính khoá của nó.

## Tiêu chí nghiệm thu
- `make test` xanh; chạy `nvim --headless -u tests/minimal_init.lua +"checkhealth shiba" +qa` không in khoá thô.
- Test mới đỏ nếu một khoá dùng trong mã thiếu ở `vi` hoặc `en`.
