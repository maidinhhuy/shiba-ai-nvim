-- Chip/segment trạng thái cho statusline. Định dạng thuần; current_segment đọc đĩa.
local i18n = require("shiba.i18n")
local features = require("shiba.store.features")
local state = require("shiba.store.state")
local feature = require("shiba.core.feature")

local M = {}

local UNICODE = { pending = "○", working = "●", awaiting_approval = "◐", approved = "✓", stale = "⚠" }
local ASCII = {
  pending = "[ ]", working = "[~]", awaiting_approval = "[?]", approved = "[x]", stale = "[!]",
}

function M.chip(status, ascii)
  local sym = (ascii and ASCII or UNICODE)[status]
  if not sym then return tostring(status) end
  return sym .. " " .. i18n.t("status." .. status)
end

local SEP = " · "

function M.segment(info, ascii)
  if type(info) ~= "table" or not info.id then return i18n.t("statusline.none") end
  if info.closed or not info.step then
    return info.id .. SEP .. i18n.t("feature.closed")
  end
  local label = i18n.t("status." .. tostring(info.status))
  if ascii then label = (ASCII[info.status] or "") .. " " .. label end
  return info.id .. SEP .. info.step .. SEP .. label
end

local function build(root)
  local none = i18n.t("statusline.none")
  local shiba = vim.fs.joinpath(root, ".shiba")
  if vim.fn.isdirectory(shiba) == 0 then return none end
  local id = features.get_current(root)
  if not id then
    -- Feature hiện hành có state.json nhưng không đọc được (hỏng) → rỗng; chưa có Feature → none.
    local cur = vim.fs.joinpath(shiba, "current")
    if vim.fn.filereadable(cur) == 1 then
      local cid = vim.trim(table.concat(vim.fn.readfile(cur), ""))
      if cid:match("^F%d%d%d$") and vim.fn.filereadable(vim.fs.joinpath(shiba, cid, "state.json")) == 1 then
        return ""
      end
    end
    return none
  end
  local st = state.load(shiba, id)
  if not st then return "" end
  local ascii = require("shiba.config").get().ascii == true
  local step = feature.current_step(st)
  if not step then return M.segment({ id = id, closed = true }, ascii) end
  local has = false
  local file = feature.deliverable(step)
  local dir = features.feature_dir(root, id)
  if file and dir then has = vim.uv.fs_stat(vim.fs.joinpath(root, dir, file)) ~= nil end
  return M.segment({ id = id, step = step, status = feature.display_status(st, step, has) }, ascii)
end

function M.current_segment(root)
  local ok, out = pcall(build, root)
  if ok and type(out) == "string" then return out end
  return ""
end

return M
