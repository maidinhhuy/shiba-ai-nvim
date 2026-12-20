local proc = require("shiba.proc")
local session = require("shiba.chat.session")
local i18n = require("shiba.i18n")
local t = i18n.t

local FEATURE = "F901"
i18n.set_locale("vi")

local function fixture_lines()
  local out = {}
  for l in io.lines("tests/fixtures/stream-S1.jsonl") do out[#out + 1] = l end
  return out
end

local function make_repo()
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  local f = io.open(root .. "/a.txt", "w")
  f:write("hello")
  f:close()
  return root
end

local function read(p)
  local f = io.open(p, "r")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end

local function log_text(view)
  return table.concat(vim.api.nvim_buf_get_lines(view.log_buf, 0, -1, false), "\n")
end

local function feed(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "x", false)
end

local notes
local orig_notify = vim.notify
local function noted(msg)
  for _, n in ipairs(notes) do
    if n.msg == msg then return true end
  end
  return false
end

local function with_session(f)
  vim.cmd("silent! tabonly")
  notes = {}
  vim.notify = function(msg, level) notes[#notes + 1] = { msg = msg, level = level } end
  proc.set_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }))
  local ok, err = pcall(f)
  proc.set_backend(nil)
  pcall(session.close)
  pcall(vim.cmd, "silent! tabonly")
  vim.notify = orig_notify
  if not ok then error(err, 0) end
end

local function open(root)
  return session.open({ root = root, feature = FEATURE, cfg = { executable_check = function() return true end } })
end

local function send_and_wait(s, text)
  session.send(text)
  vim.wait(3000, function() return not s.busy end, 10)
  vim.wait(30)
end

local function proposal_items(view)
  local out = {}
  for n, item in pairs(view.items) do out[#out + 1] = { n = n, item = item } end
  table.sort(out, function(a, b) return a.n < b.n end)
  return out
end

local function last_item(view)
  local items = proposal_items(view)
  return items[#items].item
end

local function goto_hunk(s, i)
  vim.api.nvim_win_set_cursor(0, { s.diffview.headers[i], 0 })
end

describe("chat diff", function()
  it("open_last_proposal khi chưa có đề xuất -> chat.diff.none", function()
    with_session(function()
      open(make_repo())
      session.open_last_proposal()
      truthy(noted(t("chat.diff.none")))
    end)
  end)

  it("duyệt từng hunk, lưu, phục hồi khi mở lại", function()
    local root = make_repo()
    with_session(function()
      local s = open(root)
      send_and_wait(s, "sửa a.txt")
      local pending = t("chat.proposal.pending", 2, 2, 1)
      truthy(log_text(s.view):find(pending, 1, true))
      local chat_tab = vim.api.nvim_get_current_tabpage()

      s.view.handlers.on_item(last_item(s.view))
      eq(2, #vim.api.nvim_list_tabpages())
      truthy(vim.api.nvim_buf_get_name(0):find("shiba://diff/", 1, true))

      goto_hunk(s, 1)
      feed("a")
      eq("hi", read(root .. "/a.txt"))
      eq(nil, read(root .. "/notes.txt"))
      truthy(log_text(s.view):find(t("chat.proposal.partial", 1), 1, true))

      goto_hunk(s, 2)
      feed("r")
      eq(nil, read(root .. "/notes.txt"))
      feed("q")
      eq(chat_tab, vim.api.nvim_get_current_tabpage())
      truthy(log_text(s.view):find(t("chat.proposal.reviewed", 1, 1), 1, true))

      -- đóng/mở lại phiên
      session.close()
      local s2 = open(root)
      local log = log_text(s2.view)
      truthy(log:find(t("chat.proposal.reviewed", 1, 1), 1, true), log)
      truthy(not log:find(pending, 1, true), log)
      eq("hi", read(root .. "/a.txt"))
    end)
  end)

  it("a.txt bị sửa tay giữa chừng -> accept bị bỏ, đĩa không đổi", function()
    local root = make_repo()
    with_session(function()
      local s = open(root)
      send_and_wait(s, "sửa a.txt")
      session.open_last_proposal()
      truthy(vim.api.nvim_buf_get_name(0):find("shiba://diff/", 1, true))
      local f = io.open(root .. "/a.txt", "w")
      f:write("tay")
      f:close()
      goto_hunk(s, 1)
      feed("a")
      eq("tay", read(root .. "/a.txt"))
      truthy(#notes > 0)
    end)
  end)
end)
