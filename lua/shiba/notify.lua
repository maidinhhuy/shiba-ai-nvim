-- Bọc vim.notify, nội dung lấy từ khoá i18n.
local i18n = require("shiba.i18n")

local M = {}

function M.notify(key, level, ...)
  vim.notify(i18n.t(key, ...), level or vim.log.levels.INFO, { title = "shiba" })
end

-- err = {code, key, detail}
function M.error(err)
  err = err or {}
  local key = err.key or "error.unknown"
  if err.detail ~= nil then
    M.notify(key, vim.log.levels.ERROR, tostring(err.detail))
  else
    M.notify(key, vim.log.levels.ERROR)
  end
end

return M
