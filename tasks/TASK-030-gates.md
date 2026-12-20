---
task_id: "TASK-030"
feature: "F004"
title: "gates: duyệt, mở lại, làm mới lệch"
depends_on: ["TASK-026", "TASK-027", "TASK-028"]
worktree_branch: "agent/task-030"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/gates.lua"
    - "tests/gates_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-030 — gates: duyệt, mở lại, làm mới lệch

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F004-feature-gates/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F004-feature-gates/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §4.1, §5; các module hiện có liên quan: `lua/shiba/store/state.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/notify.lua`, `lua/shiba/i18n/init.lua`.

## File được phép sửa
- `lua/shiba/gates.lua`
- `tests/gates_spec.lua`

## Mục tiêu
Hiện thực `gates.lua` đúng hợp đồng (mục `gates.lua`). Dùng `core.feature`, `store.state`, `store.features`, `notify`, `i18n`. Không `require` module `ui/*`: mọi tương tác qua `env` (test bơm giả, `confirm`/`select` gọi callback **đồng bộ** trong test).
- Mọi test dùng repo tạm do `store.features.create` dựng; kiểm `state.json` **trên đĩa** sau mỗi thao tác bằng `state.load`.
- `approve`: Feature mới (mockup `working`) → `confirm` được gọi với văn bản chứa `Bước mockup` (dùng `i18n.t` để dựng kỳ vọng, không gõ cứng); `cb(false)` → file `state.json` **byte-by-byte không đổi** và `on_change` không gọi; `cb(true)` → mockup `approved`, prd `working`, `on_change` gọi một lần với `kind="approve"`, có notify `gate.notify.approved`.
- Nội dung xác nhận có/không có từng dòng đúng điều kiện: `pending_proposals()=2` → có `gate.confirm.pending`; `fingerprints("prd")` khác vân tay đã lưu → có `gate.confirm.drift`; Bước `harness`/`acceptance` → có `gate.confirm.manual_harness`; còn Bước sau `stale` → có `gate.confirm.stale_after` liệt kê đúng tên.
- Duyệt `prd` khi chưa có `prd.md` → lỗi `gate.err.no_deliverable`, **không** gọi `confirm`, không ghi; tạo `prd.md` (ghi tệp thật trong thư mục Feature, `env.exists` dùng `vim.uv.fs_stat`) rồi duyệt được. Feature đã đóng → `gate.err.closed`.
- `reopen`: không có Bước `approved` → `gate.err.not_approved`; `step=nil` gọi `env.select` với danh sách các Bước đã duyệt (mục mặc định là Bước đã duyệt cuối) rồi áp; `confirm` có `gate.confirm.reopen` và `gate.confirm.stale_after` đúng danh sách; sau khi áp state đúng như `core.feature.reopen`; `cb(false)` → không đổi; `select` trả `nil` (huỷ) → không đổi, không `confirm`.
- `refresh_drift`: `fingerprints` trả vân tay trùng → không ghi (so mtime hoặc nội dung file không đổi), trả `{}`; khác → ghi, `on_change(kind="drift")`, notify cho từng Bước; `fingerprints` luôn trả `nil` → không làm gì.
- `state.json` của Feature không đọc được (hỏng) → `notify.error`, không ném lỗi.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (D4, D5). Không file nào ngoài danh sách bị đổi.
