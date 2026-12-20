-- Tải lười: không require module nào khi nạp, không chạy setup.
if vim.g.loaded_shiba then return end
vim.g.loaded_shiba = true

local SUBCOMMANDS = { "chat", "close", "rerun" }

vim.api.nvim_create_user_command("Shiba", function(o)
  require("shiba").command(o.fargs)
end, {
  nargs = "*",
  desc = "shiba",
  complete = function(lead)
    return vim.tbl_filter(function(c) return vim.startswith(c, lead) end, SUBCOMMANDS)
  end,
})
