# F002 — Chat dùng được (lát dọc) · Tasks

PRD: [`prd.md`](./prd.md) · Design: [`design.md`](./design.md)

## Bảng task
| ID | Việc | depends_on | AC |
|---|---|---|---|
| TASK-009 | Khoá i18n cho Chat/Provider/Đề xuất | — | B* |
| TASK-010 | `providers/claude` (dựng lệnh, phân tích stream) | 009 | B1, B2 |
| TASK-011 | `proposal/parser` | 009 | B3 |
| TASK-012 | `proposal/validate` (allow-list đường dẫn) | 009, 011 | B4 |
| TASK-013 | `providers/context` (prompt, chặn file nhạy cảm) | 009 | B5 |
| TASK-014 | `providers/init.run_turn` (+ kiểm stdin, được sửa `proc.lua`) | 009, 010 | B6 |
| TASK-015 | `chat/history` | 009 | B7 |
| TASK-016 | `chat/buffers` + `ui/hl` | 009 | B8 |
| TASK-017 | `chat/session` | 009, 011–016 | B9 |
| TASK-018 | Nối lệnh/phím/README + e2e | 017 | B10 |

Song song được sau 009: 010, 011, 013, 015, 016; rồi 012 và 014; rồi 017; cuối cùng 018. Các `allowed_write` không trùng nhau (kiểm bằng DAG và bảng trên).

## Nghiệm thu
Phần tự động (B1–B10) do worker + `make test`; tôi kiểm lại độc lập sau harness. **B11 là của Huy**, chạy trên máy thật với `claude` thật (tốn token):

1. `cd ~/workspace/shiba-ai-nvim && nvim -u tests/minimal_init.lua -c 'lua require("shiba").setup({locale="vi"})'`
2. `<leader>Sc` (hoặc `:Shiba chat`) → thấy log ở trên, ô nhập ở dưới, con trỏ trong ô nhập, hint ở winbar.
3. `i`, gõ "Giải thích file Makefile này @Makefile", `<Esc>`, `<CR>` → câu trả lời hiện dần vào log; trong lúc stream vẫn cuộn/di chuyển được.
4. Gõ "Tạo file notes.txt chứa chữ chào" → log có dòng `[chờ duyệt] sửa 1 file (+1 −0)`; `<CR>` trên dòng đó báo "chưa có Diff"; **không file nào bị tạo** (`ls`).
5. Gửi câu dài rồi `<C-c>` giữa chừng → phần đã stream còn, nhãn `[đã dừng]`.
6. Gõ `@.env` hoặc `@../x` → bị chặn, không gửi nội dung.
7. `<leader>Sq` đóng, thoát nvim, mở lại, `<leader>Sc` → lịch sử còn; `<leader>Sr` chạy lại lượt cuối.
8. Tắt mạng hoặc đổi `PATH` để mất `claude` → thông báo một dòng, nvim không treo.
