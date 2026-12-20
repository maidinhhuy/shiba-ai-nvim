# F004 — Feature, Bước, Cổng · Design

Theo `docs/ARCHITECTURE.md` §4.1, §4.7, §5. **Hợp đồng giữa các module** (task chạy song song nên phải khớp đúng):

## `store/state.lua` (mở rộng, giữ tương thích)
Thêm kiểm **tuỳ chọn** (không bắt buộc, state cũ vẫn hợp lệ): `st.title`, `st.slug` là chuỗi; `st.created_at` là số; `steps.<x>.approved_at` là số; `steps.<x>.stale_reason` ∈ `"reopened"|"drift"`. `schema_version` giữ `1`. `project_id` cho phép chuỗi rỗng.

## `core/feature.lua` (thuần, bất biến: mọi hàm trả bản sao, không sửa tham số)
- `STEPS` = `{"mockup","prd","design","tasks","harness","acceptance"}`.
- `init(st) -> st2`: đặt `steps.mockup.status="working"`.
- `current_step(st) -> name|nil`: Bước đầu tiên có `status ~= "approved"`; `nil` nếu cả 6 đã duyệt. `is_closed(st) -> bool`.
- `deliverable(step) -> "prd.md"|"design.md"|"tasks.md"|nil` (tên tệp trong thư mục Feature).
- `display_status(st, step, has_deliverable) -> "pending"|"working"|"awaiting_approval"|"approved"|"stale"`: giá trị lưu, trừ khi `step == current_step(st)` và status lưu là `working` và `has_deliverable` → `awaiting_approval`.
- `approve(st, step, opts) -> st2 | nil, err`. `opts = {fingerprint=string|nil, now=int, has_deliverable=bool}`. Lỗi (bảng `{code,key,detail}`): `gate.err.unknown_step`, `gate.err.closed` (đã đóng), `gate.err.not_current` (step ≠ `current_step`), `gate.err.no_deliverable` (Bước có `deliverable` mà `has_deliverable ~= true`). Thành công: `status="approved"`, `fingerprint`, `approved_at=now`, xoá `stale_reason`; Bước kế tiếp có `status=="pending"` → `working` (Bước kế đang `stale` giữ nguyên).
- `reopen(st, step, opts) -> st2 | nil, err`. Hợp lệ khi `step` đã `approved`. Lỗi `gate.err.unknown_step`, `gate.err.not_approved`. Kết quả: `step.status="working"`, xoá `fingerprint/approved_at/stale_reason`; **mọi Bước sau** `step` có status `approved`/`working`/`awaiting_approval` → `stale`, `stale_reason="reopened"` (kể cả Bước sau đang `working`); Bước sau `pending` giữ nguyên; Bước sau đã `stale` giữ nguyên lý do cũ.
- `check_drift(st, current_fps) -> st2, changed`. `current_fps = {[step]=string|nil}`. Bước `approved` có `fingerprint ~= nil` và `current_fps[step] ~= nil` và khác → `stale` lý do `drift`; **mọi Bước sau** nó đang `approved` cũng `stale` `drift` (phụ thuộc, D19). `changed` = danh sách tên Bước vừa đổi, đúng thứ tự `STEPS`. Không đổi gì thì `changed={}` và trả state không đổi (so sánh sâu bằng).
- `stale_after(st, step) -> {name...}`: các Bước sau `step` sẽ thành `stale` nếu mở lại `step` (dùng cho prompt `[y/N]`).

## `store/features.lua`
- `slugify(title) -> string`: chữ thường, bỏ dấu tiếng Việt (`đ→d`, `ă â ê ô ơ ư`, thanh điệu), ký tự không `[a-z0-9]` → `-`, gộp `-`, cắt đầu/cuối `-`, tối đa 40 ký tự; rỗng → `"feature"`.
- `next_id(root) -> "F004"`: số lớn nhất trong tên thư mục `root/docs/features/F%d%d%d-*` và `root/.shiba/F%d%d%d` cộng 1, tối thiểu `F001` (không bao giờ trả `F000`).
- `create(root, title) -> info | nil, err`. `title` rỗng/chỉ khoảng trắng → `feature.err.title`. Tạo `root/docs/features/<id>-<slug>/` (thư mục rỗng), `state.save(root/.shiba, id, st)` với `st = feature.init(state.new(""))` thêm `title/slug/created_at`, tạo `root/.shiba/.gitignore` nếu chưa có (nội dung các dòng: `chat/`, `snapshots/`, `log/`, `current`), gọi `set_current`. `info = {id, slug, title, dir="docs/features/<id>-<slug>"}`.
- `feature_dir(root, id) -> rel|nil`: thư mục `docs/features/<id>-*` đầu tiên (theo thứ tự tên) nếu có.
- `list(root) -> {{id, slug, title, current_step, closed}...}, warnings`: mọi `.shiba/F\d{3}/state.json` hợp lệ, sắp theo id; state hỏng bị bỏ qua kèm `{key="error.state.schema", detail=id}`.
- `get_current(root) -> id|nil` (nil nếu tệp `.shiba/current` không có, hoặc Feature đó không còn state); `set_current(root, id) -> true|nil, err` (id phải khớp `^F%d%d%d$` và có state).

