# F002 — Chat dùng được · Design

Theo `docs/ARCHITECTURE.md` §4.2, §4.3, §4.6, §5. Điểm riêng và **hợp đồng giữa các module** (các task chạy song song nên phải khớp đúng chữ ký này):

## Provider
`providers/claude.lua`
- `build_cmd(prompt) -> {string}`: `{"claude","-p",prompt,"--tools","","--setting-sources","","--strict-mcp-config","--no-session-persistence","--output-format","stream-json","--verbose","--include-partial-messages"}`.
- `parse_stream_line(line) -> event|nil`. `nil` cho dòng rỗng, JSON hỏng, hoặc sự kiện bỏ qua (thinking, signature, assistant, system trừ init). Sự kiện:
  - `{type="text", text=string}` từ `stream_event/content_block_delta/text_delta`.
  - `{type="done", ok=bool, reason=string|nil, error=string|nil, duration_ms=number|nil, cost_usd=number|nil}` từ `result` (`ok = not is_error`; `reason = terminal_reason`; khi lỗi `error` lấy từ `result` text, không rỗng).
  - `{type="rate_limit", status=string, resets_at=number|nil}` từ `rate_limit_event` **chỉ khi** `status ~= "allowed"`; `allowed` → `nil`.

`providers/init.lua`
- `run_turn(prompt, opts, h) -> handle|nil, err`. `opts = {cwd, timeout_ms}`; `h = {on_text(chunk), on_event(ev)?, on_done(res)}`. `res = {status = "ok"|"error"|"stopped"|"timeout"|"missing", text = <toàn bộ văn bản đã nhận>, error = string|nil, duration_ms = number|nil}`. `handle.kill()` → `on_done` với `status="stopped"` (giữ `text`). Thiếu `claude` → `(nil, {code="provider.missing", key="error.provider.missing", detail="claude"})` và **không** gọi `on_done`. Mọi tiến trình qua `proc.run`; không `:wait()`.

`providers/context.lua` (thuần: nhận hàm đọc file bơm vào)
- `build(args) -> prompt, notes`. `args = {message, history = {{role,text}...}, root, read_file = function(relpath) -> text|nil, err, is_blocked = optional}`. `notes` = danh sách `{key, detail}` (i18n) về file bị chặn/không đọc được/cắt bớt để UI hiển thị.
- `is_sensitive(relpath) -> bool`: chặn `.env`, `.env.*`, `*.pem`, `*.key`, `*.p12`, `id_rsa*`, `id_ed25519*`, `*.pfx`, `credentials*`, `.netrc`, đường dẫn chứa `/.ssh/`, `/.aws/`, `/.git/`, `/.shiba/`.
- Prompt gồm: (1) hướng dẫn hệ thống (tiếng Việt): bạn là trợ lý trong Neovim, **không có công cụ**, muốn sửa file thì trả khối ` ```diff path=<relpath> ` (unified diff) hoặc ` ```new-file path=<relpath> `; (2) tệp đính kèm `@path` dưới dạng khối có tiêu đề; (3) tối đa 10 lượt lịch sử gần nhất, cắt mỗi lượt ≤ 4000 ký tự; (4) tin nhắn hiện tại. Tổng ≤ 200000 byte, cắt từ lịch sử cũ trước.

