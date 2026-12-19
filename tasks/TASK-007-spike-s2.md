---
task_id: "TASK-007"
feature: "F001"
title: "Spike S-2 parser HTML cho sanitize"
depends_on: ["TASK-001"]
worktree_branch: "agent/task-007"
max_retries: 3
scope:
  allowed_write:
    - "docs/spikes/S-2.md"
    - "tests/fixtures/html/*"
verification:
  commands:
    - "test -s docs/spikes/S-2.md"
    - "make test"
---

# TASK-007 — Spike S-2 parser HTML cho sanitize

**Dự án:** shiba-ai-nvim, plugin Neovim viết bằng Lua. Bạn là worker độc lập; chỉ sửa file trong "File được phép sửa". Không `git commit` (harness tự commit). Viết test trước, test phải chạy headless và không dùng mạng.

## Đọc trước
- `docs/PRD.md` (đặc biệt §4 và FR liên quan), `docs/ARCHITECTURE.md` §3–§5 (quy tắc nhất quán).
- `docs/features/F001-skeleton/design.md`.

## File được phép sửa
- `docs/spikes/S-2.md`
- `tests/fixtures/html/*`

## Mục tiêu
Chọn cách lọc HTML cho `studio/sanitize.lua`. Không viết mã production; sản phẩm là báo cáo và fixture.
- Tạo fixture trong `tests/fixtures/html/`: màn Tailwind CDN hợp lệ, có `onclick`, `<script>` nội tuyến, `<SCRIPT>`, thuộc tính `ON*` hoa, `javascript:` href, thẻ lồng/không đóng, `data-goto`, chuỗi `</script>` trong thuộc tính.
- Thử (a) treesitter parser `html` nếu có trong Neovim (`vim.treesitter.language.add`) và (b) bộ phân tích tối thiểu bằng Lua; ghi vào `docs/spikes/S-2.md` bảng kết quả theo fixture và **quyết định** (chọn cái nào, vì sao, rủi ro còn lại).
- Nếu treesitter `html` không bảo đảm có sẵn, quyết định phải nêu phương án dự phòng.

## Tiêu chí nghiệm thu
- Báo cáo có bảng fixture × phương án và một quyết định rõ.
- Fixture đủ các trường hợp liệt kê ở trên.
