---
task_id: "TASK-022"
feature: "F003"
title: "ui/diffview: buffer duyệt hunk"
depends_on: ["TASK-019"]
worktree_branch: "agent/task-022"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/ui/diffview.lua"
    - "lua/shiba/ui/hl.lua"
    - "tests/diffview_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-022 — ui/diffview: buffer duyệt hunk

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không bao giờ chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F003-diff-review/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F003-diff-review/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán) và các module hiện có liên quan: `lua/shiba/proposal/*.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/chat/*.lua`, `lua/shiba/keymaps.lua`.

## File được phép sửa
- `lua/shiba/ui/diffview.lua`
- `lua/shiba/ui/hl.lua`
- `tests/diffview_spec.lua`

## Mục tiêu
Hiện thực `ui/diffview.lua` đúng hợp đồng (mục `ui/diffview.lua`), thêm group `ShibaDiffAdd`, `ShibaDiffDel` vào `ui/hl.lua` (link `DiffAdd`/`DiffDelete`, `default = true`; giữ nguyên các group có sẵn). View **chỉ đọc `plan` và gọi `ops`**; không tự ghi file, không `require("shiba.proposal.apply")`.
- Test với `plan` dựng tay (đúng cấu trúc trong design) và `ops` giả ghi lại lời gọi: `open` tạo tab mới, buffer `nomodifiable`, `filetype=shibadiff`; không thêm phím đơn toàn cục (`nvim_get_keymap` không tăng), phím nằm buffer-local.
- Nội dung: tiêu đề, dòng file `edit`/`new`, header hunk kèm nhãn `chờ/đã chấp nhận/đã từ chối/bị bỏ`, dòng `+`/`-`/ngữ cảnh giữ tiền tố; file `stale` hiện lý do; plan rỗng hiện `diff.empty`.
- `]h`/`[h` nhảy đúng giữa header hunk (vòng hay dừng ở biên: chọn dừng, không báo lỗi). `a` ở trong hunk `pending` gọi `ops.accept(fi,hi)` đúng chỉ số rồi vẽ lại theo state mới của plan; `ops.accept` trả `(nil, err)` → `notify.error`, không đổi nhãn. `r` gọi `ops.reject`. `a/r` ngoài hunk hoặc trên hunk không `pending` → không gọi ops, có thông báo.
- `needs_confirm`: `a` gọi `ops.confirm` trước; `cb(false)` → không `accept`. `A`: `confirm(diff.confirm.all)`; `cb(false)` → không làm gì; `cb(true)` → `accept` mọi hunk pending lần lượt, dừng ở lỗi đầu tiên (giữ những cái đã áp); hunk `needs_confirm` hỏi riêng. Mặc định của `confirm` thật chỉ chấp nhận `y/Y` (test bằng cách bơm `vim.ui.input` giả: Enter rỗng/`n`/`yes` → `false` ngoại trừ `y`,`Y`; ghi rõ trong mã).
- `q` đóng tab, gọi `ops.on_close(plan)` đúng một lần; `on_change` gọi sau mỗi `a/r/A`. Khi hết `pending` thông báo `diff.done` với counts do **người gọi** tính (view tự đếm từ `plan` theo `hunk.state`, không gọi `apply`).
- Winbar hiện `diff.hint`. Buffer không bao giờ để `modifiable` sau khi vẽ (kể cả khi lỗi, dùng `pcall`).

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (C5). Không file nào ngoài danh sách bị đổi.
