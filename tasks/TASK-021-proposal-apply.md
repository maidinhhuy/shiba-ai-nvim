---
task_id: "TASK-021"
feature: "F003"
title: "proposal/apply: kế hoạch, kiểm hash, ghi nguyên tử"
depends_on: ["TASK-019", "TASK-020"]
worktree_branch: "agent/task-021"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/proposal/apply.lua"
    - "tests/proposal_apply_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-021 — proposal/apply: kế hoạch, kiểm hash, ghi nguyên tử

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không bao giờ chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F003-diff-review/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F003-diff-review/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §5 (quy tắc nhất quán) và các module hiện có liên quan: `lua/shiba/proposal/*.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/chat/*.lua`, `lua/shiba/keymaps.lua`.

## File được phép sửa
- `lua/shiba/proposal/apply.lua`
- `tests/proposal_apply_spec.lua`

## Mục tiêu
Hiện thực `proposal/apply.lua` đúng hợp đồng (mục `proposal/apply.lua`): `plan`, `accept`, `reject`, `pending`, `counts`, `export_states`, `restore_states`. Dùng `proposal.validate`, `proposal.diff`, `store.fsio` (đọc/ghi nguyên tử), `vim.fn.sha256`. Đây là nơi **duy nhất** của F003 ghi file đề xuất.
- Mọi test dùng repo tạm (`vim.fn.tempname()` + `mkdir`), `env.realpath = vim.uv.fs_realpath`, `env.buf_modified` giả. Khối đầu vào dựng bằng `proposal.parser.parse` từ văn bản thật trong test.
- `plan`: một `diff` + một `new-file` → hai file, hunk `pending`, `added/removed` đúng; đường dẫn xấu (`../x`, `.git/config`, `.shiba/x`) → `(nil, err)` cả lượt, **không** file nào bị đọc/ghi; `mockup-op` bị bỏ qua; hai khối cùng path gộp hunk; `diff` sai định dạng → file đó `stale` `diff.err.bad_diff`, file khác vẫn `ok`; file `edit` không tồn tại → `stale`; `new` đã tồn tại → `stale` `diff.err.exists`.
- `accept`: áp hunk 1 trong file có 3 hunk → đĩa chỉ đổi hunk 1 (đối chiếu byte-by-byte), hunk 2/3 vẫn `pending`; áp tiếp hunk 3 rồi hunk 2 (thứ tự bất kỳ) vẫn đúng dù độ dài file đã đổi; `reject` rồi `accept` cùng hunk → `diff.err.state`; **không có tệp `.tmp` sót lại**; quyền/chế độ file giữ nguyên nếu `vim.uv.fs_stat` cho phép (ít nhất file vẫn đọc được).
- Giữ nguyên CRLF, giữ/không có newline cuối file; hunk có `no_eol_new` bỏ newline cuối.
- An toàn: sửa file bằng tay giữa `plan` và `accept` → `accept` trả `diff.err.changed`, mọi hunk `pending` của file đó thành `stale`, **đĩa không bị ghi**; `buf_modified` trả `true` → `diff.err.buffer_modified`, không ghi; `new-file` thư mục cha chưa có → tạo; `new-file` bị tạo ngoài tay giữa chừng → `diff.err.exists`, không ghi đè; symlink trong repo trỏ ra ngoài → `accept` bị từ chối (kiểm lại `validate` lúc áp) và file ngoài repo không đổi.
- `needs_confirm`: hunk trong `tasks/TASK-001.md` có dòng `+    - "make test"` dưới `commands:` hoặc chứa `allowed_write` → `true`; sửa tiêu đề trong cùng file → `false`; file khác tên (`docs/x.md`) chứa chữ `verification` → `false`.
- `export_states`/`restore_states` vòng tròn; `counts` đúng.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (C3, C4). Không file nào ngoài danh sách bị đổi.
