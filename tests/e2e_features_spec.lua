local shiba = require("shiba")
local proc = require("shiba.proc")
local config = require("shiba.config")
local keymaps = require("shiba.keymaps")
local session = require("shiba.chat.session")
local state = require("shiba.store.state")
local i18n = require("shiba.i18n")
local t = i18n.t

local function map(lhs) return vim.fn.maparg(lhs, "n", false, true) end
local function read_state(r) return assert(state.load(r .. "/.shiba", "F001")) end

describe("e2e features", function()
  it("tạo Feature → duyệt Bước → mở lại → huỷ → Workspace", function()
    vim.cmd("silent! only")
    vim.g.mapleader = " "
    keymaps.clear()
    config.reset()
    i18n.set_locale("vi")
    local r = vim.fn.tempname()
    vim.fn.mkdir(r, "p")
    local old_cwd = vim.fn.getcwd()
    vim.cmd("cd " .. vim.fn.fnameescape(r))
    r = vim.fn.getcwd() -- chuẩn hoá (macOS /private)
    local orig_notify, orig_input, orig_select = vim.notify, vim.ui.input, vim.ui.select
    vim.notify = function() end
    local answers = {}
    vim.ui.input = function(_, cb) cb(table.remove(answers, 1)) end
    local selects = {}
    vim.ui.select = function(items, _, cb) cb(table.remove(selects, 1) or items[1]) end
    shiba.setup({ executable_check = function() return true end })
    proc.set_backend(proc.fake_backend({ stdout_lines = {}, code = 0 }))

    local ok, err = pcall(function()
      -- tạo Feature
      answers = { "Đăng nhập" }
      map("<leader>Sn").callback()
      truthy(vim.uv.fs_stat(r .. "/docs/features/F001-dang-nhap"))
      truthy(vim.uv.fs_stat(r .. "/.shiba/F001/state.json"))
      eq("F001", vim.trim(table.concat(vim.fn.readfile(r .. "/.shiba/current"), "")))
      local s = session.current()
      truthy(s and s.view)
      eq("F001", s.feature)
      truthy(vim.api.nvim_buf_get_name(s.view.log_buf):find("shiba://chat/F001", 1, true))
      eq("F001 · mockup · " .. t("status.working"), shiba.statusline())

      -- duyệt mockup
      answers = { "y" }
      map("<leader>Sa").callback()
      eq("approved", read_state(r).steps.mockup.status)
      eq("F001 · prd · " .. t("status.working"), shiba.statusline())

      -- prd chưa có prd.md → từ chối
      answers = { "y" }
      map("<leader>Sa").callback()
      eq("working", read_state(r).steps.prd.status)
      eq({ "y" }, answers) -- bị từ chối trước khi hỏi xác nhận

      -- có prd.md → chờ duyệt → duyệt
      vim.fn.writefile({ "# prd" }, r .. "/docs/features/F001-dang-nhap/prd.md")
      eq("F001 · prd · " .. t("status.awaiting_approval"), shiba.statusline())
      answers = { "y" }
      map("<leader>Sa").callback()
      eq("approved", read_state(r).steps.prd.status)
      eq("F001 · design · " .. t("status.working"), shiba.statusline())

      -- mở lại prd
      selects = { "prd" }
      answers = { "y" }
      map("<leader>Su").callback()
      local st = read_state(r)
      eq("working", st.steps.prd.status)
      eq("stale", st.steps.design.status)

      -- trả lời n → không đổi
      local before = vim.deepcopy(st)
      answers = { "n" }
      map("<leader>Sa").callback()
      eq(before, read_state(r))

      -- Workspace
      map("<leader>Sw").callback()
      local buf = vim.fn.bufnr("shiba://ws")
      truthy(buf > 0)
      local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
      truthy(text:find("F001 · dang-nhap — Đăng nhập", 1, true), text)
      truthy(text:find("✓ " .. t("status.approved"), 1, true), text)
      truthy(text:find("⚠ " .. t("status.stale"), 1, true), text)
      truthy(text:find("◐ " .. t("status.awaiting_approval"), 1, true), text)
    end)

    proc.set_backend(nil)
    pcall(session.close)
    pcall(function() vim.api.nvim_buf_delete(vim.fn.bufnr("shiba://ws"), { force = true }) end)
    pcall(vim.cmd, "silent! only")
    keymaps.clear()
    vim.notify, vim.ui.input, vim.ui.select = orig_notify, orig_input, orig_select
    vim.cmd("cd " .. vim.fn.fnameescape(old_cwd))
    config.reset()
    if not ok then error(err, 0) end
  end)

  it("tên rỗng/huỷ → không tạo gì", function()
    local r = vim.fn.tempname()
    vim.fn.mkdir(r, "p")
    local old_cwd = vim.fn.getcwd()
    vim.cmd("cd " .. vim.fn.fnameescape(r))
    local orig_input = vim.ui.input
    vim.ui.input = function(_, cb) cb(nil) end
    shiba.new()
    vim.ui.input = function(_, cb) cb("   ") end
    shiba.new()
    vim.ui.input = orig_input
    vim.cmd("cd " .. vim.fn.fnameescape(old_cwd))
    eq(0, vim.fn.isdirectory(r .. "/docs"))
    eq(0, vim.fn.isdirectory(r .. "/.shiba"))
  end)
end)
