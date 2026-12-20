---
task_id: "TASK-028"
feature: "F004"
title: "store/state mở rộng và store/features"
depends_on: ["TASK-026", "TASK-027"]
worktree_branch: "agent/task-028"
max_retries: 3
scope:
  allowed_write:
    - "lua/shiba/store/state.lua"
    - "lua/shiba/store/features.lua"
    - "tests/state_ext_spec.lua"
    - "tests/store_features_spec.lua"
verification:
  commands:
    - "make test"
---

# TASK-028 — store/state mở rộng và store/features

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước; test chạy headless, không dùng mạng, **không gọi LLM thật**, và **mọi test ghi file chỉ ghi trong thư mục `vim.fn.tempname()`**, không chạm repo thật. Chỉ dùng khoá i18n có trong `docs/features/F004-feature-gates/design.md` (mục "Khoá i18n") hoặc đã có trong `lua/shiba/i18n/vi.lua`; `make test` có test chặn khoá thiếu.

## Đọc trước
- `docs/features/F004-feature-gates/prd.md` và `design.md` (**hợp đồng chữ ký giữa các module: làm đúng từng tên, kiểu trả về và khoá lỗi**).
- `docs/ARCHITECTURE.md` §4.1, §5; các module hiện có liên quan: `lua/shiba/store/state.lua`, `lua/shiba/store/fsio.lua`, `lua/shiba/keymaps.lua`, `lua/shiba/notify.lua`, `lua/shiba/i18n/init.lua`.

## File được phép sửa
- `lua/shiba/store/state.lua`
- `lua/shiba/store/features.lua`
- `tests/state_ext_spec.lua`
- `tests/store_features_spec.lua`

## Mục tiêu
1. **`store/state.lua`**: thêm kiểm tuỳ chọn đúng hợp đồng (mục `store/state.lua`). Test cũ trong `tests/store_spec.lua` phải xanh nguyên vẹn; `project_id=""` hợp lệ. Test mới `tests/state_ext_spec.lua`: state có đủ trường mới hợp lệ; `title=1`, `slug={}`, `created_at="x"`, `stale_reason="x"`, `approved_at="x"` bị từ chối `error.state.schema`; state F001 cũ (không trường mới) vẫn load/save được; vòng tròn lưu/đọc giữ nguyên trường mới.
2. **`store/features.lua`** đúng hợp đồng (mục `store/features.lua`), `root` là thư mục gốc repo. Dùng `store/fsio`, `store/state`, `core/feature` (`init`).
   - `slugify`: `"Đăng nhập bằng Google"` → `dang-nhap-bang-google`; `"  Thêm  giỏ hàng!! "` → `them-gio-hang`; toàn ký tự lạ/rỗng → `feature`; tiêu đề dài > 40 ký tự bị cắt và không kết thúc bằng `-`; chữ hoa Việt (`Ư`, `Ơ`, `Đ`) xử lý đúng.
   - `next_id`: repo rỗng → `F001`; có `docs/features/F001-a`, `F003-b` → `F004`; chỉ có `.shiba/F005` → `F006`; thư mục tên lạ (`F1-x`, `feature-x`) bị bỏ qua; không bao giờ `F000` (kể cả có `.shiba/F000` của chat tự do).
   - `create`: tạo đúng thư mục và `state.json` (mockup `working`, `title/slug/created_at`, `project_id=""`), `.shiba/.gitignore` đủ 4 dòng và **không ghi đè** nếu đã có; tạo hai Feature liên tiếp được `F001`,`F002` và `get_current` là Feature mới nhất; tiêu đề rỗng → `feature.err.title` và **không tạo gì**; không bao giờ ghi ngoài `root`.
   - `get_current`/`set_current`: không có tệp → `nil`; trỏ tới Feature không còn state → `nil`; `set_current("../x")` hoặc `"F1"` → `feature.err.id`; `list` sắp theo id, bỏ state hỏng kèm cảnh báo; `feature_dir` trả đường dẫn tương đối hoặc `nil`.

## Tiêu chí nghiệm thu
- `make test` xanh; đủ ca test liệt kê ở trên (D2, D3). Không file nào ngoài danh sách bị đổi.
