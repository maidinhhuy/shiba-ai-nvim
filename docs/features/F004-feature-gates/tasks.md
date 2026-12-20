# F004 — Feature, Bước, Cổng · Tasks

PRD: [`prd.md`](./prd.md) · Design: [`design.md`](./design.md)

| ID | Việc | depends_on | AC |
|---|---|---|---|
| TASK-026 | Khoá i18n | — | D* |
| TASK-027 | `core/feature` (máy trạng thái thuần) | 026 | D1 |
| TASK-028 | Mở rộng `state.lua` + `store/features` | 026, 027 | D2, D3 |
| TASK-029 | `ui/confirm` + `ui/statusline` | 026–028 | D6 |
| TASK-030 | `gates` (duyệt, mở lại, làm mới lệch) | 026–028 | D4, D5 |
| TASK-031 | `ui/workspace` | 026, 028, 029 | D6 |
| TASK-032 | Nối plugin, e2e, README | 029–031 | D7 |

Phần lớn nối tiếp nhau vì phụ thuộc hợp đồng; 029 và 030 chạy song song, rồi 031, rồi 032. `allowed_write` không trùng nhau.

## Nghiệm thu D8 (của Huy, repo thử đã `git init`)
1. `<leader>Sn`, gõ "Đăng nhập" → có `docs/features/F001-dang-nhap/`, Chat mở, `.shiba/.gitignore` có mặt, `git status` **không** liệt kê `.shiba/chat/`.
2. `:echo luaeval('require("shiba").statusline()')` → `F001 · mockup · đang làm`.
3. `<leader>Sw` → panel Feature và 6 Bước, chip có chữ kèm ký hiệu.
4. `<leader>Sa` → hiện nội dung xác nhận `[y/N]`; Enter (mặc định N) không đổi gì; `y` thì duyệt `mockup`, Bước hiện tại thành `prd`.
5. Duyệt `prd` khi chưa có `prd.md` → bị từ chối. Nhờ AI tạo `prd.md` qua Chat + Diff, statusline thành `chờ duyệt`, duyệt được.
6. `<leader>Su` chọn `prd` → các Bước sau thành `lệch`; duyệt lại theo thứ tự.
7. Tắt nvim, mở lại, `<leader>Sw`: trạng thái còn nguyên.
