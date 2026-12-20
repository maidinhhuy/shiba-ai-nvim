-- Workspace: panel Feature + 6 Bước. Chỉ đọc state trên đĩa và gọi handlers; không ghi state.
local i18n = require("shiba.i18n")
local keymaps = require("shiba.keymaps")
local features = require("shiba.store.features")
local state = require("shiba.store.state")
local feature = require("shiba.core.feature")
local statusline = require("shiba.ui.statusline")

local M = {}
local api = vim.api
local t = i18n.t
local NAME = "shiba://ws"
local SEP = " · "

local current -- view đang dùng (buffer được dùng lại)

local function esc(s) return (s:gsub("%%", "%%%%")) end

-- Hàm duy nhất ghi nội dung: bật modifiable tạm rồi luôn tắt lại (kể cả khi lỗi).
local function write_lines(buf, lines)
  if not api.nvim_buf_is_valid(buf) then return false end
  vim.bo[buf].modifiable = true
  local ok = pcall(api.nvim_buf_set_lines, buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  return ok
end

local function compose(root)
  local ascii = require("shiba.config").get().ascii == true
  local lines = { t("ws.panel.feature") }
  local id = features.get_current(root)
  local st = id and state.load(vim.fs.joinpath(root, ".shiba"), id) or nil
  if not id or not st then
    lines[#lines + 1] = t("feature.none")
    return lines
  end
  local info
  for _, f in ipairs((features.list(root))) do
    if f.id == id then info = f end
  end
  local slug = (info and info.slug) or st.slug or ""
  local title = (info and info.title) or st.title or ""
  lines[#lines + 1] = id .. SEP .. slug .. " — " .. title
  lines[#lines + 1] = ""
  lines[#lines + 1] = t("ws.panel.steps")
  local cur = feature.current_step(st)
  local dir = features.feature_dir(root, id)
  for _, step in ipairs(feature.STEPS) do
    local has = false
    local file = feature.deliverable(step)
    if file and dir then has = vim.uv.fs_stat(vim.fs.joinpath(root, dir, file)) ~= nil end
    local s = st.steps[step] or { status = "pending" }
    local line = "  " .. statusline.chip(feature.display_status(st, step, has), ascii) .. "  " .. t("step." .. step)
    if s.status == "stale" and (s.stale_reason == "reopened" or s.stale_reason == "drift") then
      line = line .. " (" .. t("ws.reason." .. s.stale_reason) .. ")"
    end
    if step == cur then line = line .. " ◀" end
    lines[#lines + 1] = line
  end
  return lines
end

function M.refresh(view)
  if not view or not view.buf then return false end
  local ok, lines = pcall(compose, view.root)
  if not ok then lines = { t("ws.panel.feature"), t("feature.none") } end
  return write_lines(view.buf, lines)
end

function M.close(view)
  if view.win and api.nvim_win_is_valid(view.win) then
    if not pcall(api.nvim_win_close, view.win, true) then
      pcall(api.nvim_buf_delete, view.buf, { force = true })
    end
  end
  view.win = nil
end

local function call(view, name)
  local fn = view.handlers and view.handlers[name]
  if fn then fn(view) end
end

local function show(view)
  for _, w in ipairs(api.nvim_list_wins()) do
    if api.nvim_win_get_buf(w) == view.buf then
      view.win = w
      api.nvim_set_current_win(w)
      return
    end
  end
  vim.cmd("botright split")
  view.win = api.nvim_get_current_win()
  api.nvim_win_set_buf(view.win, view.buf)
end

function M.open(root, handlers)
  local view = current
  if view and api.nvim_buf_is_valid(view.buf) then
    view.root, view.handlers = root, handlers or {}
  else
    local buf = api.nvim_create_buf(false, true)
    api.nvim_buf_set_name(buf, NAME)
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "hide"
    vim.bo[buf].swapfile = false
    vim.bo[buf].filetype = "shibaws"
    vim.bo[buf].modifiable = false
    view = { buf = buf, root = root, handlers = handlers or {} }
    keymaps.buffer_local(buf, {
      a = { function() call(view, "on_approve") end, desc = "shiba: duyệt" },
      u = { function() call(view, "on_reopen") end, desc = "shiba: mở lại" },
      c = { function() call(view, "on_chat") end, desc = "shiba: chat" },
      n = { function() call(view, "on_new") end, desc = "shiba: feature mới" },
      s = { function() call(view, "on_switch") end, desc = "shiba: đổi feature" },
      q = { function() M.close(view) end, desc = "shiba: đóng" },
    })
    current = view
  end
  show(view)
  vim.wo[view.win].winbar = esc(t("ws.hint"))
  M.refresh(view)
  return view
end

return M
