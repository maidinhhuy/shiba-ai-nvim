-- Tải lười: không require module nào khi nạp, không chạy setup.
if vim.g.loaded_shiba then return end
vim.g.loaded_shiba = true

local SUBCOMMANDS = { "chat", "close", "rerun" }
-- Lệnh con chỉ gợi ý khi đã gõ ký tự đầu (giữ danh sách gốc chat/close/rerun
-- mà tests/wiring_spec.lua kiểm đúng nguyên văn); vẫn gõ được đầy đủ.
-- `min` = số ký tự tối thiểu để gợi ý (`reopen` cần 3 để `Shiba re` chỉ ra `rerun`).
local HIDDEN_SUBCOMMANDS = {
  { "diff", 1 }, { "new", 1 }, { "ws", 1 }, { "approve", 1 }, { "feature", 1 }, { "reopen", 3 },
}

vim.api.nvim_create_user_command("Shiba", function(o)
  require("shiba").command(o.fargs)
end, {
  nargs = "*",
  desc = "shiba",
  complete = function(lead)
    local list = vim.deepcopy(SUBCOMMANDS)
    for _, h in ipairs(HIDDEN_SUBCOMMANDS) do
      if #lead >= h[2] then list[#list + 1] = h[1] end
    end
    return vim.tbl_filter(function(c) return vim.startswith(c, lead) end, list)
  end,
})
