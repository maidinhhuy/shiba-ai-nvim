local M = {}

local FEATURE = "F000"

local function register_actions()
  local keymaps = require("shiba.keymaps")
  keymaps.register_action("chat", function() M.chat() end)
  keymaps.register_action("close", function() M.close() end)
  keymaps.register_action("rerun", function() M.rerun() end)
  keymaps.register_action("diff", function() M.diff() end)
end

-- setup(opts) -> cfg | nil, err. Không ném lỗi thô; lỗi kiểu trả {code,key,detail}.
function M.setup(opts)
  local config = require("shiba.config")
  local cfg, err = config.merge(opts)
  if not cfg then
    require("shiba.notify").error(err)
    return nil, err
  end
  config.set(cfg)
  if cfg.locale then require("shiba.i18n").set_locale(cfg.locale) end
  require("shiba.keymaps").setup(cfg)
  register_actions()
  return cfg
end

-- Mở Chat (root = cwd, feature F000). Chưa setup thì dùng cấu hình mặc định.
function M.chat()
  local session = require("shiba.chat.session")
  local buffers = require("shiba.chat.buffers")
  local cur = session.current()
  if cur and cur.view and buffers.is_open(cur.view) then
    pcall(vim.api.nvim_set_current_win, cur.view.input_win)
    return cur
  end
  local root = vim.fn.getcwd()
  local s = session.open({ root = root, feature = FEATURE, cfg = require("shiba.config").get() })
  require("shiba.notify").notify("chat.opened", vim.log.levels.INFO, root)
  return s
end

function M.close() require("shiba.chat.session").close() end

function M.rerun() require("shiba.chat.session").rerun() end

function M.diff() require("shiba.chat.session").open_last_proposal() end

-- Lệnh :Shiba <tên>
function M.command(args)
  local name = args and args[1]
  local fn = ({ chat = M.chat, close = M.close, rerun = M.rerun, diff = M.diff })[name or "chat"]
  if not fn then
    require("shiba.notify").notify("error.unknown", vim.log.levels.WARN)
    return
  end
  fn()
end

return M
