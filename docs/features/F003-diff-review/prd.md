# F003 — Diff view: duyệt và áp đề xuất · PRD

> Nháp, chờ Huy duyệt. Thuộc v0.1 của `docs/PRD.md` (FR-18, FR-19, AC-6, NFR-4); nối vào Chat của F002. Mock: màn `diff` (`proj_mxtstw3h`).

## Làm gì, vì sao
Đây là lần đầu **plugin ghi file**. Sau F003, khi AI trả khối `diff`/`new-file`, Huy bấm `<CR>` trên dòng `[chờ duyệt]` để mở Diff, duyệt từng hunk (`a` chấp nhận, `r` từ chối, `A` chấp nhận hết sau `[y/N]`, `q` về chat); chỉ hunk được chấp nhận mới được ghi xuống đĩa. Lịch sử duyệt được nhớ: mở lại Chat thấy dòng `[chờ duyệt]`/`[đã duyệt]` đúng (sửa thiếu sót F002).

## Quyết định thiết kế đã chốt (Huy bác nếu sai)
1. **`a` áp hunk ngay** (ghi nguyên tử), không gom đến lúc thoát. Mỗi hunk một thao tác rõ ràng; hoàn tác bằng undo của Neovim hoặc `git` (PRD §4.0.3).
2. **Khớp hunk theo nội dung, không theo số dòng.** AI hay ghi sai số dòng, nên hunk khớp khi các dòng ngữ cảnh + dòng xoá xuất hiện **đúng một chỗ** (ưu tiên vị trí gần số dòng khai báo). Không khớp hoặc khớp nhiều chỗ → hunk `bị bỏ`, không đoán.
3. **File đổi trên đĩa** (hash khác lần đọc cuối của plugin) hoặc **buffer của file đang sửa dở** → các hunk còn lại của file đó `bị bỏ` kèm lý do; không áp lệch dòng.
4. **`new-file` không ghi đè**: file đã tồn tại → `bị bỏ`.
5. **Hunk chạm `verification`/`allowed_write` trong `tasks/TASK-*.md`** đòi `[y/N]` riêng khi `a` và khi `A` (gắn cờ `needs_confirm`).
6. Diff mở trong **tab mới**, `q` đóng tab về Chat. Không xoá file, không đổi tên file (chưa hỗ trợ; `mockup-op` bỏ qua, ghi chú trong Diff).
7. Kiểm lại allow-list đường dẫn (`proposal.validate`) **lúc áp**, không chỉ lúc hiện dòng đề xuất.

## Trong phạm vi
FR-18, FR-19; `proposal/diff` (phân tích unified diff + áp hunk, thuần), `proposal/apply` (kế hoạch, kiểm hash, ghi), `ui/diffview`, lưu trạng thái duyệt vào lịch sử Chat, nối vào `chat/session`, `:Shiba diff` mở lại đề xuất gần nhất, README.

## Ngoài phạm vi
Xoá/đổi tên file, hoàn tác trong plugin, diff song song hai cột, `mockup-op` (feature Mockup), cổng duyệt Bước, harness.

## Nghiệm thu
| AC | Tiêu chí | PRD |
|---|---|---|
| C1 | `proposal/diff.parse` đọc unified diff (nhiều hunk, `\ No newline`, số đếm sai, CRLF) ra hunk có `lines`/`added`/`removed`; diff hỏng → lỗi, không ném | FR-18 |
| C2 | `diff.apply_hunk` khớp theo nội dung đúng một chỗ, tính được vị trí khi hunk trước đã đổi độ dài file; không khớp/nhiều chỗ → lỗi | AC-6 |
| C3 | `apply.plan` dựng kế hoạch từ khối đã validate; gắn `needs_confirm`; `accept` chỉ ghi hunk đó, nguyên tử, giữ newline cuối/CRLF | AC-6 |
| C4 | File đổi trên đĩa hoặc buffer sửa dở → hunk còn lại `bị bỏ`, **không** ghi; `new-file` không ghi đè; đường dẫn xấu bị từ chối lúc áp | AC-6, NFR-4 |
| C5 | `diffview`: buffer nomodifiable, `]h/[h/a/r/A/q` buffer-local, hiển thị trạng thái từng hunk, `A` và hunk nhạy cảm hỏi `[y/N]` (mặc định không) | FR-18, FR-19 |
| C6 | Trạng thái duyệt lưu/khôi phục theo lượt; mở lại Chat hiện đúng `[chờ duyệt]`/`[đang duyệt]`/`[đã duyệt]` | FR-11, FR-12 |
| C7 | `<CR>` trên dòng đề xuất mở Diff; `q` về Chat; `:Shiba diff` | FR-12 |
| C8 | E2E headless với Provider giả: đề xuất → duyệt `a`/`r` → file đúng, hunk bị từ chối không ghi, repo ngoài hunk không đổi | AC-6 |
| C9 | **Huy tự dùng** với `claude` thật (kịch bản ở `tasks.md`) | AC-6 |
