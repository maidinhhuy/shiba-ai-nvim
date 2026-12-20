-- UI Diff view: buffer duyệt hunk (nomodifiable, tab mới). Chỉ đọc `plan` và gọi `ops`;
-- không tự ghi file, không biết tới proposal.apply.
local i18n = require("shiba.i18n")
local keymaps = require("shiba.keymaps")
local notify = require("shiba.notify")
local hl = require("shiba.ui.hl")

local M = {}
local api = vim.api
local t = i18n.t
local NS = api.nvim_create_namespace("shiba_diffview")
local counter = 0

-- confirm mặc định: bọc vim.ui.input; CHỈ `y` hoặc `Y` (đúng một ký tự) là đồng ý.
-- Enter rỗng, `n`, `yes`, nil (huỷ) đều là không đồng ý.
function M.confirm(prompt, cb)
  vim.ui.input({ prompt = prompt .. " " }, function(answer)
    cb(answer == "y" or answer == "Y")
  end)
end

local function esc(s) return (s:gsub("%%", "%%%%")) end

-- Trạng thái hiệu dụng: hunk pending của file stale hiển thị là stale.
local function eff_state(file, hunk)
  local s = hunk.state or "pending"
  if s == "pending" and file.status == "stale" then return "stale" end
  return s
end

local function hunk_of(view, fi, hi)
  local f = view.plan.files and view.plan.files[fi]
  return f, f and f.hunks and f.hunks[hi]
end

