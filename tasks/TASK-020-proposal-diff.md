---
task_id: "TASK-020"
feature: "F003"
title: "proposal/diff: phân tích unified diff và áp hunk theo nội dung"
depends_on: ["TASK-019"]
worktree_branch: "agent/task-020"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/proposal/diff.lua"
    - "tests/proposal_diff_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-020 — proposal/diff: phân tích unified diff và áp hunk theo nội dung

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không bao giờ chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F003-diff-review/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F003-diff-review/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán) và các module hiện có liên quan: `lua/shiba/proposal/*.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/chat/*.lua`, `lua/shiba/keymaps.lua`.

## File được phép sửa
- `lua/shiba/proposal/diff.lua`
- `tests/proposal_diff_spec.lua`

## Mục tiêu
Hiện thực `proposal/diff.lua` đúng hợp đồng (mục `proposal/diff.lua`): `parse(body)` và `apply_hunk(file_lines, hunk, hint)`. **Thuần**: không gọi `vim.api`/`vim.system`/đọc đĩa.
- Test `parse`: một hunk; nhiều hunk; số đếm trong header sai (`@@ -1,99 +1,1 @@`) vẫn đúng vì tính lại từ `lines`; header không có số đếm (`@@ -1 +1 @@`); có/không `--- a/x`/`+++ b/x`; `\ No newline at end of file` ở dòng cũ và mới; `\r\n`; dòng rỗng giữa hunk là ngữ cảnh rỗng; body rỗng hoặc không có `@@` → `diff.empty`; dòng lạ → `diff.err.bad_diff` kèm số dòng; `added`/`removed` đúng.
- Test `apply_hunk`: thay một dòng; xoá; chèn giữa; hunk với ngữ cảnh nhưng số dòng khai báo sai 20 dòng vẫn áp đúng nhờ khớp nội dung; **nhiều vị trí khớp** và `hint` phân biệt được → chọn đúng; nhiều vị trí và hint không phân biệt → lỗi `ambiguous`; không khớp (một dòng ngữ cảnh khác) → `diff.nomatch`, `file_lines` không đổi; chèn thuần ở đầu/giữa/cuối file (`hint` hợp lệ) và `hint` ngoài khoảng → lỗi; file rỗng; hunk dài hơn file; không sửa mảng đầu vào (so sánh trước/sau bằng `vim.deepcopy`).
- Ca đối kháng: dòng chứa ký tự Unicode, tab, dòng chỉ gồm khoảng trắng (so khớp **chính xác**, không cắt khoảng trắng); hunk chỉ gồm dòng xoá khớp nhiều chỗ; file 20000 dòng, áp một hunk dưới 200 ms.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (C1, C2). Không file nào ngoài danh sách bị đổi.