## `gates.lua` (biên I/O; mọi tương tác qua `env` để test)
`env = {exists(abs_path)->bool, confirm(text, cb(bool)), select(items, title, cb(item|nil)), fingerprints(step)->string|nil, pending_proposals()->int, on_change(st, info)?, now()->int}`. Hàm nhận `opts = {root, feature}`.
- `approve(opts, env, done?)`: nạp state (`state.load(root.."/.shiba", feature)`); `step = current_step` (nil → `gate.err.closed` qua notify); `has_deliverable` từ `feature_dir` + `exists`; **dựng nội dung xác nhận** nhiều dòng gồm: `gate.confirm.header(step)`, `gate.confirm.pending(n)` khi `pending_proposals()>0`, `gate.confirm.drift` khi `fingerprints(step)` khác `fingerprint` đã lưu của chính Bước đó, `gate.confirm.manual_harness` khi step là `harness`/`acceptance`, `gate.confirm.stale_after(list)` khi các Bước sau còn `stale`; `confirm(text, cb)`; `cb(false)` → **không đổi gì, không ghi**; `cb(true)` → `feature.approve` (lỗi → `notify.error`, không ghi) → `state.save` → `on_change(st2, {kind="approve", step=step})` → notify `gate.notify.approved(step)`.
- `reopen(opts, env, step?, done?)`: danh sách Bước `approved`; rỗng → notify `gate.err.not_approved`; `step` nil → `env.select` (mục mặc định là Bước `approved` cuối cùng); `confirm` nêu `gate.confirm.reopen(step)` + `gate.confirm.stale_after(stale_after(...))`; áp dụng như trên, `kind="reopen"`.
- `refresh_drift(opts, env) -> changed`: nạp state, `fingerprints` cho từng Bước, `feature.check_drift`; có đổi thì lưu, `on_change(kind="drift")`, notify `gate.notify.drift(step)` mỗi Bước.
- `confirm` thật nằm ở `ui/confirm.lua`.

## `ui/confirm.lua`, `ui/statusline.lua`, `ui/workspace.lua`
- `ui/confirm.lua`: `ask(text, cb)` hiện văn bản (mỗi dòng một `vim.notify` hoặc một dòng gộp trong prompt) rồi `vim.ui.input` với `[y/N]`; chỉ `y`/`Y` → `true`; Enter/`n`/`yes`/hủy → `false`. `cb` gọi đúng một lần.
- `ui/statusline.lua` (thuần phần định dạng): `chip(status, ascii) -> string` (`pending ○ chờ`, `working ● đang làm`, `awaiting_approval ◐ chờ duyệt`, `approved ✓ đã duyệt`, `stale ⚠ lệch`; ASCII: `[ ] [~] [?] [x] [!]`); `segment(info, ascii) -> string` dạng `F004 · prd · chờ duyệt` (info `{id, step, status}`; đã đóng: `F004 · đã đóng`; không có Feature: `i18n statusline.none`); `current_segment(root) -> string` đọc `features.get_current` và state (không ném lỗi; lỗi → chuỗi rỗng).
- `ui/workspace.lua`: `open(root, handlers) -> view`; buffer `shiba://ws` (`nomodifiable`, `buftype=nofile`, `filetype=shibaws`) trong một split hoặc tab mới; panel `ws.panel.feature` (mã · slug — tiêu đề, hoặc `feature.none`) và `ws.panel.steps` (6 dòng `chip + tên Bước + lý do lệch`); `refresh(view)`; phím buffer-local qua `keymaps.buffer_local`: `a`→`handlers.on_approve`, `u`→`on_reopen`, `c`→`on_chat`, `n`→`on_new`, `s`→`on_switch`, `q`→đóng; winbar `ws.hint`.

## Nối plugin
`init.lua` đăng ký hành động `new` (hỏi tên bằng `vim.ui.input`, `features.create`, mở Chat với Feature mới), `workspace`, `approve`, `reopen`; `:Shiba new|ws|approve|reopen|feature` (`feature` = `vim.ui.select` đổi Feature hiện hành). Mở Chat dùng Feature hiện hành; nếu chưa có Feature nào dùng `F000` như cũ. `require("shiba").statusline()` trả `current_segment(cwd)`. Mỗi lần đổi Bước refresh workspace nếu đang mở và notify một dòng.

## Khoá i18n (TASK-026 thêm đủ; task khác **chỉ dùng khoá trong danh sách này** hoặc khoá đã có)
`gate.err.unknown_step` (%s), `gate.err.closed`, `gate.err.not_current` (%s), `gate.err.no_deliverable` (%s), `gate.err.not_approved`, `gate.confirm.header` (%s), `gate.confirm.pending` (%d), `gate.confirm.drift`, `gate.confirm.manual_harness`, `gate.confirm.stale_after` (%s), `gate.confirm.reopen` (%s), `gate.confirm.prompt` (hậu tố `[y/N]`), `gate.notify.approved` (%s), `gate.notify.reopened` (%s), `gate.notify.drift` (%s), `gate.select.reopen`, `feature.err.title`, `feature.err.id`, `feature.prompt.title`, `feature.created` (%s %s), `feature.none`, `feature.closed`, `feature.select.title`, `feature.switched` (%s), `ws.panel.feature`, `ws.panel.steps`, `ws.hint`, `ws.reason.reopened`, `ws.reason.drift`, `statusline.none`. Đã có sẵn: `step.*`, `status.*`.
