---
task_id: "TASK-025"
feature: "F003"
title: "Nối `:Shiba diff`, README, e2e"
depends_on: ["TASK-024"]
worktree_branch: "agent/task-025"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/init.lua"
    - "plugin/shiba.lua"
    - "README.md"
    - "tests/e2e_diff_spec.lua"
    - "tests/wiring_diff_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-025 — Nối `:Shiba diff`, README, e2e

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không bao giờ chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F003-diff-review/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F003-diff-review/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán) và các module hiện có liên quan: `lua/shiba/proposal/*.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/chat/*.lua`, `lua/shiba/keymaps.lua`.

## File được phép sửa
- `lua/shiba/init.lua`
- `plugin/shiba.lua`
- `README.md`
- `tests/e2e_diff_spec.lua`
- `tests/wiring_diff_spec.lua`

## Mục tiêu
- `plugin/shiba.lua`: thêm lệnh con `diff` (hoàn thành `diff`) gọi `chat.session.open_last_proposal()`; vẫn tải lười; không phá lệnh `chat/close/rerun` hiện có (xem `tests/wiring_spec.lua`, đừng sửa file đó).
- `init.lua`: đăng ký hành động `diff` nếu cần (không thêm phím mặc định mới).
- `README.md`: mục "Duyệt đề xuất": cách mở (`<CR>` trên dòng `[chờ duyệt]`, `:Shiba diff`), bảng phím (`]h [h a r A q`), quy tắc an toàn (áp ngay từng hunk, khớp theo nội dung, file đổi thì bỏ, không ghi đè, hoàn tác bằng `u`/`git`), cảnh báo: đây là lúc plugin ghi file thật.
- `tests/e2e_diff_spec.lua` (nvim headless, backend giả phát lại S-1, repo tạm): `setup{}` → `Shiba chat` → gửi → chờ dòng `pending` → mở Diff bằng `<CR>` trên dòng đó (`nvim_win_set_cursor` + `normal \r`) → `]h` `a` chấp nhận hunk `a.txt` → `]h` `r` từ chối `new-file` → `q`. Kiểm: `a.txt` = `hi`, không có `notes.txt`, chỉ `a.txt` và `.shiba/` thay đổi trong repo tạm (liệt kê thư mục), `.git`/`Makefile` không bị chạm. Một test `A` + `[y/N]` bơm `y` áp toàn bộ. Một test `:Shiba diff` khi chưa có đề xuất không ném lỗi.
- `tests/wiring_diff_spec.lua`: lệnh `diff` tồn tại, tải lười (không `require` `shiba.ui.diffview` khi chỉ nạp `plugin/shiba.lua`).

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (C7, C8). Không file nào ngoài danh sách bị đổi.
