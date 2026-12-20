---
task_id: "TASK-032"
feature: "F004"
title: "Nối Feature và Cổng vào plugin, e2e, README"
depends_on: ["TASK-029", "TASK-030", "TASK-031"]
worktree_branch: "agent/task-032"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/init.lua"
    - "lua/shiba/chat/session.lua"
    - "plugin/shiba.lua"
    - "README.md"
    - "tests/e2e_features_spec.lua"
    - "tests/wiring_features_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-032 — Nối Feature và Cổng vào plugin, e2e, README

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F004-feature-gates/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F004-feature-gates/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §4.1, §5; các module hiện có liên quan: `lua/shiba/store/state.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/notify.lua`, `lua/shiba/i18n/init.lua`.

## File được phép sửa
- `lua/shiba/init.lua`
- `lua/shiba/chat/session.lua`
- `plugin/shiba.lua`
- `README.md`
- `tests/e2e_features_spec.lua`
- `tests/wiring_features_spec.lua`

## Mục tiêu
Nối mọi thứ lại thành trải nghiệm dùng được (mục "Nối plugin" trong `design.md`).
- `init.lua`: đăng ký hành động `new` (hỏi tên qua `vim.ui.input` với `feature.prompt.title`; huỷ/rỗng → không làm gì; `features.create`; notify `feature.created`; mở Chat với Feature mới), `workspace` (mở `ui/workspace` với handler nối `gates`/`chat`/`features`), `approve` và `reopen` (gọi `gates` với `env` thật: `exists` bằng `vim.uv.fs_stat`, `confirm` = `ui/confirm.ask`, `select` bằng `vim.ui.select`, `fingerprints` trả `nil` cho mọi Bước (chưa có nguồn, chờ feature Mockup; để một điểm đăng ký rõ ràng `M.register_fingerprint(step, fn)`), `pending_proposals` từ `chat.session`, `on_change` refresh workspace nếu đang mở). Khi mở Chat: dùng `features.get_current(cwd)`; chưa có Feature thì `F000`. `require("shiba").statusline()` trả `ui/statusline.current_segment(vim.fn.getcwd())`.
- `chat/session.lua`: thêm `M.pending_proposals() -> int` (số dòng đề xuất còn hunk chờ trong phiên hiện tại; 0 khi chưa mở). Không đổi hành vi khác.
- `plugin/shiba.lua`: lệnh con `new`, `ws`, `approve`, `reopen`, `feature` (đổi Feature hiện hành bằng `vim.ui.select` rồi notify `feature.switched`); hoàn thành đủ lệnh con; vẫn tải lười; không phá lệnh `chat/close/rerun/diff` có sẵn (đừng sửa `tests/wiring_spec.lua`, `tests/wiring_diff_spec.lua`).
- Mỗi lần Bước đổi: notify một dòng (đã có trong `gates`), statusline không cần làm gì thêm vì tính lại khi gọi.
- `README.md`: mục "Feature và Cổng duyệt": `<leader>Sn/Sw/Sa/Su`, ý nghĩa 6 Bước, quy tắc (không duyệt cóc, mở lại → `lệch`), cách gắn vào statusline (`require("shiba").statusline()` kèm ví dụ lualine), `.shiba/.gitignore`.
- `tests/e2e_features_spec.lua` (nvim headless, repo tạm, `vim.ui.input`/`vim.ui.select`/`confirm` bơm giả, backend chat giả): `<leader>Sn` với tên "Đăng nhập" → có `docs/features/F001-dang-nhap/`, `state.json`, `.shiba/current`, Chat mở là `shiba://chat/F001`; statusline `F001 · mockup · đang làm`; `<leader>Sa` + `y` → mockup duyệt, statusline `F001 · prd · đang làm`; duyệt `prd` khi chưa có `prd.md` → bị từ chối; ghi `prd.md` → statusline `chờ duyệt` → `<leader>Sa` + `y` → `design`; `<leader>Su` chọn `prd` + `y` → `prd=working`, `design=stale`; `<leader>Sa` với `n` → trạng thái không đổi; Workspace mở bằng `<leader>Sw` hiện đúng chip.
- `tests/wiring_features_spec.lua`: các lệnh con tồn tại; nạp `plugin/shiba.lua` không `require` `shiba.gates`/`shiba.ui.workspace`; `register_fingerprint` được dùng bởi `refresh_drift` (đăng ký hàm giả trả vân tay khác → Bước `stale(drift)`).

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (D7). Không file nào ngoài danh sách bị đổi.
