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
- Chat chưa áp được đề xuất: chỉ hiện dòng Đề xuất, chưa sửa file.
