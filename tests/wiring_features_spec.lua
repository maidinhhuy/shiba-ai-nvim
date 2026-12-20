local shiba = require("shiba")
local keymaps = require("shiba.keymaps")
local config = require("shiba.config")
local features = require("shiba.store.features")
local state = require("shiba.store.state")
local i18n = require("shiba.i18n")

local function tmp_repo()
  local r = vim.fn.tempname()
  vim.fn.mkdir(r, "p")
  return r
end

describe("wiring features", function()
  it("các lệnh con tồn tại và hoàn thành", function()
    vim.g.loaded_shiba = nil
    vim.cmd("runtime plugin/shiba.lua")
    for _, c in ipairs({ "new", "ws", "approve", "reopen", "feature", "diff" }) do
      local got = vim.fn.getcompletion("Shiba " .. c, "cmdline")
      truthy(vim.tbl_contains(got, c), c .. " " .. vim.inspect(got))
    end
    eq({ "chat", "close", "rerun" }, vim.fn.getcompletion("Shiba ", "cmdline"))
  end)

  it("nạp plugin/shiba.lua không require gates/workspace", function()
    package.loaded["shiba.gates"] = nil
    package.loaded["shiba.ui.workspace"] = nil
    vim.g.loaded_shiba = nil
    vim.cmd("runtime plugin/shiba.lua")
    eq(nil, package.loaded["shiba.gates"])
    eq(nil, package.loaded["shiba.ui.workspace"])
  end)

  it("setup đăng ký hành động new/workspace/approve/reopen", function()
    keymaps.clear()
    config.reset()
    vim.g.mapleader = " "
    shiba.setup({})
    local called = {}
    local o_new, o_ws, o_ap, o_re = shiba.new, shiba.workspace, shiba.approve, shiba.reopen
    shiba.new = function() called.new = true end
    shiba.workspace = function() called.ws = true end
    shiba.approve = function() called.approve = true end
    shiba.reopen = function() called.reopen = true end
    for _, lhs in ipairs({ "<leader>Sn", "<leader>Sw", "<leader>Sa", "<leader>Su" }) do
      local m = vim.fn.maparg(lhs, "n", false, true)
      truthy(m.callback, lhs)
      m.callback()
    end
    shiba.new, shiba.workspace, shiba.approve, shiba.reopen = o_new, o_ws, o_ap, o_re
    eq({ new = true, ws = true, approve = true, reopen = true }, called)
    keymaps.clear()
  end)

  it("register_fingerprint dùng bởi refresh_drift → Bước stale(drift)", function()
    i18n.set_locale("vi")
    local r = tmp_repo()
    assert(features.create(r, "Demo"))
    local old_cwd = vim.fn.getcwd()
    vim.cmd("cd " .. vim.fn.fnameescape(r))
    local orig_notify, orig_input = vim.notify, vim.ui.input
    vim.notify = function() end
    vim.ui.input = function(_, cb) cb("y") end
    local ok, err = pcall(function()
      shiba.register_fingerprint("mockup", function() return "A" end)
      shiba.approve()
      local st = assert(state.load(r .. "/.shiba", "F001"))
      eq("approved", st.steps.mockup.status)
      eq("A", st.steps.mockup.fingerprint)
      eq({}, shiba.refresh_drift())
      shiba.register_fingerprint("mockup", function() return "B" end)
      eq({ "mockup" }, shiba.refresh_drift())
      st = assert(state.load(r .. "/.shiba", "F001"))
      eq("stale", st.steps.mockup.status)
      eq("drift", st.steps.mockup.stale_reason)
    end)
    shiba.register_fingerprint("mockup", nil)
    vim.notify, vim.ui.input = orig_notify, orig_input
    vim.cmd("cd " .. vim.fn.fnameescape(old_cwd))
    if not ok then error(err, 0) end
  end)

  it("statusline() khi chưa có Feature", function()
    i18n.set_locale("vi")
    local r = tmp_repo()
    local old_cwd = vim.fn.getcwd()
    vim.cmd("cd " .. vim.fn.fnameescape(r))
    local s = shiba.statusline()
    vim.cmd("cd " .. vim.fn.fnameescape(old_cwd))
    eq(i18n.t("statusline.none"), s)
  end)
end)
