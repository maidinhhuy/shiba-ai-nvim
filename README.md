# shiba-ai-nvim

Plugin Neovim (LazyVim) làm việc với AI theo quy trình spec-driven, mockup-first; thuần bàn phím. Đang phát triển (chưa dùng được).

Tài liệu: [`docs/PRD.md`](docs/PRD.md) · [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Dùng thử

Cài bằng lazy.nvim:

```lua
{
  "OWNER/shiba-ai-nvim",
  config = function()
    require("shiba").setup({})
  end,
}
```

Sau đó chạy `:Shiba chat` để mở Chat (log phía trên, ô nhập phía dưới).

Phím (tiền tố mặc định `<leader>S`):

| Phím | Việc |
| --- | --- |
| `<leader>Sc` | Mở Chat (`:Shiba chat`) |
| `<leader>Sq` | Đóng Chat (`:Shiba close`) |
| `<leader>Sr` | Chạy lại lượt cuối (`:Shiba rerun`) |
| `<CR>` (Normal, ô nhập) | Gửi tin nhắn |
| `<C-c>` (Normal) | Dừng lượt đang chạy |
| `]u` / `[u` (log) | Nhảy giữa các lượt |

Lưu ý:
- `claude` (Claude Code CLI) phải được cài và đã đăng nhập.
- Mỗi lượt chat gọi `claude` thật nên **tốn token thật**.
- Chat tự nó không sửa file: chỉ hiện dòng Đề xuất. File chỉ bị ghi khi bạn chấp nhận hunk trong Diff (xem "Duyệt đề xuất").

## Duyệt đề xuất

> ⚠️ **Đây là lúc plugin ghi file thật vào repo của bạn.** Chỉ khi bạn chấp nhận một hunk trong Diff thì file mới bị sửa.

Cách mở:
- Đặt con trỏ trên dòng `[chờ duyệt]` trong log Chat rồi nhấn `<CR>`.
- Hoặc chạy `:Shiba diff` để mở đề xuất gần nhất (chưa có thì chỉ báo thông báo).

Phím trong Diff:

| Phím | Việc |
| --- | --- |
| `]h` / `[h` | Nhảy tới hunk sau / trước |
| `a` | Chấp nhận hunk dưới con trỏ (ghi file ngay) |
| `r` | Từ chối hunk dưới con trỏ |
| `A` | Chấp nhận mọi hunk đang chờ (hỏi `[y/N]`, chỉ `y`/`Y` là đồng ý) |
| `q` | Đóng Diff |

Quy tắc an toàn:
- Áp ngay từng hunk: chấp nhận hunk nào là ghi hunk đó vào đĩa.
- Hunk khớp theo **nội dung** (không theo số dòng); không khớp hoặc khớp mơ hồ thì không áp.
- File đã đổi kể từ lúc lập kế hoạch (hash khác) hoặc buffer đang sửa dở thì hunk bị bỏ (`stale`), không ghi.
- Không ghi đè: file mới mà đã tồn tại thì bị bỏ.
- Hoàn tác: dùng `u` trong buffer đã mở lại, hoặc `git` (`git diff`, `git checkout -- <file>`).

## Feature và Cổng duyệt

Mỗi Feature đi qua 6 Bước theo thứ tự; mỗi Bước phải được bạn duyệt rồi mới sang Bước sau.

| Phím | Lệnh | Việc |
| --- | --- | --- |
| `<leader>Sn` | `:Shiba new` | Tạo Feature mới (hỏi tên), mở Chat cho Feature đó |
| `<leader>Sw` | `:Shiba ws` | Mở Workspace: Feature hiện hành và 6 Bước (`a` duyệt, `u` mở lại, `c` chat, `n` mới, `s` đổi, `q` đóng) |
| `<leader>Sa` | `:Shiba approve` | Duyệt Bước hiện tại (có xác nhận `[y/N]`) |
| `<leader>Su` | `:Shiba reopen` | Mở lại một Bước đã duyệt |
| — | `:Shiba feature` | Đổi Feature hiện hành |

Sáu Bước: `mockup` (giao diện mẫu) → `prd` (yêu cầu, cần `prd.md`) → `design` (cần `design.md`) → `tasks` (cần `tasks.md`) → `harness` (chạy task, bạn tự xác nhận) → `acceptance` (nghiệm thu, bạn tự xác nhận).

Quy tắc:
- Không duyệt cóc: chỉ duyệt được Bước hiện tại, và Bước có tài liệu phải có tệp đó trong `docs/features/<mã>-<slug>/`.
- Mở lại một Bước → các Bước sau đã duyệt/đang làm chuyển sang `lệch` (cần duyệt lại). Nếu tệp của Bước đã duyệt đổi so với lúc duyệt (có vân tay), Bước đó và các Bước sau cũng thành `lệch`.
- Trả lời khác `y` ở prompt xác nhận thì không có gì thay đổi.

Gắn vào statusline (hiện dạng `F001 · prd · chờ duyệt`), ví dụ lualine:

```lua
require("lualine").setup({
  sections = {
    lualine_x = { function() return require("shiba").statusline() end },
  },
})
```

Trạng thái lưu ở `.shiba/<mã Feature>/state.json`. Plugin tự tạo `.shiba/.gitignore` (bỏ qua `chat/`, `snapshots/`, `log/`, `current`) nên `state.json` có thể commit cùng repo.
