-- i18n thuần: không gọi vim.api / vim.system.
local M = {}

local current

local function detect()
  local lang = (vim.v and vim.v.lang) or ""
  if type(lang) == "string" and lang:sub(1, 2) == "vi" then return "vi" end
  return "en"
end

local function load(locale)
  local ok, tbl = pcall(require, "shiba.i18n." .. locale)
  if ok and type(tbl) == "table" then return tbl end
  return {}
end

function M.set_locale(l)
  if type(l) == "string" and l:sub(1, 2) == "vi" then
    current = "vi"
  else
    current = "en"
  end
  return current
end

function M.get_locale()
  return current or detect()
end

function M.t(key, ...)
  local s = load(M.get_locale())[key]
  if s == nil then s = load("en")[key] end
  if s == nil then s = key end
  if select("#", ...) > 0 then
    local ok, out = pcall(string.format, s, ...)
    if ok then return out end
  end
  return s
end

return M
