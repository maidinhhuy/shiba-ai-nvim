---
title: shiba-ai-nvim
status: final
created: 2026-12-19
updated: 2026-12-19
sources:
  - ../../ux-designs/ux-ai-nvim-plugin-2026-12-19/EXPERIENCE.md
  - ../../ux-designs/ux-ai-nvim-plugin-2026-12-19/DESIGN.md
  - Mockup Studio proj_mxtstw3h
---

# PRD: shiba-ai-nvim
*Tên tạm — xác nhận.*

## 0. Mục đích tài liệu

PRD cho chủ dự án (Huy) và các bước sau (design, break task, harness). Nó **suy ra từ mockup** (mockup-first, D14): hành vi và luồng lấy từ 10 màn của Mockup Studio `proj_mxtstw3h` (nguồn sự thật cho hành vi/luồng, D17); PRD thêm ràng buộc, hợp đồng phụ thuộc, tiêu chí nghiệm thu và ngoài phạm vi. Hai spine UX là nguồn bổ sung; PRD không chép lại bố cục hay phím từng màn. Khi PRD và mock lệch về **hành vi/luồng**, mock thắng; về **ràng buộc và nghiệm thu**, PRD thắng. Mỗi FR có nhãn phát hành: **v0.1** (Chat, Provider, Diff, trạng thái/cổng, cầu nối Mockup, sinh PRD/design), **v0.1.5** (harness E-H, panel Tasks, đóng Feature) hoặc **v0.2** (phần còn lại). Test chốt của v0.1 dùng bản ghi AI có sẵn, không dùng LLM thật. Mọi `[ASSUMPTION]` được liệt kê ở §11. `[ASSUMPTION]` đánh dấu chỗ suy diễn chưa được xác nhận.

## 1. Tầm nhìn

shiba-ai-nvim là plugin Neovim (nền LazyVim) giúp một lập trình viên làm việc với AI theo quy trình **spec-driven, mockup-first**: mô tả nghiệp vụ, AI dựng mockup, duyệt, rồi PRD, design, task, harness chạy, nghiệm thu. Mọi thứ diễn ra trong terminal, hoàn toàn bằng bàn phím, không gamification.

Giá trị với người đã quen Vim: không rời editor, không động tới chuột; chat là buffer, tài liệu và task là buffer; AI chỉ đề xuất, **plugin là bên duy nhất ghi file**, người dùng duyệt từng bước. Phát hành mã nguồn mở cho cộng đồng Neovim.

## 2. Người dùng mục tiêu

### 2.1 Jobs To Be Done
- Giao nghiệp vụ cho AI bằng lời và **nhìn thấy mockup** trước khi tốn công viết spec.
- Giữ chuỗi tài liệu nhất quán (mockup → PRD → design → task) mà không phải tự đồng bộ.
- Điều khiển và theo dõi harness ngay trong editor.
- Duyệt mọi thay đổi AI đề xuất, có kiểm soát và hoàn tác.

### 2.2 Không phải người dùng (v1)
Người cần GUI/chuột; người không dùng Neovim; team cần cộng tác thời gian thực.

### 2.3 Hành trình chính
- **UJ-1. Huy thêm "lịch sử chat" cho F004 từ ý tưởng tới nghiệm thu.**
  - **Persona + context:** Huy, lập trình viên dùng LazyVim, tối thứ Bảy, làm một mình.
  - **Entry state:** mở Neovim trong repo git có `docs/features/`, CLI Mockup Studio chạy được.
  - **Path (v0.1):** `<leader>Sn` tạo F004 → mô tả nghiệp vụ → AI dựng mockup → `<leader>Sm` xem trong browser → sửa bằng chat → duyệt mockup → AI sinh PRD kèm truy vết → duyệt → AI đề xuất design → duyệt → AI đề xuất `tasks.md` (qua Chat, người dùng duyệt từng hunk) → duyệt Cổng `tasks`.
  - **Path (v0.1.5):** `shiba://tasks` → `r` chạy task → `R`/`W` khi lỗi → mọi task `MERGED`/`WAIVED` → duyệt đóng F004. **(v0.2):** bẻ task tự động, `H`, nghiệm thu có tick.
  - **Climax:** Huy duyệt mockup; `prd.md` xuất hiện kèm bảng truy vết yêu cầu ↔ màn.
  - **Resolution:** v0.1: Feature dừng ở `tasks · đã duyệt`; v0.1.5: F004 đóng, mọi task xong.
  - **Edge case:** Huy sửa mockup sau khi PRD đã duyệt → PRD `lệch`; các Bước sau PRD cũng `lệch` cho tới khi duyệt lại từng Bước.
- **UJ-2. Người cộng đồng cài plugin lần đầu.** *Hoãn, cập nhật sau (D22); chặn việc publish.*

## 3. Glossary

