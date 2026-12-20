---
task_id: "TASK-027"
feature: "F004"
title: "core/feature: máy trạng thái Bước (thuần)"
depends_on: ["TASK-026"]
worktree_branch: "agent/task-027"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/core/feature.lua"
    - "tests/core_feature_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-027 — core/feature: máy trạng thái Bước (thuần)

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F004-feature-gates/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F004-feature-gates/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §4.1, §5; các module hiện có liên quan: `lua/shiba/store/state.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/notify.lua`, `lua/shiba/i18n/init.lua`.

## File được phép sửa
- `lua/shiba/core/feature.lua`
- `tests/core_feature_spec.lua`

## Mục tiêu
Hiện thực `core/feature.lua` đúng hợp đồng (mục `core/feature.lua`). **Thuần**: không `vim.api`, không đọc đĩa; chỉ `vim.deepcopy` được dùng. State đầu vào có dạng của `shiba.store.state.new("")`.
- **Bất biến:** mọi hàm trả bản sao; test mỗi hàm bằng cách `vim.deepcopy` state trước khi gọi rồi khẳng định state gốc không đổi (`eq`).
- Test: `init` (mockup `working`, 5 Bước còn lại `pending`); `current_step` ở các giai đoạn và `nil` khi cả 6 đã duyệt; `is_closed`; `deliverable` cho từng Bước; `display_status` (chỉ Bước hiện tại đang `working` có tệp mới thành `awaiting_approval`; Bước khác không bị suy ra).
- `approve`: thành công đẩy Bước kế `pending→working`; không cóc (`prd` khi `mockup` chưa duyệt → `gate.err.not_current`); thiếu tệp sản phẩm → `gate.err.no_deliverable` (chỉ `prd/design/tasks`; `mockup/harness/acceptance` không cần); đã đóng → `gate.err.closed`; Bước lạ → `gate.err.unknown_step`; duyệt lại Bước `stale` xoá `stale_reason` và **không** đụng Bước sau đang `stale`; ghi `fingerprint` và `approved_at`.
- `reopen`: `prd` đã duyệt, `design` đang `working`, `tasks` `pending` → `prd=working`, `design=stale(reopened)`, `tasks=pending`; mở lại `mockup` khi 4 Bước đầu đã duyệt → cả 4 sau thành `stale`; Bước chưa duyệt → `gate.err.not_approved`; Bước sau đã `stale(drift)` giữ lý do `drift`.
- Luồng đầy đủ: duyệt 6 Bước tuần tự rồi `is_closed`; mở lại `design`, duyệt lại `design`, Bước `tasks` (stale) trở thành Bước hiện tại và phải duyệt lại theo thứ tự.
- `check_drift`: vân tay trùng → `changed={}` và state bằng nhau; `prd` đổi → `prd`, `design`, `tasks` (đang `approved`) thành `stale(drift)`; Bước `approved` không có `fingerprint` hoặc `current_fps[step]==nil` thì bỏ qua; `changed` đúng thứ tự `STEPS`.
- `stale_after`: danh sách đúng, không gồm Bước `pending`.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (D1). Không file nào ngoài danh sách bị đổi.
