-- Tải lười: không require module nào, không chạy setup.
if vim.g.loaded_shiba then return end
vim.g.loaded_shiba = true

-- Lệnh nền rỗng; các feature sau mở rộng.
vim.api.nvim_create_user_command("Shiba", function() end, { nargs = "*", desc = "shiba" })
