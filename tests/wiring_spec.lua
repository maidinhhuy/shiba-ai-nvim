local shiba = require("shiba")
local keymaps = require("shiba.keymaps")
local config = require("shiba.config")
local session = require("shiba.chat.session")

describe("wiring", function()
  it(":Shiba có nargs=* và hoàn thành chat/close/rerun", function()
    vim.g.loaded_shiba = nil
    vim.cmd("runtime plugin/shiba.lua")
    local cmd = vim.api.nvim_get_commands({})["Shiba"]
    eq("*", cmd.nargs)
    eq({ "chat", "close", "rerun" }, vim.fn.getcompletion("Shiba ", "cmdline"))
    eq({ "rerun" }, vim.fn.getcompletion("Shiba re", "cmdline"))
  end)

  it("lệnh lạ báo thông báo, không ném", function()
    local orig = vim.notify
    local got
    vim.notify = function(msg) got = msg end
    local ok = pcall(vim.cmd, "Shiba bogus")
    vim.notify = orig
    truthy(ok)
    truthy(got and got ~= "")
  end)

  it("setup đăng ký hành động chat/close/rerun", function()
    keymaps.clear()
    config.reset()
    vim.g.mapleader = " "
    local called = {}
    shiba.setup({})
    local orig_chat, orig_close, orig_rerun = shiba.chat, shiba.close, shiba.rerun
    shiba.chat = function() called.chat = true end
    shiba.close = function() called.close = true end
    shiba.rerun = function() called.rerun = true end
    local function press(lhs)
      local m = vim.fn.maparg(lhs, "n", false, true)
      truthy(m.callback, lhs)
      m.callback()
    end
    press("<leader>Sc")
    press("<leader>Sq")
    press("<leader>Sr")
    shiba.chat, shiba.close, shiba.rerun = orig_chat, orig_close, orig_rerun
    eq({ chat = true, close = true, rerun = true }, called)
    keymaps.clear()
  end)

  it("chưa setup vẫn mở được Chat bằng cấu hình mặc định", function()
    config.reset()
    vim.cmd("silent! only")
    local orig = vim.notify
    vim.notify = function() end
    local ok, err = pcall(shiba.chat)
    vim.notify = orig
    pcall(session.close)
    truthy(ok, tostring(err))
  end)
end)
