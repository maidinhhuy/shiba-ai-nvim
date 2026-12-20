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

local function map(lhs) return vim.fn.maparg(lhs, "n", false, true) end

describe("e2e chat", function()
  it("gửi → Đề xuất → đóng → mở lại thấy lịch sử → chạy lại", function()
    local lines = fixture_lines()
    vim.cmd("silent! only")
    vim.g.mapleader = " "
    keymaps.clear()
    config.reset()
    local cwd = vim.fn.tempname()
    vim.fn.mkdir(cwd, "p")
    local old_cwd = vim.fn.getcwd()
    vim.cmd("cd " .. vim.fn.fnameescape(cwd))
    local orig_notify = vim.notify
    vim.notify = function() end
    i18n.set_locale("vi")
    shiba.setup({ executable_check = function() return true end })
    proc.set_backend(proc.fake_backend({ stdout_lines = lines, code = 0 }))
    local ok, err = pcall(function()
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

      map("<leader>Sq").callback()
      eq(nil, session.current())
      map("<leader>Sc").callback()
      truthy(session.current())
      local log = log_text()
      truthy(log:find("sửa a.txt", 1, true), log)
      truthy(log:find("xin chào", 1, true), log)

      map("<leader>Sr").callback()
      truthy(vim.wait(3000, function()
        local c = session.current()
        return c and not c.busy
      end, 10), log_text())
      vim.wait(50)
      truthy(log_text():find("xin chào", 1, true), log_text())
    end)
    proc.set_backend(nil)
    pcall(session.close)
    keymaps.clear()
    vim.notify = orig_notify
    vim.cmd("cd " .. vim.fn.fnameescape(old_cwd))
    config.reset()
    if not ok then error(err, 0) end
  end)

  it(":Shiba chat khi thiếu claude → thông báo, không ném", function()
    vim.cmd("silent! only")
    keymaps.clear()
    config.reset()
    local old_path = vim.env.PATH
    local msgs = {}
    local orig_notify = vim.notify
    vim.notify = function(m) msgs[#msgs + 1] = m end
    i18n.set_locale("vi")
    shiba.setup({})
    vim.env.PATH = vim.fn.tempname()
    local ok, err = pcall(function()
      vim.cmd("Shiba chat")
      local sent, serr = pcall(session.send, "xin chào")
      truthy(sent, tostring(serr))
    end)
    vim.env.PATH = old_path
    pcall(session.close)
    keymaps.clear()
    vim.notify = orig_notify
    config.reset()
    truthy(ok, tostring(err))
    local found = false
    for _, m in ipairs(msgs) do
      if m == t("error.provider.missing", "claude") then found = true end
    end
    truthy(found, vim.inspect(msgs))
  end)
end)
