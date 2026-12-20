# F004 — Feature, Bước và Cổng duyệt · PRD

> Nháp, chờ Huy duyệt. Thuộc v0.1 của `docs/PRD.md`: FR-1 (một phần), FR-2, FR-3, FR-4, FR-5 (bộ máy), FR-25 (bản rút gọn), NFR-5. Mock: `ws`, `newfeat`, `reopen`.

## Làm gì, vì sao
Đây là bước đưa **spec-driven** vào thực tế. Sau F004, Huy bấm `<leader>Sn` đặt tên một Feature; plugin cấp mã `F00x`, tạo `docs/features/F00x-<slug>/`, lưu trạng thái, mở Chat gắn vào Feature đó. Statusline luôn cho biết `F004 · prd · chờ duyệt`. `<leader>Sa` hỏi `[y/N]` rồi **duyệt Bước hiện tại** (không nhảy cóc); `<leader>Su` **mở lại** một Bước đã duyệt, các Bước sau bị đánh dấu `lệch` (không xoá). `<leader>Sw` mở Workspace rút gọn hiển thị Feature và 6 Bước. Chat không còn dùng Feature giả `F000` khi đã có Feature.

## Quyết định đã chốt (Huy bác nếu sai)
1. **Chưa có Mockup Studio** (feature sau). Nên: `project_id` lưu `""` ("chưa gắn Mockup"); Bước `mockup` duyệt tay được; **bộ máy phát hiện lệch** (`check_drift`) được xây và test đầy đủ nhưng chưa có nguồn Vân tay, nên chưa tự gắn `lệch` nguyên nhân (a). Feature Mockup sẽ đăng ký nguồn Vân tay cho `prd`.
2. **`chờ duyệt` là trạng thái suy ra**, không lưu: Bước hiện tại đang `working` mà tệp sản phẩm đã tồn tại (`prd.md`, `design.md`, `tasks.md` trong thư mục Feature) thì hiện "chờ duyệt". Duyệt Bước có tệp sản phẩm mà tệp chưa có → từ chối.
3. **Không duyệt cóc:** chỉ duyệt được Bước hiện tại = Bước đầu tiên chưa `approved`. Bước `stale` phải duyệt lại **theo thứ tự**.
4. **`harness` và `acceptance` duyệt tay** (kèm cảnh báo) cho tới khi có tích hợp harness v0.1.5 / màn nghiệm thu v0.2. `acceptance` duyệt xong = Feature `đã đóng`.
5. **Feature hiện hành** lưu ở `.shiba/current` (không commit). `.shiba/.gitignore` do plugin tạo (`chat/`, `snapshots/`, `log/`, `current`), để `state.json` commit được còn lịch sử chat thì không (sửa điểm F003 ghi nhận).
6. Mở lại một Bước: Bước đó về `working`; mọi Bước sau đã `approved/working` thành `stale` (lý do `mở lại`); Bước sau còn `pending` giữ nguyên. Không xoá gì, không rút code đã merge.

## Trong phạm vi
`core/feature` (máy trạng thái thuần), mở rộng schema `state.json`, `store/features` (cấp mã, slug, tạo, liệt kê, Feature hiện hành), `gates` (duyệt/mở lại/làm mới lệch có `[y/N]` liệt kê hệ quả), `ui/statusline`, `ui/confirm`, `ui/workspace` (panel Feature + Steps), nối `<leader>Sn/Sw/Sa/Su`, `:Shiba new|ws|approve|reopen|feature`, thông báo `vim.notify` mỗi lần đổi Bước (NFR-5), README.

## Ngoài phạm vi
Tạo Mockup/`projectId` thật, Vân tay Mockup, sinh PRD/design/tasks bằng AI, panel Tasks, màn nghiệm thu có tick, Picker, `g?` bảng phím, `en` dịch kỹ.

## Nghiệm thu
| AC | Tiêu chí | PRD |
|---|---|---|
| D1 | `core/feature`: khởi tạo, `current_step`, `approve` (không cóc, cần tệp sản phẩm), `reopen` (đánh `stale` các Bước sau), `check_drift` (Bước phụ thuộc cũng `stale`), bất biến — hàm không sửa state đầu vào | FR-3–5 |
| D2 | Schema `state.json` mở rộng (title, slug, created_at, stale_reason, approved_at) vẫn đọc được state cũ của F001 | §4.0.3 |
| D3 | `store/features`: mã tăng dần không trùng (quét cả `docs/features` và `.shiba`), slug bỏ dấu tiếng Việt, tạo thư mục và state, `.shiba/.gitignore`, Feature hiện hành | FR-1 |
| D4 | `gates.approve`: `[y/N]` liệt kê hệ quả (đề xuất đang chờ, cảnh báo harness, Bước sau còn `lệch`); không xác nhận thì không đổi; xác nhận thì lưu và thông báo | FR-3 |
| D5 | `gates.reopen`: chọn Bước, `[y/N]` nêu các Bước sẽ `lệch`, áp đúng; `gates.refresh_drift` | FR-4, FR-5 |
| D6 | `ui/statusline` chữ + ký hiệu (không chỉ màu), có chế độ `ascii`; `ui/workspace` hiển thị Feature + 6 Bước, phím `a u c n s q` buffer-local | FR-2, FR-25 |
| D7 | E2E headless: `<leader>Sn` → Feature → chat gắn Feature → tạo `prd.md` → `<leader>Sa` duyệt → `<leader>Su` mở lại → Bước sau `lệch`; `state.json` đúng ở từng điểm | UJ-1 |
| D8 | **Huy tự dùng** (kịch bản ở `tasks.md`) | AC-1 (một phần) |
