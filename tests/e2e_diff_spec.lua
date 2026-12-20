local shiba = require("shiba")
local proc = require("shiba.proc")
local config = require("shiba.config")
local keymaps = require("shiba.keymaps")
local session = require("shiba.chat.session")
local i18n = require("shiba.i18n")
local t = i18n.t

local function fixture_lines()
  local out = {}
  for l in io.lines("tests/fixtures/stream-S1.jsonl") do out[#out + 1] = l end
  return out
end

local function log_text()
  local s = session.current()
  return s and table.concat(vim.api.nvim_buf_get_lines(s.view.log_buf, 0, -1, false), "\n") or ""
end

local function read(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end

local function listing(dir)
  local out = {}
  for name in vim.fs.dir(dir) do out[#out + 1] = name end
  table.sort(out)
  return out
end

-- Dựng repo tạm, setup, mở Chat, gửi và chờ dòng pending. Trả về ctx.
local function start()
  local lines = fixture_lines() -- đọc trước khi cd (đường dẫn tương đối)
  vim.cmd("silent! only")
  vim.g.mapleader = " "
  keymaps.clear()
  config.reset()
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  vim.fn.writefile({ "hello" }, root .. "/a.txt")
  vim.fn.writefile({ "all: ;" }, root .. "/Makefile")
  vim.fn.mkdir(root .. "/.git", "p")
  vim.fn.writefile({ "ref: x" }, root .. "/.git/HEAD")
  local ctx = {
    root = root,
    old_cwd = vim.fn.getcwd(),
    orig_notify = vim.notify,
    orig_input = vim.ui.input,
    msgs = {},
  }
  vim.cmd("cd " .. vim.fn.fnameescape(root))
  vim.notify = function(m) ctx.msgs[#ctx.msgs + 1] = m end
  i18n.set_locale("vi")
  shiba.setup({ executable_check = function() return true end })
  proc.set_backend(proc.fake_backend({ stdout_lines = lines, code = 0 }))
  vim.cmd("Shiba chat")
  local s = session.current()
  truthy(s and s.view)
  vim.api.nvim_set_current_win(s.view.input_win)
  vim.api.nvim_buf_set_lines(s.view.input_buf, 0, -1, false, { "sửa a.txt" })
  vim.cmd("stopinsert")
  vim.cmd("normal \r")
  local pending = t("chat.proposal.pending", 2, 2, 1)
  truthy(vim.wait(3000, function() return log_text():find(pending, 1, true) ~= nil end, 10), log_text())
  vim.wait(50)
  ctx.pending = pending
  return ctx
end

local function finish(ctx)
  proc.set_backend(nil)
  pcall(session.close)
  keymaps.clear()
  vim.notify = ctx.orig_notify
  vim.ui.input = ctx.orig_input
  vim.cmd("cd " .. vim.fn.fnameescape(ctx.old_cwd))
  config.reset()
end

local function open_by_enter(ctx)
  local s = session.current()
  local lines = vim.api.nvim_buf_get_lines(s.view.log_buf, 0, -1, false)
  local row
  for i, l in ipairs(lines) do
    if l:find(ctx.pending, 1, true) then row = i end
  end
  truthy(row)
  vim.api.nvim_set_current_win(s.view.log_win)
  vim.api.nvim_win_set_cursor(s.view.log_win, { row, 0 })
  vim.cmd("normal \r")
  eq("shibadiff", vim.bo.filetype)
end

describe("e2e diff", function()
  it("<CR> mở Diff; a chấp nhận a.txt, r từ chối new-file, q đóng", function()
    local ctx = start()
    local ok, err = pcall(function()
      open_by_enter(ctx)
      -- Diff mở với con trỏ ở hunk đầu; về dòng tiêu đề để ]h tới đúng hunk a.txt.
      vim.api.nvim_win_set_cursor(0, { 1, 0 })
      vim.cmd("normal ]h")
      vim.cmd("normal a")
      eq("hi\n", read(ctx.root .. "/a.txt"))
      vim.cmd("normal ]h")
      vim.cmd("normal r")
      vim.cmd("normal q")
      eq("hi\n", read(ctx.root .. "/a.txt"))
      eq(nil, read(ctx.root .. "/notes.txt"))
      eq({ ".git", ".shiba", "Makefile", "a.txt" }, listing(ctx.root))
      eq("all: ;\n", read(ctx.root .. "/Makefile"))
      eq("ref: x\n", read(ctx.root .. "/.git/HEAD"))
      eq({ "HEAD" }, listing(ctx.root .. "/.git"))
    end)
    finish(ctx)
    if not ok then error(err, 0) end
  end)

  it("A + y áp toàn bộ", function()
    local ctx = start()
    local ok, err = pcall(function()
      open_by_enter(ctx)
      local prompts = {}
      vim.ui.input = function(opts, cb)
        prompts[#prompts + 1] = opts.prompt
        cb("y")
      end
      vim.cmd("normal A")
      eq(1, #prompts)
      truthy(prompts[1]:find(t("diff.confirm.all", 2), 1, true), prompts[1])
      eq("hi\n", read(ctx.root .. "/a.txt"))
      eq("xin chào\n", read(ctx.root .. "/notes.txt"))
      vim.cmd("normal q")
      eq({ ".git", ".shiba", "Makefile", "a.txt", "notes.txt" }, listing(ctx.root))
    end)
    finish(ctx)
    if not ok then error(err, 0) end
  end)

  it(":Shiba diff khi chưa có đề xuất không ném lỗi", function()
    vim.cmd("silent! only")
    keymaps.clear()
    config.reset()
    pcall(session.close)
    local msgs = {}
    local orig = vim.notify
    vim.notify = function(m) msgs[#msgs + 1] = m end
    i18n.set_locale("vi")
    shiba.setup({})
    local ok, err = pcall(vim.cmd, "Shiba diff")
    vim.notify = orig
    keymaps.clear()
    config.reset()
    truthy(ok, tostring(err))
    truthy(vim.tbl_contains(msgs, t("chat.diff.none")), vim.inspect(msgs))
  end)
end)