## Đề xuất
`proposal/parser.lua` (thuần)
- `parse(text) -> result, err`. `result = {blocks = {{kind="diff"|"new-file"|"mockup-op", path=string|nil, body=string, added=int, removed=int}}, prose = string}`. Rào nhận diện: dòng bắt đầu đúng ` ```diff path=X `, ` ```new-file path=X `, ` ```mockup-op `; rào ` ``` ` đóng. Khối mở mà không đóng → `(nil, {code="proposal.unclosed", key="proposal.err.unclosed"})` (loại cả lượt). Khối `diff`/`new-file` thiếu `path=` → `(nil, {code="proposal.bad_block", key="proposal.err.bad_block"})`. Khối code thường (` ```lua `) không phải đề xuất, nằm trong `prose`. `added`/`removed` đếm dòng bắt đầu `+`/`-` (không tính `+++`/`---`) cho `diff`; `new-file` → `added` = số dòng, `removed` = 0.
- `summarize(blocks) -> {files=int, added=int, removed=int}` đếm chỉ `diff`/`new-file`, file trùng đường dẫn tính một.

`proposal/validate.lua` (thuần; `realpath` bơm vào)
- `check(blocks, root, realpath) -> ok|false, err`. Với mỗi khối `diff`/`new-file`: `path` không rỗng, không tuyệt đối, không chứa `..`, không bắt đầu `.git/` hay `.shiba/` (cả sau chuẩn hoá), và `realpath(root.."/"..path)` (hoặc cha gần nhất tồn tại, vì `new-file` chưa có) phải nằm dưới `realpath(root)`. Sai → `(false, {code="proposal.path", key="proposal.err.path_outside"|"proposal.err.path_forbidden", detail=path})`.

## Chat
`chat/history.lua`: `save_turn(root, feature, turn)`, `load(root, feature) -> turns, warnings`, `next_seq(turns)`. `turn = {seq=int, role="user"|"ai", text=string, status="ok"|"error"|"stopped"|"timeout", ts=int}`. Tệp `<root>/chat/<feature>/NNNN-<role>.md` (`root` = thư mục `.shiba`), dòng đầu `<!-- shiba status=<s> ts=<n> -->` rồi văn bản nguyên; ghi bằng `fsio.write_atomic`. `load` sắp theo `seq`, bỏ qua tệp tên sai/không đọc được và trả cảnh báo `{key="chat.restore.skipped", detail=<tên tệp>}`.

`chat/buffers.lua` (UI)
- `open(feature, handlers) -> view`. `handlers = {on_send(text), on_stop(), on_rerun(), on_item(item)}`. Tạo buffer `shiba://chat/<feature>` (log, `nomodifiable`, `filetype=shibachat`, `buftype=nofile`) và `shiba://chat/<feature>/input` (input, `buftype=nofile`) trong **hai cửa sổ chia ngang** (log trên, input dưới cao 5 dòng) ở tab hiện tại; con trỏ vào input. Gọi lại `open` cho cùng feature thì dùng lại buffer.
- `append_turn_header(view, role, seq)`, `append_text(view, text)` (nối vào dòng cuối nếu chưa kết thúc bằng `\n`, hỗ trợ stream), `append_item(view, item, text)` (một dòng có thể mở, ghi nhớ `item` theo số dòng), `view_busy(view, bool)` (hiện/ẩn "đang chạy" trên winbar), `get_input(view) -> text`, `clear_input(view)`, `close(view)`, `is_open(view)`.
- Ghi log chỉ trong một hàm nội bộ bật `modifiable` tạm rồi tắt. **Không cướp con trỏ**: khi append, nếu con trỏ log đang ở dòng cuối thì theo dõi dòng cuối, ngược lại giữ nguyên. Gom cập nhật tối đa ~50 ms.
- Phím log (qua `keymaps.buffer_local`): `<CR>`/`gf` → `on_item(item dưới con trỏ)` (nếu có), `]u`/`[u` nhảy header lượt, `<C-c>` → `on_stop`, `r`→ không (chỉ `<leader>Sr` toàn cục). Phím input (buffer-local, buffer này **modifiable** nên chỉ dùng phím có chủ đích theo PRD): `<CR>` ở Normal → `on_send(get_input)`, `<C-c>` ở Normal → `on_stop`.
- Hint trên winbar của log và input theo khoá i18n `chat.hint.*`.

`chat/session.lua`: `open{root, feature, cfg}`, `send(text)`, `stop()`, `rerun()`, `close()`, `current()`. Luồng `send`: từ chối nếu đang bận (`chat.busy`); ghi lượt `user`; dựng prompt (`context.build` với lịch sử); `providers.run_turn`; `on_text` → `append_text`; `on_done` → lưu lượt `ai` kèm `status`, hiện lỗi/dừng/hết giờ trong log, rồi `proposal.parser.parse` + `validate.check` → dòng Đề xuất. `rerun` chạy lại tin nhắn người dùng cuối (không nhân đôi lượt `user`: thay lượt `ai` cuối). Mở lại: phục hồi từ `history.load`.

## Khoá i18n (TASK-009 thêm đủ; **các task khác chỉ dùng khoá trong danh sách này**)
Lỗi/đề xuất: `proposal.err.unclosed`, `proposal.err.bad_block`, `proposal.err.path_outside` (%s), `proposal.err.path_forbidden` (%s) · Provider: `provider.err.auth`, `provider.err.rate_limit` (%s), `provider.err.failed` (%s), `provider.err.timeout` (%s giây) · Ngữ cảnh: `context.blocked` (%s), `context.missing` (%s), `context.truncated` · Chat: `chat.title` (%s), `chat.empty`, `chat.busy`, `chat.hint.log`, `chat.hint.input`, `chat.role.user`, `chat.role.ai`, `chat.status.running`, `chat.status.stopped`, `chat.status.error` (%s), `chat.status.timeout` (%s), `chat.proposal.pending` (%d %d %d), `chat.proposal.rejected` (%s), `chat.proposal.no_diff`, `chat.rerun.none`, `chat.restore.skipped` (%s), `chat.opened` (%s). Đã có sẵn: `error.provider.missing`, `error.proc.spawn`, `error.unknown`.
