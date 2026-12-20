-- Xác nhận [y/N] qua vim.ui.input.
local i18n = require("shiba.i18n")

local M = {}

-- Lựa chọn hiển thị: mỗi dòng của `text` là một vim.notify riêng (trước prompt);
-- prompt chỉ gồm `gate.confirm.prompt`. Chỉ "y"/"Y" → true; mọi thứ khác → false.
function M.ask(text, cb)
  for _, line in ipairs(vim.split(tostring(text or ""), "\n", { plain = true })) do
    if line ~= "" then vim.notify(line, vim.log.levels.INFO, { title = "shiba" }) end
  end
  local called = false
  vim.ui.input({ prompt = i18n.t("gate.confirm.prompt") .. " " }, function(answer)
    if called then return end
    called = true
    cb(answer == "y" or answer == "Y")
  end)
end

return M
