-- Nhóm highlight của shiba, liên kết tới group chuẩn (default = true để người dùng ghi đè).
local M = {}

local LINKS = {
  ShibaRole = "Title",
  ShibaItem = "Underlined",
  ShibaErr = "DiagnosticError",
  ShibaDim = "Comment",
  ShibaDiffAdd = "DiffAdd",
  ShibaDiffDel = "DiffDelete",
}

function M.setup()
  for name, target in pairs(LINKS) do
    vim.api.nvim_set_hl(0, name, { link = target, default = true })
  end
end

return M
