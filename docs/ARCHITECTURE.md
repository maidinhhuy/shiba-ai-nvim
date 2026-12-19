---
stepsCompleted: [1, 2, 3, 4, 5, 6, 7]
inputDocuments:
  - ../prds/prd-shiba-ai-nvim-2026-12-19/prd.md
  - ../ux-designs/ux-ai-nvim-plugin-2026-12-19/EXPERIENCE.md
  - ../ux-designs/ux-ai-nvim-plugin-2026-12-19/DESIGN.md
  - ../prds/prd-shiba-ai-nvim-2026-12-19/spikes/S-1/REPORT.md
workflowType: architecture
project_name: shiba-ai-nvim
user_name: Huy
date: 2026-12-19
status: final
---

# Architecture — shiba-ai-nvim

> Chế độ nhanh theo yêu cầu: không đi từng bước A/P/C. Quyết định đã chốt ở PRD §11 được dùng nguyên; quyết định mới của tài liệu này đánh dấu **[D]** (đề xuất, chờ duyệt). Chi tiết v0.1; v0.1.5 ở mức hợp đồng.

## 1. Ngữ cảnh và ràng buộc

- **Sản phẩm:** plugin Neovim (LazyVim), thuần bàn phím, quy trình mockup → PRD → design → tasks → harness. v0.1: Chat, Provider, Diff, trạng thái/cổng, cầu nối Mockup, sinh PRD/design. v0.1.5: harness E-H + Tasks.
- **Ràng buộc cứng:** Provider không-ghi (NFR-4); mọi ghi file qua Diff đã duyệt; mockup chỉ qua CLI Studio; trạng thái ở `.shiba/`; Neovim không bị chặn khi AI chạy (NFR-1/2).
- **Phụ thuộc ngoài:** `claude` CLI (spike S-1 đạt), `mockup-studio` CLI, `git`, Python 3 + `harness.py` (v0.1.5).
- **Tương thích:** Neovim ≥ 0.10 `[ASSUMPTION giữ nguyên, PRD NFR-3]` vì dùng `vim.system`.

## 2. Công nghệ chính

| Lớp | Lựa chọn | Lý do |
|---|---|---|
| Ngôn ngữ plugin | **Lua** thuần, không phụ thuộc plugin ngoài bắt buộc | Phát hành cộng đồng, ít ma sát cài đặt |
| Tiến trình ngoài | `vim.system` (bất đồng bộ, `stdout` callback, `kill`, `timeout`, `stdin`) | API chuẩn của Neovim; callback chạy trong ngữ cảnh nhanh nên mọi thao tác buffer/UI phải qua `vim.schedule` |
| Kiểm tra môi trường | `lua/shiba/health.lua` với `vim.health.start/ok/warn/error` | `:checkhealth shiba` (FR-29) |
| Hiển thị diff/proposal | buffer scratch + extmark (`virt_lines`, highlight) | Không floating, không phụ thuộc mini.diff/gitsigns **[D]** (xem §4.5) |
| Test | Plenary hoặc mini.test, chạy headless `nvim --headless` **[D, chốt ở task đầu]** | Test phát lại fixture S-1 |
| Harness (v0.1.5) | Python 3 (`harness.py` viết lại) | Giữ công cụ hiện có |

Không có starter template: bố cục thư mục chuẩn của plugin Neovim (§6).

## 3. Kiến trúc tổng thể

```
┌────────────── Neovim ───────────────┐        ┌──── tiến trình ngoài ────┐
│ ui/   (buffers, statusline, hint)   │        │ claude -p (không công cụ)│
│ core/ (state machine, gates, drift) │◄──────►│ mockup-studio CLI        │
│ providers/ (claude)  proposal/      │ vim.   │ git                      │
│ studio/ (CLI bridge, hash, snapshot)│ system │ harness.py (v0.1.5)      │
│ store/ (.shiba/ state, atomic I/O)  │        └──────────────────────────┘
└─────────────────────────────────────┘
```