local function pending_list(plan)
  local out = {}
  for fi, f in ipairs(plan.files or {}) do
    if f.status ~= "stale" then
      for hi, h in ipairs(f.hunks or {}) do
        if h.state == "pending" then out[#out + 1] = { fi, hi } end
      end
    end
  end
  return out
end

local function counts(plan)
  local c = { applied = 0, rejected = 0, stale = 0, pending = 0 }
  for _, f in ipairs(plan.files or {}) do
    for _, h in ipairs(f.hunks or {}) do
      local s = eff_state(f, h)
      if c[s] ~= nil then c[s] = c[s] + 1 end
    end
  end
  return c
end

local function snapshot(plan)
  local parts = {}
  for fi, f in ipairs(plan.files or {}) do
    parts[#parts + 1] = fi .. ":" .. tostring(f.status)
    for hi, h in ipairs(f.hunks or {}) do
      parts[#parts + 1] = fi .. "." .. hi .. ":" .. tostring(h.state)
    end
  end
  return table.concat(parts, "|")
end

local function build(plan)
  local lines, marks, ranges, headers = {}, {}, {}, {}
  local function add(text, group)
    lines[#lines + 1] = text
    if group then marks[#marks + 1] = { #lines - 1, group } end
    return #lines
  end
  add(t("diff.title", tostring(plan.root or "")), "ShibaRole")
  local total, any_stale = 0, false
  for _, f in ipairs(plan.files or {}) do
    total = total + #(f.hunks or {})
    if f.status == "stale" then any_stale = true end
  end
  if total == 0 and not any_stale then
    add("")
    add(t("diff.empty"), "ShibaDim")
    return lines, marks, ranges, headers
  end
  for fi, f in ipairs(plan.files or {}) do
    add("")
    local key = f.kind == "new" and "diff.file.new" or "diff.file.edit"
    add(t(key, f.path or ""), "ShibaItem")
    if f.status == "stale" then
      add("  " .. t(f.reason_key or "diff.err.changed", f.reason_detail or f.path or ""), "ShibaErr")
    end
    for hi, h in ipairs(f.hunks or {}) do
      local label = t("diff.hunk." .. eff_state(f, h))
      local head = (h.header and h.header ~= "") and h.header or "@@"
      local first = add(head .. "  [" .. label .. "]", "ShibaRole")
      headers[#headers + 1] = first
      for _, l in ipairs(h.lines or {}) do
        local op = l.op or " "
        local group = op == "+" and "ShibaDiffAdd" or (op == "-" and "ShibaDiffDel" or "ShibaDim")
        add(op .. (l.text or ""), group)
      end
      ranges[#ranges + 1] = { first = first, last = #lines, fi = fi, hi = hi }
    end
  end
  return lines, marks, ranges, headers
end

local function valid_buf(b) return b ~= nil and api.nvim_buf_is_valid(b) end
local function valid_win(w) return w ~= nil and api.nvim_win_is_valid(w) end

-- Vẽ lại toàn bộ; buffer luôn nomodifiable sau khi vẽ (kể cả khi lỗi).
function M.redraw(view)
  if not valid_buf(view.buf) then return false end
  local lines, marks, ranges, headers = build(view.plan)
  view.ranges, view.headers = ranges, headers
  local cursor
  if valid_win(view.win) and api.nvim_win_get_buf(view.win) == view.buf then
    cursor = api.nvim_win_get_cursor(view.win)
  end
  vim.bo[view.buf].modifiable = true
  local ok = pcall(function()
    api.nvim_buf_set_lines(view.buf, 0, -1, false, lines)
    api.nvim_buf_clear_namespace(view.buf, NS, 0, -1)
    for _, m in ipairs(marks) do
      api.nvim_buf_set_extmark(view.buf, NS, m[1], 0, { line_hl_group = m[2] })
    end
  end)
  vim.bo[view.buf].modifiable = false
  if cursor then
    pcall(api.nvim_win_set_cursor, view.win, { math.min(cursor[1], #lines), cursor[2] })
  end
  return ok
end

local function current_range(view)
  local line = valid_win(view.win) and api.nvim_win_get_cursor(view.win)[1] or api.nvim_win_get_cursor(0)[1]
  for _, r in ipairs(view.ranges or {}) do
    if line >= r.first and line <= r.last then return r end
  end
end

local function jump(view, dir)
  if not valid_win(view.win) then return end
  local cur = api.nvim_win_get_cursor(view.win)[1]
  local target
  if dir > 0 then
    for _, h in ipairs(view.headers) do
      if h > cur then target = h break end
    end
  else
    for i = #view.headers, 1, -1 do
      if view.headers[i] < cur then target = view.headers[i] break end
    end
  end
  -- Dừng ở biên: không vòng, không báo lỗi.
  if target then api.nvim_win_set_cursor(view.win, { target, 0 }) end
end

-- Sau a/r/A: nếu plan đổi thì vẽ lại, gọi on_change, và báo diff.done khi hết pending.
local function changed(view, before)
  if snapshot(view.plan) == before then return end
  M.redraw(view)
  if view.ops.on_change then view.ops.on_change(view.plan) end
  if #pending_list(view.plan) == 0 then
    local c = counts(view.plan)
    notify.notify("diff.done", vim.log.levels.INFO, c.applied, c.rejected, c.stale)
  end
end

-- Hunk dưới con trỏ có thao tác được không (pending, file ok)? Không thì thông báo, trả nil.
local function target(view)
  local r = current_range(view)
  if not r then
    notify.notify("diff.hunk.none", vim.log.levels.WARN)
    return nil
  end
  local f, h = hunk_of(view, r.fi, r.hi)
  local s = eff_state(f, h)
  if s ~= "pending" then
    notify.notify("diff.hunk." .. s, vim.log.levels.INFO)
    return nil
  end
  return r.fi, r.hi, h
end

local function confirm(view, text, cb)
  local fn = view.ops.confirm or M.confirm
  fn(text, cb)
end

-- Gọi ops.accept; lỗi → notify.error. Trả true nếu thành công.
local function do_accept(view, fi, hi)
  local ok, err = view.ops.accept(fi, hi)
  if not ok then
    notify.error(err)
    return false
  end
  return true
end

local function act_accept(view)
  local fi, hi, h = target(view)
  if not fi then return end
  local before = snapshot(view.plan)
  local function go()
    if view.closed then return end
    do_accept(view, fi, hi)
    changed(view, before)
  end
  if h.needs_confirm then
    confirm(view, t("diff.confirm.sensitive"), function(yes)
      if yes then go() end
    end)
  else
    go()
  end
end

local function act_reject(view)
  local fi, hi = target(view)
  if not fi then return end
  local before = snapshot(view.plan)
  local ok, err = view.ops.reject(fi, hi)
  if ok == nil and err then notify.error(err) end
  changed(view, before)
end

local function act_accept_all(view)
  local list = pending_list(view.plan)
  if #list == 0 then
    notify.notify("diff.hunk.none", vim.log.levels.WARN)
    return
  end
  local before = snapshot(view.plan)
  local function step(i)
    if view.closed then return end
    local item = list[i]
    if not item then return changed(view, before) end
    local fi, hi = item[1], item[2]
    local _, h = hunk_of(view, fi, hi)
    if not h or h.state ~= "pending" then return step(i + 1) end
    local function go()
      -- Dừng ở lỗi đầu tiên, giữ những hunk đã áp.
      if do_accept(view, fi, hi) then step(i + 1) else changed(view, before) end
    end
    if h.needs_confirm then
      confirm(view, t("diff.confirm.sensitive"), function(yes)
        if yes then go() else step(i + 1) end
      end)
    else
      go()
    end
  end
  confirm(view, t("diff.confirm.all", #list), function(yes)
    if yes then step(1) end
  end)
end

-- Đóng view; on_close đúng một lần.
function M.close(view)
  if view.closed then return end
  view.closed = true
  if view.autocmd then pcall(api.nvim_del_autocmd, view.autocmd) end
  if view.ops.on_close then view.ops.on_close(view.plan) end
  if valid_win(view.win) then
    if not pcall(api.nvim_win_close, view.win, true) and valid_buf(view.buf) then
      pcall(api.nvim_buf_delete, view.buf, { force = true })
    end
  elseif valid_buf(view.buf) then
    pcall(api.nvim_buf_delete, view.buf, { force = true })
  end
end

function M.open(plan, ops)
  hl.setup()
  counter = counter + 1
  local view = { plan = plan, ops = ops or {}, closed = false }
  vim.cmd("tabnew")
  view.tab = api.nvim_get_current_tabpage()
  view.win = api.nvim_get_current_win()
  view.buf = api.nvim_create_buf(false, true)
  api.nvim_buf_set_name(view.buf, "shiba://diff/" .. counter)
  api.nvim_win_set_buf(view.win, view.buf)
  local b = view.buf
  vim.bo[b].buftype = "nofile"
  vim.bo[b].bufhidden = "wipe"
  vim.bo[b].swapfile = false
  vim.bo[b].filetype = "shibadiff"
  M.redraw(view)
  vim.wo[view.win].winbar = esc(t("diff.hint"))
  keymaps.buffer_local(b, {
    ["]h"] = { function() jump(view, 1) end, desc = "shiba: hunk sau" },
    ["[h"] = { function() jump(view, -1) end, desc = "shiba: hunk trước" },
    a = { function() act_accept(view) end, desc = "shiba: chấp nhận hunk" },
    r = { function() act_reject(view) end, desc = "shiba: từ chối hunk" },
    A = { function() act_accept_all(view) end, desc = "shiba: chấp nhận hết" },
    q = { function() M.close(view) end, desc = "shiba: đóng" },
  })
  -- Buffer bị xoá/tab đóng bằng cách khác vẫn phải gọi on_close một lần.
  view.autocmd = api.nvim_create_autocmd("BufWipeout", {
    buffer = b,
    once = true,
    callback = function()
      view.autocmd = nil
      if not view.closed then
        view.closed = true
        if view.ops.on_close then view.ops.on_close(view.plan) end
      end
    end,
  })
  local first = view.headers and view.headers[1]
  if first then pcall(api.nvim_win_set_cursor, view.win, { first, 0 }) end
  return view
end

return M
