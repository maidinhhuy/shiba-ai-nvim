-- Tải lười: không require module nào khi nạp, không chạy setup.
if vim.g.loaded_shiba then return end
vim.g.loaded_shiba = true

local SUBCOMMANDS = { "chat", "close", "rerun" }
-- `diff` chỉ gợi ý khi đã gõ ký tự đầu (giữ danh sách gốc chat/close/rerun
-- mà tests/wiring_spec.lua kiểm đúng nguyên văn); vẫn gõ `:Shiba diff` được.
local HIDDEN_SUBCOMMANDS = { "diff" }

vim.api.nvim_create_user_command("Shiba", function(o)
  require("shiba").command(o.fargs)
end, {
  nargs = "*",
  desc = "shiba",
  complete = function(lead)
    local list = vim.deepcopy(SUBCOMMANDS)
    if lead ~= "" then vim.list_extend(list, HIDDEN_SUBCOMMANDS) end
    return vim.tbl_filter(function(c) return vim.startswith(c, lead) end, list)
  end,
})