Nguyên tắc: **`core/` không gọi API Neovim và không chạy tiến trình** (thuần Lua, test được); `ui/`, `providers/`, `studio/`, `store/` là lớp biên. Mọi tiến trình đi qua một hàm `proc.run()` (một chỗ để mock trong test, một chỗ để xử lý timeout/kill/lỗi).

## 4. Quyết định kiến trúc

### 4.1 Mô hình trạng thái Feature (FR-1–FR-5)
- `core/feature.lua`: bảng chuyển Bước `mockup→prd→design→tasks→harness→nghiệm thu`; mỗi Bước có `status ∈ {pending, working, awaiting_approval, approved, stale}` và `fingerprint_at_approval`.
- Hàm thuần: `approve(state, step, fingerprint)`, `reopen(state, step)` (đánh `stale` mọi Bước sau), `check_drift(state, current_fingerprints)`.
- `state.json` do `store/` ghi nguyên tử (tệp tạm + `rename`), có `schema_version`; validate khi đọc, từ chối trạng thái sai schema **và** xác nhận `projectId` lần đầu mở (PRD §4.0.3).

### 4.2 Provider không-ghi (FR-31, S-1)
- `providers/claude.lua` dựng lệnh đã kiểm: `claude -p <prompt> --tools "" --setting-sources "" --strict-mcp-config --no-session-persistence --output-format stream-json --verbose --include-partial-messages`, stdin = `/dev/null`.
- Stream: nhận từng dòng JSON qua `stdout` callback (đệm dòng chưa hoàn chỉnh), chỉ nối `content_block_delta/text_delta`; kết thúc bằng `result` (`is_error`, `terminal_reason`). Mọi cập nhật UI qua `vim.schedule`, gom theo dòng hoặc ~50 ms (NFR-2).
- Huỷ: `<C-c>` → `SystemObj:kill('sigterm')`; timeout cấu hình qua `vim.system` `timeout` (mã thoát 124).
- Giao diện provider: `{ name, build_cmd(ctx), parse_stream_line(line) → event }` để thêm CLI khác sau.
- Dựng ngữ cảnh: `context.lua` gom tài liệu Feature + file người dùng nêu, áp danh sách chặn (`.env*`, `*.pem`, khoá…) **trước** khi gửi.