- **Feature** — Đơn vị công việc `F00x-<slug>` gồm Mockup, PRD, design, tasks; có đúng một **Bước** hiện tại.
- **Bước** — Một trong: `mockup`, `prd`, `design`, `tasks`, `harness`, `nghiệm thu`.
- **Cổng** — Hành động duyệt của người dùng để rời một Bước. AI không bao giờ duyệt.
- **Lệch** — Trạng thái của một Bước đã duyệt khi (a) Vân tay đầu vào đổi so với Mốc duyệt, hoặc (b) một Bước đứng trước nó được mở lại (mọi Bước sau Bước được mở lại đều `lệch`). Chỉ gỡ được bằng cách duyệt lại chính Bước đó.
- **Vân tay** — Hash chuẩn hoá của đầu vào một Bước (với `prd`, ghi **lúc sinh PRD** và so lại lúc duyệt PRD): với `prd` là hash Mockup (xem FR-5), với `design` là hash `prd.md`, với `tasks` là hash `design.md`.
- **Mốc duyệt** — Vân tay được ghi lại tại lúc duyệt Cổng của một Bước, lưu ở **Kho trạng thái**.
- **Kho trạng thái** — Thư mục `.shiba/` trong repo (commit được) chứa Bước, Mốc duyệt, snapshot; AI và worker harness không có quyền ghi vào đó.
- **Chat** — Cặp buffer `shiba://chat/F00x` (log, ft `shibachat`, nomodifiable) và `.../input` (soạn thảo).
- **Đề xuất** — Thay đổi tài liệu/code mà AI muốn áp; chỉ có hiệu lực sau khi duyệt trong **Diff**.
- **Diff** — Màn duyệt Đề xuất theo hunk.
- **Tham chiếu** — Chuỗi trong chat trỏ tới tài liệu, task hoặc file (`prd.md §3`, `TASK-072`, `src/refs.lua:40`).
- **Mockup** — Project Mockup Studio của Feature.
- **Màn hình** — Một trang HTML trong Mockup, có id và route (vd `ws`, `/ws`).
- **Luồng** — Liên kết có nhãn giữa hai Màn hình (`data-goto`).
- **Picker** — Màn tìm và mở tài liệu của Feature.
- **Task** — Contract `tasks/TASK-*.md` do **Harness** chạy.
- **Harness** — `harness.py` đi kèm plugin, chạy Task trong worktree riêng.
- **Provider** — CLI AI mà plugin gọi (`claude` trước).
- **Workspace** — Màn tổng `ws`: panel `[1] Feature`, `[2] Steps`, `[3] Tasks`, tài liệu và chat.

## 4. Phụ thuộc và hợp đồng

### 4.0.1 Mockup Studio
Kênh duy nhất là **CLI `mockup-studio`** (không dùng MCP, không đọc `.mockup-data`). Lệnh dùng: `project list/create/show --json`, `screen list/get/upsert/patch/delete`, `flow list/link/unlink`. Plugin yêu cầu Studio cài sẵn và phiên bản tối thiểu `[ASSUMPTION]`; `:checkhealth shiba` kiểm tra. Yêu cầu cho Studio (O-8): `flow list --json` đã có; còn thiếu: deep-link tới từng màn. Nếu chưa có, FR-14 mở trang tổng cộng tên màn trong thông báo. Snapshot ghi cả luồng ngầm (suy ra từ `data-goto`) và giới hạn kích thước snapshot (bỏ snapshot cũ nhất quá N=20). Người dùng cộng đồng tự cài và chạy Studio; README nêu rõ.

**Hash chuẩn hoá (dùng cho Vân tay Mockup).** SHA-256 của JSON chuẩn hoá gồm, theo thứ tự id: mỗi Màn hình `{id, title, route, device, html}` và mỗi Luồng `{from, to, label}` sắp xếp. **Loại trừ** x/y/width/height và `versions[]`, nên auto-layout hay lịch sử phiên bản không gây `lệch` giả. Chi phí kiểm là 1+N lần chạy CLI nên chỉ kiểm khi mở Feature, khi `<leader>Sm`, và trước khi duyệt Cổng; sửa rồi hoàn lại đúng nội dung thì không `lệch`.

**Snapshot và hoàn tác Mockup.** Snapshot = JSON thô từ `screen get` của mọi màn và `flow list`, lưu trong `.shiba/`. Khôi phục = `screen upsert`/`delete` và `flow link`/`unlink` để đưa tập màn/luồng về snapshot; kết quả **khớp trên các trường hash** (id, title, route, device, html, luồng), không bảo đảm khớp toạ độ hay `versions[]`. `project export` không dùng cho snapshot (chỉ ghi HTML).

