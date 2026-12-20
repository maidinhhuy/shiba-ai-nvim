# F003 — Diff view · Tasks

PRD: [`prd.md`](./prd.md) · Design: [`design.md`](./design.md)

| ID | Việc | depends_on | AC |
|---|---|---|---|
| TASK-019 | Khoá i18n Diff | — | C* |
| TASK-020 | `proposal/diff` (phân tích + áp hunk theo nội dung, thuần) | 019 | C1, C2 |
| TASK-021 | `proposal/apply` (kế hoạch, hash, ghi nguyên tử) | 019, 020 | C3, C4 |
| TASK-022 | `ui/diffview` + highlight | 019 | C5 |
| TASK-023 | `chat/history` lưu trạng thái duyệt | 019 | C6 |
| TASK-024 | `chat/session`: mở Diff, phục hồi dòng đề xuất | 020–023 | C6, C7 |
| TASK-025 | `:Shiba diff`, README, e2e | 024 | C7, C8 |

Song song sau 019: 020, 022, 023; rồi 021; rồi 024; cuối cùng 025. `allowed_write` không trùng nhau.

## Nghiệm thu C9 (của Huy, `claude` thật, **repo thử, không phải repo quan trọng**)
1. Trong một thư mục thử đã `git init` và commit, mở Chat, yêu cầu: "Thêm một dòng chú thích vào đầu README.md và tạo file notes.txt".
2. `<CR>` trên `[chờ duyệt]` → Diff mở ở tab mới; hunk hiện nhãn `chờ`.
3. `a` trên hunk README → file đổi ngay (`git diff` thấy đúng hunk đó); `r` trên `new-file` → `notes.txt` **không** tạo.
4. `q` → về Chat, thấy `[đã duyệt] 1 chấp nhận, 1 từ chối`; đóng và mở lại Chat, dòng vẫn đúng.
5. Gửi đề xuất mới, sửa README bằng tay rồi `a` → hunk bị bỏ, báo "File đã đổi", không ghi.
6. `A` → hỏi `[y/N]`, bấm Enter (mặc định N) → không áp gì; bấm `A` rồi `y` → áp hết.
7. Hoàn tác bằng `u` hoặc `git checkout`.
