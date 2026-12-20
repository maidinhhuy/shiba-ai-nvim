-- UI chat: buffer log (nomodifiable) + buffer nhập. Không chứa logic nghiệp vụ.
local i18n = require("shiba.i18n")
local keymaps = require("shiba.keymaps")
local hl = require("shiba.ui.hl")

local M = {}
local api = vim.api
local t = i18n.t

local views = {} -- feature -> view
local NS = api.nvim_create_namespace("shiba_chat")

local function valid_buf(b) return b ~= nil and api.nvim_buf_is_valid(b) end
local function valid_win(w) return w ~= nil and api.nvim_win_is_valid(w) end

local function find_buf(name)
  for _, b in ipairs(api.nvim_list_bufs()) do
    local n = api.nvim_buf_get_name(b)
    if n == name or n:sub(-#name) == name then return b end
  end
end

local function get_or_create(name)
  local b = find_buf(name)
  if valid_buf(b) then return b end
  b = api.nvim_create_buf(false, true)
  api.nvim_buf_set_name(b, name)
  return b
end

local function esc(s) return (s:gsub("%%", "%%%%")) end

local function winbar(view)
  if valid_win(view.log_win) then
    local text = t("chat.hint.log")
    if view.busy then text = text .. " · " .. t("chat.status.running") end
    vim.wo[view.log_win].winbar = esc(text)
  end
  if valid_win(view.input_win) then
    vim.wo[view.input_win].winbar = esc(t("chat.hint.input"))
  end
end

-- Hàm duy nhất bật modifiable tạm thời; luôn tắt lại kể cả khi lỗi.
local function with_log_writable(view, fn)
  local buf = view.log_buf
  if not valid_buf(buf) then return false end
  vim.bo[buf].modifiable = true
  local ok = pcall(fn, buf)
  vim.bo[buf].modifiable = false
  return ok
end

local function last_line(buf)
  local n = api.nvim_buf_line_count(buf)
  return n, api.nvim_buf_get_lines(buf, n - 1, n, false)[1] or ""
end

-- Ghi qua fn(buf) rồi giữ/đẩy con trỏ log theo quy tắc "không cướp con trỏ".
local function write(view, fn)
  local win = valid_win(view.log_win) and view.log_win or nil
  local follow = false
  if win and valid_buf(view.log_buf) and api.nvim_win_get_buf(win) == view.log_buf then
    follow = api.nvim_win_get_cursor(win)[1] >= api.nvim_buf_line_count(view.log_buf)
  end
  with_log_writable(view, fn)
  if follow and win and valid_buf(view.log_buf) then
    pcall(api.nvim_win_set_cursor, win, { api.nvim_buf_line_count(view.log_buf), 0 })
  end
end

function M.append_text(view, text)
  if type(text) ~= "string" or text == "" then return end
  write(view, function(buf)
    local n, last = last_line(buf)
    local parts = vim.split(text, "\n", { plain = true })
    parts[1] = last .. parts[1]
    api.nvim_buf_set_lines(buf, n - 1, n, false, parts)
  end)
end

-- Bảo đảm dòng cuối rỗng (đầu dòng mới); trả số dòng (1-based) của nó.
local function ensure_fresh_line(buf)
  local n, last = last_line(buf)
  if last ~= "" then
    api.nvim_buf_set_lines(buf, n, n, false, { "" })
    n = n + 1
  end
  return n
end

function M.append_turn_header(view, role, seq)
  write(view, function(buf)
    local n = ensure_fresh_line(buf)
    local lines = {}
    if n > 1 then lines[#lines + 1] = "" end
    local row = n + #lines
    lines[#lines + 1] = string.format("── %s #%s ──", t("chat.role." .. tostring(role)), tostring(seq))
    lines[#lines + 1] = ""
    api.nvim_buf_set_lines(buf, n - 1, n, false, lines)
    view.headers[#view.headers + 1] = row
    api.nvim_buf_set_extmark(buf, NS, row - 1, 0, { line_hl_group = "ShibaRole" })
  end)
end

function M.append_item(view, item, text)
  write(view, function(buf)
    local n = ensure_fresh_line(buf)
    api.nvim_buf_set_lines(buf, n - 1, n, false, { (tostring(text):gsub("\n", " ")), "" })
    view.items[n] = item
    api.nvim_buf_set_extmark(buf, NS, n - 1, 0, { line_hl_group = "ShibaItem" })
  end)
end

function M.view_busy(view, busy)
  view.busy = busy and true or false
  winbar(view)
end

function M.get_input(view)
  if not valid_buf(view.input_buf) then return "" end
  return table.concat(api.nvim_buf_get_lines(view.input_buf, 0, -1, false), "\n")
end

function M.clear_input(view)
  if valid_buf(view.input_buf) then api.nvim_buf_set_lines(view.input_buf, 0, -1, false, {}) end
end

function M.is_open(view)
  return view ~= nil and valid_win(view.log_win) and valid_win(view.input_win)
end

function M.close(view)
  for _, w in ipairs({ view.input_win, view.log_win }) do
    if valid_win(w) then pcall(api.nvim_win_close, w, true) end
  end
  for _, b in ipairs({ view.input_buf, view.log_buf }) do
    if valid_buf(b) then pcall(api.nvim_buf_delete, b, { force = true }) end
  end
  if views[view.feature] == view then views[view.feature] = nil end
  view.log_win, view.input_win = nil, nil
end

local function jump_header(view, dir)
  local win = view.log_win
  local cur = api.nvim_win_get_cursor(win)[1]
  local target
  if dir > 0 then
    for _, r in ipairs(view.headers) do
      if r > cur then target = r break end
    end
  else
    for i = #view.headers, 1, -1 do
      if view.headers[i] < cur then target = view.headers[i] break end
    end
  end
  if target then api.nvim_win_set_cursor(win, { target, 0 }) end
end

-- Handlers đọc qua view.handlers để mở lại cùng feature có thể thay handlers.
local function call(view, name, ...)
  local fn = view.handlers and view.handlers[name]
  if fn then return fn(...) end
end

local function setup_log(view)
  local buf = view.log_buf
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].filetype = "shibachat"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = false
  local function open_item()
    local item = view.items[api.nvim_win_get_cursor(0)[1]]
    if item ~= nil then call(view, "on_item", item) end
  end
  keymaps.buffer_local(buf, {
    ["<CR>"] = { open_item, desc = "shiba: mở mục" },
    gf = { open_item, desc = "shiba: mở mục" },
    ["]u"] = { function() jump_header(view, 1) end, desc = "shiba: lượt sau" },
    ["[u"] = { function() jump_header(view, -1) end, desc = "shiba: lượt trước" },
    ["<C-c>"] = { function() call(view, "on_stop") end, desc = "shiba: dừng" },
  })
end

-- Ngoại lệ có chủ đích (PRD FR-8): ô nhập là buffer modifiable nên keymaps.buffer_local
-- từ chối; chỉ đặt đúng hai phím buffer-local, không có phím toàn cục.
local function setup_input(view)
  local buf = view.input_buf
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].swapfile = false
  vim.keymap.set("n", "<CR>", function()
    call(view, "on_send", M.get_input(view))
  end, { buffer = buf, nowait = true, silent = true, desc = "shiba: gửi" })
  vim.keymap.set("n", "<C-c>", function()
    call(view, "on_stop")
  end, { buffer = buf, nowait = true, silent = true, desc = "shiba: dừng" })
end

local function make_windows(view)
  view.log_win = api.nvim_get_current_win()
  api.nvim_win_set_buf(view.log_win, view.log_buf)
  vim.cmd("belowright 5split")
  view.input_win = api.nvim_get_current_win()
  api.nvim_win_set_buf(view.input_win, view.input_buf)
  for _, w in ipairs({ view.log_win, view.input_win }) do
    vim.wo[w].wrap = true
    vim.wo[w].number = false
    vim.wo[w].signcolumn = "no"
  end
end

function M.open(feature, handlers)
  hl.setup()
  local view = views[feature]
  if view and valid_buf(view.log_buf) and valid_buf(view.input_buf) then
    view.handlers = handlers or {}
    if not M.is_open(view) then make_windows(view) end
    winbar(view)
    api.nvim_set_current_win(view.input_win)
    return view
  end

  view = { feature = feature, handlers = handlers or {}, headers = {}, items = {}, busy = false }
  view.log_buf = get_or_create("shiba://chat/" .. feature)
  view.input_buf = get_or_create("shiba://chat/" .. feature .. "/input")
  make_windows(view)
  setup_log(view)
  setup_input(view)
  views[feature] = view
  winbar(view)
  api.nvim_set_current_win(view.input_win)
  return view
end

return M