### 4.0.2 Provider
- **Chế độ không-ghi:** Provider được gọi không có công cụ ghi file và không chạy lệnh; plugin tự dựng ngữ cảnh và gửi vào prompt. Ngữ cảnh gồm tài liệu của Feature và file mà người dùng nêu, **không** gồm file khớp danh sách chặn (`.env*`, khoá, `*.pem`, cấu hình cá nhân). Cờ `claude` CLI xem spike S-1; dự phòng là chạy `claude -p` không bật công cụ nào.
- **Giao thức đề xuất:** Provider trả văn bản chứa các khối có cấu trúc: ` ```diff path=<file> ` (unified diff), ` ```new-file path=<file> `, ` ```mockup-op ` (JSON, schema từng op ở design: `upsert-screen`, `patch-screen`, `delete-screen`, `link-flow`, `unlink-flow`). Khối sai định dạng bị từ chối nguyên khối, không áp một phần.
- **Allow-list đường dẫn:** `path=` phải qua `realpath` nằm trong repo, ngoài `.git/` và `.shiba/`. Hunk chạm `verification` hoặc `allowed_write` trong `tasks/TASK-*.md` (harness chạy lệnh trong shell) đòi xác nhận riêng `[y/N]` nêu rõ lệnh sẽ chạy.
- **Ranh giới `mockup-op`:** chỉ tác động `projectId` của Feature; id qua `sanitizeId`; HTML truyền bằng `--stdin`; mọi `delete-screen`/`unlink-flow` và batch > 5 thao tác đòi `[y/N]`.
- **Mockup do AI viết:** lọc bằng **parser allow-list** (không cắt chuỗi): bỏ `<script>` và thuộc tính `on*`, **giữ đúng** thẻ `<script src>` Tailwind CDN mà mọi màn cần và `data-goto`. Chạy sau snapshot. Sửa mockup tự áp sau snapshot, không qua Diff (đã xác nhận); người dùng xem lại bằng `<leader>Sm`; cổng duyệt liệt kê các thao tác đã áp (FR-3).
- **Spike S-1 đã xong (đạt):** `claude -p --tools "" --setting-sources "" --strict-mcp-config --no-session-persistence --output-format stream-json --verbose --include-partial-messages < /dev/null` cho `tools: []`, không ghi được file, stream `text_delta` tách được khối đề xuất. Fixture, định dạng đề xuất và schema `mockup-op`: `spikes/S-1/`. Chưa kiểm: prompt injection, huỷ giữa stream, lượt dài (việc của design/test).
- Kiểm thử "không ghi": test chạy Provider trong thư mục chỉ-đọc và xác nhận không file nào đổi (AC-5).
- Riêng tư: README cảnh báo dữ liệu nhạy cảm và prompt injection trong tài liệu.

### 4.0.3 Kho trạng thái
`.shiba/` trong repo: `.shiba/F00x/state.json` (Bước, Mốc duyệt, `projectId`, `WAIVED`) được **commit**; `snapshots/` và `chat/` nằm trong `.gitignore` (không đẩy lịch sử chat lên git). Ghi nguyên tử (tệp tạm rồi đổi tên). Plugin **không coi `.shiba/` là ranh giới bảo mật chống clone không tin cậy**: nó validate schema, và **xác nhận `projectId` với người dùng lần đầu mở** trên máy này trước khi dùng cho khôi phục. Worker harness và AI không có quyền ghi (E-H6, đo bằng so hash `state.json` trước/sau mỗi task). Schema chi tiết để design. `git revert` một lần duyệt không tự đổi trạng thái; plugin phát hiện qua Vân tay và đánh `lệch`. `:checkhealth shiba` báo nếu `docs/` chưa git theo dõi.

### 4.0.4 Harness: epic E-H (viết lại `harness.py`, **v0.1.5**)
**Hiện trạng:** `harness.py` là script không tham số; trạng thái trong SQLite; không khoá; nhánh tích hợp gán cứng `feat/epic-integration`; `MAX_CONCURRENCY=4`; lệnh worker gán cứng; dùng `git worktree remove --force` không kiểm dirty; bước merge chạy `git checkout <integration>` và `git reset --hard HEAD~1` **ngay trong working tree của người dùng**. Cần các thay đổi sau:
- **E-H1** Lệnh `start <TASK-id>`, `stop <TASK-id>`, `status --json` (schema ở design; gồm `depends_on`, trạng thái, lần thử, thời gian, `last_error`). Plugin không đọc SQLite trực tiếp.
- **E-H2** Nhánh tích hợp và thư mục task theo Feature, cấu hình được.
- **E-H3** Khoá theo Feature (NFR-8) và khoá `feature:` trong DB dùng chung.
- **E-H4** `retry` chỉ xoá worktree và nhánh `agent/task-N` của chính task, **sau khi kiểm dirty**; có thay đổi chưa commit ngoài kết quả task thì hỏi `[y/N]` kèm danh sách file.
- **E-H5** `MAX_CONCURRENCY` cấu hình được, mặc định 1 (đã xác nhận).
- **E-H6** Ranh giới ghi: worker chỉ ghi trong `allowed_write`; `.shiba/` bị loại trừ và plugin kiểm hash `state.json` sau mỗi task; vi phạm → `FAILED`.
- **E-H8** **Merge trong một worktree tích hợp riêng**; không bao giờ `checkout` hay `reset --hard` ở working tree của người dùng.
- **E-H9** Giám sát tiến trình: pidfile + heartbeat để `stop` và phát hiện `mất tiến trình` (DB hiện không có cột pid).
- **E-H10** Log theo task được lưu (FR-22 cần), không chỉ stdout và `last_error`.
- **E-H11** Lệnh worker cấu hình được (không gán cứng `cargo`/`AGY_CMD`).
- **E-H7 (v0.2)** `start --all` theo `depends_on`, dừng khi có task `FAILED`.

Worker harness chạy AI **có quyền ghi** trong worktree riêng; lời hứa "AI không đổi trạng thái duyệt" (AC-2) áp dụng cho Provider của chat; với worker được bảo đảm bằng E-H6.

## 5. Tính năng

### 5.1 Vòng đời Feature và cổng duyệt
**Description:** Mỗi Feature đi qua sáu Bước theo thứ tự; trạng thái luôn hiện ở statusline và `[2] Steps`. Realizes UJ-1.

#### FR-1 (v0.1): Tạo Feature
`<leader>Sn` tạo `docs/features/F00x-<slug>/`, tạo Mockup qua CLI Studio, lưu `projectId` vào Kho trạng thái và mở Chat.
**Consequences:** mã `F00x` tăng dần, không trùng; statusline `F00x · mockup · đang làm`.

#### FR-2 (v0.1): Hiển thị Bước
Statusline và `[2] Steps` hiện Bước với chữ và ký hiệu.
**Consequences:** đổi Bước cập nhật ≤ 1 s và gọi `vim.notify` một dòng.

#### FR-3 (v0.1): Duyệt Cổng có xác nhận
`<leader>Sa` hỏi `[y/N]` rồi duyệt Bước hiện tại và ghi Mốc duyệt (Vân tay đầu vào).
**Consequences:** prompt `[y/N]` **liệt kê** đề xuất đang chờ, độ lệch Vân tay so với Mốc duyệt trước, và các thao tác mockup đã áp từ lần xem gần nhất; chỉ plugin ghi `.shiba/`; không xác nhận thì không đổi.

#### FR-4 (v0.1): Mở lại Bước
`<leader>Su` mở lại Bước đã chọn (mặc định Bước hiện tại hoặc Bước trước) để sửa.
**Consequences:** **mọi** Bước sau Bước được mở lại **không bị xoá hay reset**; chúng bị đánh dấu `lệch` (nguyên nhân (b)) cho tới khi duyệt lại. Code đã merge không bị rút. Màn `reopen` minh hoạ.

#### FR-5 (v0.1 cho PRD; v0.2 cho design/tasks): Phát hiện Lệch bằng Vân tay
Khi **sinh** PRD, plugin ghi Vân tay Mockup; khi duyệt PRD, so lại — khác nhau (sửa mockup trong lúc đọc bản nháp) thì PRD không duyệt được cho tới khi sinh lại. Với các Bước khác, Mốc duyệt = Vân tay đầu vào tại lúc duyệt. Khi mở Feature, khi `<leader>Sm`, và trước khi duyệt, plugin tính lại Vân tay; khác Mốc duyệt thì Bước đã duyệt thành `lệch` (nguyên nhân (a)). Mỗi Bước chỉ gỡ `lệch` khi được duyệt lại.
**Consequences:** v0.1 chỉ áp cho `prd` (đầu vào là Mockup); phát hiện cả sửa qua chat lẫn sửa tay trong Studio vì dựa trên nội dung; `mockup-list` hiện màn/luồng đổi và yêu cầu liên quan; `lệch` chặn sang Bước sau; duyệt lại PRD ghi Mốc duyệt mới của PRD và các Bước sau vẫn `lệch` tới khi duyệt lại từng Bước.

#### FR-6 (v0.1): Sinh design
Sau khi duyệt `prd`, AI đề xuất `design.md` (qua Diff); duyệt Cổng `design` để sang `tasks`. Ngữ cảnh gồm PRD và file mã người dùng nêu (theo §4.0.2).

#### FR-7 (v0.1.5 đóng đơn giản; v0.2 nghiệm thu có tick): Hoàn tất Harness và đóng Feature
Bước `harness` hoàn tất khi mọi Task là `MERGED` hoặc `WAIVED` (xem FR-23). v0.1.5: Cổng `nghiệm thu` là một lần `<leader>Sa` có `[y/N]` đóng Feature (`F00x · đã đóng`, chỉ đọc, mở lại bằng FR-4). v0.2: màn `accept` liệt kê từng AC của PRD kèm ô tick; **phải tick đủ** mới đóng được.

### 5.2 Chat
**Description:** Chat là hai buffer thường, output AI hiện đầy đủ (D11). Realizes UJ-1.

#### FR-8 (v0.1): Mở và soạn Chat
Log (nomodifiable) ở trên, buffer input ở dưới. Gõ ở input bằng `i`; **gửi bằng `<CR>` ở Normal của input** (`<CR>` ở Insert là xuống dòng; mock `newfeat` hiển thị đúng như vậy).
**Consequences:** không dùng floating window; không dùng `<C-s>` (xung đột XOFF).

#### FR-9 (v0.1): Dừng, timeout, chạy lại
`<C-c>` dừng AI; có timeout cấu hình; `<leader>Sr` chạy lại lượt cuối.
**Consequences:** dừng giữ phần đã stream; Neovim không bị chặn; lỗi xác thực/giới hạn tốc độ hiện nguyên nhân, không retry âm thầm.

#### FR-10 (v0.1): Mở mục dưới con trỏ
Trong log, `<CR>`/`gf` có **một** nghĩa: mở mục dưới con trỏ (Tham chiếu hoặc dòng Đề xuất). `]u`/`[u` nhảy lượt.
**Consequences:** Tham chiếu khớp nhiều đích: v0.1 liệt kê bằng `vim.ui.select`, v0.2 mở Picker; không đoán.

#### FR-11 (v0.1): Lưu và phục hồi lịch sử
Lịch sử Chat lưu thành file trong `.shiba/chat/` (gitignore) và phục hồi sau khi tắt Neovim.
**Consequences:** mất kết nối giữa chừng giữ lịch sử và đánh dấu lượt lỗi.

#### FR-12 (v0.1): Dòng Đề xuất
Khi AI đề xuất sửa, log hiện `[chờ duyệt] sửa N file (+a −b)`; `<CR>` mở Diff. Không duyệt được ngay trong Chat.

### 5.3 Mockup-first
**Description:** Nghiệp vụ dựng thành mockup trước; PRD suy ra từ mockup (D14, D16–D18). Realizes UJ-1.

#### FR-13 (v0.1): Dựng và sửa Mockup bằng lời
Người dùng mô tả nghiệp vụ trong Chat; AI trả khối `mockup-op` (§4.0.2); plugin snapshot, lọc script, rồi thực hiện qua CLI Studio.
**Consequences:** mỗi lần sửa Chat tóm tắt thay đổi; hoàn tác bằng snapshot gần nhất; không có trình sửa HTML trong plugin.

#### FR-14 (v0.1): Mở Màn hình trong browser
`<leader>Sm` (hoặc `o` trong `mockup-list`) mở Màn hình trong browser theo §4.0.1.
**Consequences:** Studio không chạy → thông báo nguyên nhân và cách khởi động.

#### FR-15 (v0.1): Danh sách Mockup
Buffer `shiba://mockup/F00x` liệt kê Màn hình, route, trạng thái, Luồng, yêu cầu liên quan và cờ `lệch`.

#### FR-16 (v0.2): Bản văn bản của Mockup
`t` trong `mockup-list` hiện mô tả văn bản từng màn để duyệt không cần browser. `[ASSUMPTION: D28; nguồn sinh văn bản — O-2]`

#### FR-17 (v0.1): Sinh PRD có truy vết, plugin kiểm
Khi duyệt Cổng `mockup`, AI đề xuất `prd.md` nháp kèm bảng truy vết yêu cầu ↔ Màn hình/Luồng. **Plugin kiểm bảng**: mỗi FR phải trỏ tới Màn hình/Luồng có thật trong Mockup.
**Consequences:** mỗi FR phải trỏ tới Màn hình/Luồng có thật **hoặc** khai báo `non-ui: <lý do>` (cho FR cấu hình/nền); bảng không hợp lệ → PRD không vào hàng chờ duyệt, báo FR thiếu; không sinh được PRD thì giữ Bước `mockup · đã duyệt`, báo lỗi một dòng, không tạo `prd.md` rỗng, `<leader>Sr` chạy lại.

### 5.4 Duyệt thay đổi
#### FR-18 (v0.1): Duyệt theo hunk
Diff: `]h`/`[h` chọn hunk, `a` chấp nhận, `r` từ chối, `q` thoát.
**Consequences:** chỉ hunk đã chấp nhận được plugin ghi; file đổi trên đĩa trong lúc duyệt thì Diff bị bỏ, không áp lệch dòng; hoàn tác bằng undo/git (§4.0.3).

#### FR-19 (v0.1): Chấp nhận hết có xác nhận
`A` chấp nhận mọi hunk còn lại sau `[y/N]`.

### 5.5 Tài liệu
#### FR-20 (v0.2): Picker tài liệu
`<leader>Sf` mở Picker lọc tài liệu của Feature, có xem trước; `<Esc>` ở Insert chỉ về Normal.
**Consequences:** không kết quả → "Không khớp".

#### FR-21 (v0.1): Bố cục tài liệu trong repo
`docs/features/F00x-<slug>/{prd,design,tasks}.md` và `tasks/TASK-*.md` (D21, đã xác nhận).

### 5.6 Điều khiển Harness
**Description:** Điều khiển và theo dõi Harness từ Neovim (D9) theo §4.0.4. Realizes UJ-1.

#### FR-22 (v0.1.5): Bảng Task
`shiba://tasks`: ID, tiêu đề, trạng thái, số lần thử, thời gian; trạng thái rỗng "Chưa có task. Duyệt `tasks.md` trước."; `<CR>` xem log/diff, `gf` mở contract.

#### FR-23 (v0.1.5; `H` ở v0.2): Chạy, dừng, retry, bỏ qua
`r` chạy task, `x` dừng, `R` retry, `W` waive (ghi lý do vào `state.json`; task thành `WAIVED`, tính là hoàn tất cho FR-7; task phụ thuộc được mở khoá; đã xác nhận), theo E-H1–E-H6. `H` chạy cả Feature (hỏi `[y/N]`) theo E-H7 ở v0.2.
**Consequences:** `RUNNING` hiện thời gian, không spinner; hết lượt retry hiện `FAILED 3/3` kèm `R`/`W`; harness chết giữa chừng → task kẹt đánh dấu `mất tiến trình`.

#### FR-24 (v0.2): Bẻ task tự động từ design
Sau khi duyệt `design`, AI đề xuất `tasks.md` và `TASK-*.md` qua Diff. Ở v0.1 người dùng tạo task qua đề xuất thông thường trong Chat (có xác nhận riêng khi chạm `verification`/`allowed_write`, §4.0.2).

### 5.7 Workspace và khả năng tiếp cận
#### FR-25 (v0.1): Workspace dạng panel
`<leader>Sw` mở Workspace; thanh hint phím luôn hiện, đổi theo buffer; `g?` mở bảng phím đầy đủ.

#### FR-26 (v0.2): Terminal hẹp
< 100 cột ẩn cột trái; < 20 dòng chỉ buffer + statusline; thanh hint không cắt âm thầm phím duyệt/huỷ.

#### FR-27 (v0.1 `vi`; `en` ở v0.2): Locale
Chuỗi giao diện theo khoá, mặc định theo `vim.v.lang`, thiếu khoá rơi về `en`. Ngôn ngữ tài liệu sinh ra đặt theo Feature, tách khỏi ngôn ngữ giao diện. (D23)

#### FR-28 (v0.2): Chế độ ASCII, không phụ thuộc màu
Option `ascii`; chữ là tín hiệu chính; `ambiwidth=double` tự bật `ascii`. (D26) *(Trong v0.1 chữ vẫn là tín hiệu chính.)*

#### FR-29 (v0.1): Highlight kế thừa và health
Màu qua highlight link; `:checkhealth shiba` báo tương phản dưới 4.5:1/3:1, thiếu CLI Studio/Provider/harness, `docs/` chưa git theo dõi. (D27)

#### FR-30 (v0.1): Phím cấu hình được
Tiền tố mặc định `<leader>S` `[ASSUMPTION: D24]`; mọi phím cấu hình lại được; phím đơn chỉ buffer-local trong buffer nomodifiable.

### 5.8 Provider
#### FR-31 (v0.1): Lớp Provider
`claude` mặc định, CLI khác thêm sau; theo hợp đồng không-ghi §4.0.2. Thiếu CLI → thông báo một dòng, không crash.

## 6. Yêu cầu phi chức năng

- **NFR-1 Không chặn.** AI bất đồng bộ; phím phản hồi < 50 ms khi stream.
- **NFR-2 Stream nhẹ.** Gom theo dòng; không cướp con trỏ nếu người dùng đã cuộn.
- **NFR-3 Tương thích.** Neovim ≥ 0.10 `[ASSUMPTION]`, LazyVim; trang accessibility nêu môi trường đã thử.
- **NFR-4 Quyền ghi.** Provider của chat không có quyền ghi file/chạy lệnh; plugin ghi file chỉ qua Diff đã duyệt và ghi Mockup chỉ qua CLI Studio sau snapshot. Ngoại lệ có chủ đích: worker Harness ghi trong worktree riêng, giới hạn bởi `allowed_write`, loại trừ `.shiba/` (E-H6).
- **NFR-5 Thông báo trạng thái.** Mỗi chuyển Bước/task gọi `vim.notify`.
- **NFR-6 Tối giản.** Không hoạt ảnh, không gamification.
- **NFR-7 Riêng tư.** Chỉ gửi Provider tài liệu của Feature và Tham chiếu người dùng nêu; README cảnh báo dữ liệu nhạy cảm và prompt injection.
- **NFR-8 Đồng thời.** Hai Neovim cùng repo: khoá theo Feature, bên sau chỉ đọc.

## 7. Chỉ số thành công

| Chỉ số | Mục tiêu v0.1 | Đối trọng |
|---|---|---|
| UJ-1 phần v0.1 chạy trọn không dùng chuột (luận điểm: no-mouse khả thi) | 1 lần chạy thật trên repo của Huy; AC-1 qua fixture | Số lần phải mở file ngoài plugin |
| Mockup-first rút ngắn vòng lặp (luận điểm: mockup tránh làm lại PRD) | Số lần PRD bị `lệch` sau khi duyệt, theo dõi | Số lần sửa mockup trước khi duyệt |
| An toàn (luận điểm: duyệt tường minh) | 0 file bị ghi ngoài Diff/CLI Studio trong test | Số lần phải hoàn tác sau khi chấp nhận |
| Sẵn sàng publish (v0.2) | UJ-2 xong, README + trang accessibility | Số issue cài đặt lần đầu |

## 8. Ngoài phạm vi (v1)
GUI/chuột và floating chat; gamification; soạn HTML mockup trong plugin; xem mockup trong terminal (ảnh); cộng tác nhiều người; gọi API LLM trực tiếp; AI tự duyệt Cổng; AI chạy lệnh hay ghi file trực tiếp.

## 9. Truy vết yêu cầu ↔ Mockup

Mock thật (10 màn, proj_mxtstw3h): `ws`, `newfeat`, `chat`, `mocklist`, `picker`, `diff`, `tasks`, `prdtrace`, `reopen`, `accept`. Các cột "mock" chỉ ghi điều mock **thực sự** minh hoạ.

| Màn mock | Phát hành | Minh hoạ | FR |
|---|---|---|---|
| `ws` | v0.1 | Panel Feature/Steps/Tasks, hint, statusline, `<leader>Sf/Sm` | FR-2, FR-3, FR-25 |
| `newfeat` | v0.1 | Tạo feature, chat mô tả nghiệp vụ | FR-1, FR-13 |
| `chat` | v0.1 | Chat log, tham chiếu, dòng đề xuất | FR-8, FR-10, FR-12 |
| `mocklist` | v0.1 | Màn/luồng, yêu cầu liên quan, cờ `lệch` | FR-5, FR-14, FR-15 |
| `picker` | v0.2 | Picker + xem trước | FR-20 |
| `diff` | v0.1 | Duyệt hunk `a`/`r`/`A` | FR-18, FR-19 |
| `tasks` | v0.1.5 (hint `H` thuộc v0.2) | Bảng task, log, lỗi, hint `r x R H` | FR-22, FR-23 |
| `prdtrace` | v0.1 | PRD nháp, bảng truy vết có cột kiểm, lỗi khi FR trỏ tới màn không tồn tại | FR-17 |
| `reopen` | v0.1 | Mở lại bước, xác nhận `[y/N]`, các bước sau `lệch` không bị xoá | FR-4, FR-5 |
| `accept` | v0.2 (bản có tick) | Nghiệm thu: tick từng AC, đóng Feature khi đủ tick | FR-7 |

**FR không có mock** (spine/PRD là nguồn): FR-6, FR-9, FR-11, FR-16, FR-21, FR-24, FR-26–FR-31, NFR-1–8. Link `chat → diff` đã khai báo (`<CR>` trên `[chờ duyệt]`) và `picker` đã sửa hint `<Esc>` (Insert về Normal, Normal đóng).

## 10. Tiêu chí nghiệm thu

Nhãn trong ngoặc là bản phát hành mà AC phải đạt. Test của v0.1 dùng Provider giả phát lại bản ghi (recorded fixture).

| AC | Mô tả | FR/NFR |
|---|---|---|
| AC-1 *(v0.1)* | Kịch bản UJ-1 phần v0.1 (tạo Feature → mockup → duyệt → PRD → design → `tasks.md` → duyệt Cổng `tasks`) chạy trọn trên repo mẫu không chuột, với Provider giả | FR-1–FR-3, FR-6, FR-8–FR-13, FR-17, FR-18, FR-21, FR-25 |
| AC-2 *(v0.1)* | Duyệt Cổng đòi `[y/N]` và liệt kê đề xuất chờ/độ lệch/thao tác mockup đã áp; Provider của chat không có đường đổi `.shiba/` | FR-3, NFR-4 |
| AC-3 *(v0.1)* | Sửa Mockup sau khi sinh/duyệt PRD đặt PRD sang `lệch`/không duyệt được; sửa rồi hoàn lại đúng nội dung thì không; auto-layout không gây `lệch` | FR-5 |
| AC-4 *(v0.1)* | Bảng truy vết bị từ chối nếu FR không `non-ui` trỏ tới Màn hình/Luồng không tồn tại | FR-17 |
| AC-5 *(v0.1)* | Provider chạy trong thư mục chỉ-đọc không đổi file; snapshot → sửa → khôi phục cho cùng hash trên các trường hash; `mockup-op` sai schema bị từ chối; xoá/batch > 5 đòi `[y/N]`; HTML lọc giữ Tailwind CDN và bỏ script khác | FR-13, FR-31, §4.0.2 |
| AC-6 *(v0.1)* | Diff bỏ hunk khi file đổi trên đĩa; chỉ hunk đã chấp nhận được ghi; `path=` ngoài repo/`.git`/`.shiba` bị từ chối; hunk chạm `verification`/`allowed_write` đòi xác nhận riêng | FR-18, FR-19, §4.0.2 |
| AC-7 *(v0.1)* | `<C-c>`, timeout, mất kết nối không mất lịch sử; `<leader>Sr` chạy lại; lỗi auth/rate-limit hiện nguyên nhân | FR-9, FR-11 |
| AC-8 *(v0.1)* | `:checkhealth shiba` báo đúng khi thiếu CLI Studio/Provider/harness, tương phản dưới ngưỡng, `docs/` chưa git theo dõi | FR-29 |
| AC-9 *(v0.1)* | Chat gồm log nomodifiable + input; `<CR>` log mở đúng một mục; phím phản hồi < 50 ms khi stream | FR-8, FR-10, FR-12, NFR-1, NFR-2 |
| AC-10 *(v0.1)* | Tạo Feature sinh `F00x` không trùng; `<leader>Sm` mở Mockup hoặc báo lỗi; `mockup-list` hiện cờ `lệch` và màn/luồng đổi | FR-1, FR-14, FR-15 |
| AC-11 *(v0.1)* | Mở lại một Bước đánh `lệch` mọi Bước sau, không xoá dữ liệu, chỉ gỡ khi duyệt lại; task đã merge giữ nguyên | FR-4 |
| AC-12 *(v0.1)* | Locale `vi` đủ khoá; phím cấu hình được; phím đơn chỉ buffer-local trong buffer nomodifiable; Workspace hiện panel + hint | FR-27 (vi), FR-30, FR-25 |
| AC-13 *(v0.1.5)* | `retry` chỉ xoá worktree/nhánh của chính task, hỏi khi dirty; `W` cho phép hoàn tất Bước `harness`; `mất tiến trình` được phát hiện | FR-23, FR-7, E-H4, E-H9 |
| AC-14 *(v0.1.5)* | **Chạy harness không đổi nhánh hiện tại và không đụng file chưa commit của người dùng** (merge trong worktree riêng); worker đổi `.shiba/` → `FAILED` | E-H6, E-H8 |
| AC-15 *(v0.1.5)* | Hai Neovim cùng repo: bên sau chỉ đọc; không hỏng `.shiba/` khi ghi đồng thời; log task xem lại được | NFR-8, E-H3, E-H10, FR-22 |
| AC-16 *(v0.2)* | `en` đủ khoá, thiếu khoá rơi về `en`; `ascii` và `ambiwidth=double` không vỡ cột | FR-27, FR-28 |
| AC-17 *(v0.2)* | Terminal < 100 cột / < 20 dòng; Picker; nghiệm thu có tick phải đủ; `H` dừng khi `FAILED`; bẻ task tự động; drift cho design/tasks; bản văn bản mockup | FR-26, FR-20, FR-7, E-H7, FR-24, FR-5, FR-16 |
| NFR-3, 5, 6, 7 | Kiểm qua trang accessibility/README và `vim.notify`; không có AC riêng | NFR-3, 5, 6, 7 |

## 11. Rủi ro, giả định và việc mở

**Giả định còn mở (`[ASSUMPTION]`)**: `<leader>S` (D24); bản văn bản mockup (D28, v0.2); Neovim ≥ 0.10 và phiên bản CLI Studio tối thiểu.

**Đã xác nhận (19/12/2026):** sửa mockup tự áp sau snapshot; `MAX_CONCURRENCY=1`; `WAIVED` mở khoá task phụ thuộc; hash chuẩn hoá bỏ toạ độ/`versions[]`; snapshot JSON thô; khối đề xuất `diff`/`new-file`/`mockup-op`; `.shiba/` trong repo với `chat/` và `snapshots/` gitignore.

**Rủi ro còn lại khi chốt:** (1) ước lượng v0.1 vẫn lớn cho một người — đã chấp nhận, xử lý bằng cách chia v0.1 thành các feature nhỏ chạy được riêng khi break task và đo lại sau feature đầu; (2) spike S-1 đạt nhưng chưa kiểm prompt injection và huỷ giữa stream; (3) bản sửa cuối chưa qua review lần 4.

| # | Mục | Chủ | Điều kiện xem lại |
|---|---|---|---|
| ~~S-1~~ | Spike Provider không-ghi — **đã xong, đạt** (`spikes/S-1/REPORT.md`); còn kiểm prompt injection và huỷ giữa stream | Design/test | Design |
| O-1 | Tiền tố `<leader>S` | Huy | Design (keymap) |
| O-2 | Nguồn sinh bản văn bản mockup | Huy | Trước v0.2 |
| O-4 | UJ-2 cài lần đầu | Huy | Trước publish |
| O-5 | Phiên bản Neovim và CLI Studio tối thiểu | Huy | Design |
| O-6 | Mật độ chat: đầy đủ hay fold | Huy | Sau khi dùng thực tế |
| O-8 | Studio: deep-link tới từng màn (`flow list --json` đã có) | Studio | Trước FR-14 đầy đủ |
| O-9 | Giới hạn chi phí gọi Provider khi chạy nhiều task | Huy | v0.2 (`H`) |
| O-11 | Schema `.shiba/state.json` và `status --json` | Design | Design |
| O-12 | Sửa mockup tự áp (đã chốt, xem lại nếu hay phải hoàn tác) | Huy | Sau khi dùng thực tế |
| ~~O-3, O-7, O-10~~ | Harness đi kèm; mock bổ sung; cắt phạm vi — **đã chốt** | — | — |