### 4.3 Giao thức đề xuất (FR-12, FR-18, §4.0.2)
- `proposal/parser.lua` (thuần): trạng thái máy đọc văn bản, nhận các khối ` ```diff path= `, ` ```new-file path= `, ` ```mockup-op `; khối không đóng hoặc sai → loại **cả lượt**.
- `proposal/validate.lua`: `path` qua `realpath` phải nằm trong repo, ngoài `.git/` và `.shiba/`; hunk chạm `verification`/`allowed_write` trong `tasks/TASK-*.md` gắn cờ `needs_extra_confirm`; `mockup-op` validate theo schema (S-1 REPORT), id khớp `^[a-z0-9_-]{1,40}$`.
- `proposal/apply.lua`: áp hunk đã chấp nhận (kiểm file chưa đổi trên đĩa bằng hash trước khi ghi; đổi → bỏ Diff).

### 4.4 Cầu nối Mockup Studio (FR-5, FR-13–FR-15, FR-17)
- `studio/cli.lua`: bọc `mockup-studio` (`project show --json`, `screen list/get/upsert/patch/delete`, `flow list --json/link/unlink`), HTML truyền bằng `--stdin`.
- `studio/hash.lua` (thuần phần chuẩn hoá): `{id,title,route,device,html}` mỗi màn + `{from,to,label}` mỗi luồng, sắp xếp theo id, SHA-256 (`vim.fn.sha256`); loại x/y/width/height/`versions[]`. Cache theo sự kiện (mở Feature, `<leader>Sm`, trước duyệt), tải 1+N lần gọi CLI chạy bất đồng bộ.
- `studio/snapshot.lua`: lưu JSON thô `screen get` + `flow list` vào `.shiba/F00x/snapshots/<ts>/`; khôi phục bằng `upsert/delete` và `link/unlink`; giữ tối đa 20.
- `studio/sanitize.lua`: lọc HTML bằng parser allow-list (không cắt chuỗi), bỏ `<script>` và `on*`, **giữ** `<script src>` Tailwind CDN và `data-goto`. **[D]** Cần một parser HTML nhỏ viết bằng Lua (hoặc dùng treesitter `html` nếu có) — rủi ro, xem §8.
- Mở browser: `vim.ui.open(url)`; không có deep-link thì mở trang tổng (O-8).
- Sinh PRD (FR-17): sau Cổng `mockup`, lưu Vân tay Mockup, gọi Provider với mockup tóm tắt (`screen get`), validate bảng truy vết (mỗi FR → màn/luồng có thật hoặc `non-ui`) **trước** khi đưa vào hàng chờ duyệt.

### 4.5 Diff và duyệt (FR-18, FR-19) **[D]**
Tự dựng `diff-view` thay vì phụ thuộc gitsigns/mini.diff: buffer scratch nomodifiable hiện hunk (tiền tố `+/-` + highlight), con trỏ theo hunk; `]h/[h/a/r/A/q` buffer-local. Lý do: kiểm soát đầy đủ (kiểm hash file, xác nhận riêng, gắn cờ), không xung đột phím gitsigns, plugin tự đứng được. Đổi lại phải tự phân tích unified diff (parser `proposal/diff.lua`, test bằng fixture).

### 4.6 Chat (FR-8–FR-12)
- Hai buffer: `shiba://chat/F00x` (nomodifiable, ft `shibachat`) và `.../input`. Ghi log bằng cách bật `modifiable` tạm trong một hàm duy nhất `chat.append()`.
- Lịch sử lưu `.shiba/chat/F00x/*.md` (gitignore); phục hồi khi mở.
- Phím theo PRD: gửi `<CR>` ở Normal của input; `<CR>`/`gf` trong log mở mục dưới con trỏ qua `refs.resolve()`; `]u/[u`; `<C-c>`; `<leader>Sr`.

### 4.7 Khung UI (FR-25–FR-30)
- `ui/layout.lua` (ws), `ui/statusline.lua` (segment trả về chuỗi, người dùng gắn vào lualine/statusline), `ui/hint.lua` (hint theo buffer, cắt ưu tiên phím duyệt/huỷ), `ui/hl.lua` (định nghĩa group `ShibaOk/Run/Fail/Idle/Key/Ref/Border…` **link** tới group chuẩn, có `cterm` dự phòng).
- i18n: `i18n/vi.lua`, `i18n/en.lua` (bảng khoá → chuỗi), `i18n.t(key, ...)`, thiếu khoá rơi về `en`; v0.1 chỉ `vi`.
- Phím: `keymaps.lua` đọc từ `opts.keys` (mặc định `<leader>S…`), phím đơn chỉ buffer-local.
- Thông báo trạng thái: `notify.lua` bọc `vim.notify`.

### 4.8 Harness (v0.1.5, mức hợp đồng)
`harness/harness.py` (đi kèm) với lệnh `start/stop/status --json/retry`, nhánh tích hợp và thư mục task theo cấu hình, khoá theo Feature, merge trong **worktree tích hợp riêng**, pidfile + heartbeat, log theo task, `retry` kiểm dirty, kiểm hash `state.json` sau task (E-H1–E-H6, E-H8–E-H11). Plugin chỉ gọi lệnh và đọc `status --json`; schema `status --json` chốt ở task đầu của v0.1.5.

## 5. Quy tắc nhất quán (cho AI agent làm task)

- **Đặt tên:** module `shiba.<area>.<name>`; hàm `snake_case`; highlight group `Shiba*`; khoá i18n `area.thing.state`; id feature `F\d{3}`; không `vim.g` cho trạng thái nội bộ (dùng module state).
- **Cấu trúc:** logic thuần trong `core/`, `proposal/`, `studio/hash.lua`, `i18n/` — **không** `vim.api`, không `vim.system`; I/O ở lớp biên.
- **Bất đồng bộ:** không dùng `:wait()` trên luồng UI (trừ `health`); callback của `vim.system` luôn `vim.schedule` trước khi chạm API Neovim; mọi tiến trình qua `proc.run()`.
- **Lỗi:** hàm trả `(result, err)` với `err` là bảng `{code, key, detail}`; `key` là khoá i18n; UI không `error()` ra người dùng; `:checkhealth` bắt các lỗi môi trường.
- **Ghi file:** chỉ `store/` và `proposal/apply.lua`; nguyên tử; kiểm hash trước khi ghi.
- **Phím:** phím đơn chỉ buffer-local trong buffer nomodifiable; mọi phím qua `keymaps.lua`.
- **Log/telemetry:** không gửi dữ liệu ra ngoài ngoài Provider/Studio; log cục bộ ở `.shiba/log/` (gitignore).
- **Test:** mỗi module thuần có test; Provider giả phát lại `spikes/S-1/stream-fixture.jsonl`; không test nào gọi LLM thật.

## 6. Cấu trúc dự án

```
shiba-ai-nvim/
├── lua/shiba/
│   ├── init.lua            # setup(opts)
│   ├── config.lua  keymaps.lua  notify.lua  health.lua
│   ├── core/               # feature.lua gates.lua drift.lua (thuần)
│   ├── store/              # state.lua fsio.lua
│   ├── proc.lua            # bọc vim.system
│   ├── providers/          # init.lua claude.lua context.lua
│   ├── proposal/           # parser.lua validate.lua diff.lua apply.lua
│   ├── studio/             # cli.lua hash.lua snapshot.lua sanitize.lua
│   ├── chat/               # buffers.lua send.lua refs.lua history.lua
│   ├── ui/                 # layout.lua diffview.lua mocklist.lua statusline.lua hint.lua hl.lua
│   ├── i18n/               # init.lua vi.lua en.lua
│   └── harness/            # client.lua (v0.1.5)
├── plugin/shiba.lua        # lệnh người dùng, lazy
├── harness/harness.py      # v0.1.5
├── tests/                  # spec + fixtures (S-1)
└── doc/shiba.txt           # help
```

## 7. Ánh xạ yêu cầu → kiến trúc (v0.1)

| FR | Nơi cài đặt |
|---|---|
| FR-1–FR-5 | `core/feature`, `store/state`, `studio/hash`, `ui/statusline`, `ui/mocklist` |
| FR-6, FR-17 | `providers/*`, `proposal/*`, sinh PRD ở `studio` + `chat` |
| FR-8–FR-12 | `chat/*`, `providers/claude`, `proposal/parser` |
| FR-13–FR-15 | `studio/*`, `ui/mocklist` |
| FR-18, FR-19 | `ui/diffview`, `proposal/diff`, `proposal/apply` |
| FR-21 | `store`, `chat/refs` |
| FR-25, 27, 29, 30 | `ui/layout`, `i18n`, `health`, `keymaps` |
| FR-31 | `providers` |
| NFR-1/2 | `proc`, stream gom/`vim.schedule` |
| NFR-4 | `providers` (không công cụ) + `proposal/validate` + `studio/snapshot` |

## 8. Rủi ro kiến trúc và việc chặn

1. **Parser HTML cho `sanitize.lua`** chưa có lựa chọn đã kiểm: cần spike nhỏ S-2 (treesitter `html` hay parser tự viết) trước task `studio/sanitize`.
2. **Neovim ≥ 0.10 và `vim.ui.open`** chưa kiểm trên máy thật; `health` phải báo phiên bản (S-3, nhỏ).
3. **Prompt injection** trong tài liệu (khối đề xuất giả): giảm bằng allow-list đường dẫn + xác nhận riêng + validate toàn lượt; cần test đối kháng.
4. **Tự dựng diff** là phần tốn công nhất của v0.1 (§4.5); nếu quá nặng, phương án B là mở `vimdiff` tạm.
5. **Schema `status --json` và `state.json`** chốt ở task đầu của từng epic.

## 9. Kiểm chứng

- Mọi FR v0.1 có nơi cài đặt (§7); mọi ràng buộc cứng của PRD có cơ chế (§4); không có phụ thuộc bắt buộc ngoài CLI đã nêu.
- Chưa kiểm: S-2 (HTML parser), S-3 (phiên bản Neovim), tải hiệu năng `hash` với project nhiều màn.
