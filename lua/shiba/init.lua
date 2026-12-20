local M = {}

local DEFAULT_FEATURE = "F000"

local ws_view -- view Workspace đang dùng (nếu đã mở)
local fingerprint_fns = {}

local function register_actions()
  local keymaps = require("shiba.keymaps")
  keymaps.register_action("chat", function() M.chat() end)
  keymaps.register_action("close", function() M.close() end)
  keymaps.register_action("rerun", function() M.rerun() end)
  keymaps.register_action("diff", function() M.diff() end)
  keymaps.register_action("new", function() M.new() end)
  keymaps.register_action("workspace", function() M.workspace() end)
  keymaps.register_action("approve", function() M.approve() end)
  keymaps.register_action("reopen", function() M.reopen() end)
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

-- Mở Chat (root = cwd, Feature hiện hành; chưa có thì F000). Chưa setup thì dùng cấu hình mặc định.
function M.chat(feature_id)
  local session = require("shiba.chat.session")
  local buffers = require("shiba.chat.buffers")
  local root = vim.fn.getcwd()
  local fid = feature_id or require("shiba.store.features").get_current(root) or DEFAULT_FEATURE
  local cur = session.current()
  if cur and cur.view and buffers.is_open(cur.view) and cur.feature == fid and cur.root == root then
    pcall(vim.api.nvim_set_current_win, cur.view.input_win)
    return cur
  end
  local s = session.open({ root = root, feature = fid, cfg = require("shiba.config").get() })
  require("shiba.notify").notify("chat.opened", vim.log.levels.INFO, root)
  return s
end

function M.close() require("shiba.chat.session").close() end

function M.rerun() require("shiba.chat.session").rerun() end

function M.diff() require("shiba.chat.session").open_last_proposal() end

-- Vân tay của một Bước: chưa có nguồn nào (chờ feature Mockup). fn(root, feature_id) -> string|nil.
function M.register_fingerprint(step, fn)
  fingerprint_fns[step] = fn
end

local function ws_open()
  return ws_view and vim.api.nvim_buf_is_valid(ws_view.buf)
end

local function refresh_ws()
  if ws_open() then require("shiba.ui.workspace").refresh(ws_view) end
end

local function make_env(root, feature_id)
  return {
    exists = function(path) return vim.uv.fs_stat(path) ~= nil end,
    confirm = function(text, cb) require("shiba.ui.confirm").ask(text, cb) end,
    select = function(items, title, cb)
      vim.ui.select(items, { prompt = title }, function(item) cb(item) end)
    end,
    fingerprints = function(step)
      local fn = fingerprint_fns[step]
      if not fn then return nil end
      local ok, fp = pcall(fn, root, feature_id)
      if ok and type(fp) == "string" then return fp end
      return nil
    end,
    pending_proposals = function() return require("shiba.chat.session").pending_proposals() end,
    on_change = function() refresh_ws() end,
    now = function() return os.time() end,
  }
end

-- Trả opts, env cho Feature hiện hành; nil khi chưa có Feature.
local function gate_ctx()
  local root = vim.fn.getcwd()
  local id = require("shiba.store.features").get_current(root)
  if not id then
    require("shiba.notify").notify("feature.none", vim.log.levels.WARN)
    return nil
  end
  return { root = root, feature = id }, make_env(root, id)
end

function M.approve()
  local opts, env = gate_ctx()
  if opts then require("shiba.gates").approve(opts, env) end
end

function M.reopen()
  local opts, env = gate_ctx()
  if opts then require("shiba.gates").reopen(opts, env) end
end

-- Làm mới lệch cho Feature hiện hành bằng các vân tay đã đăng ký.
function M.refresh_drift()
  local root = vim.fn.getcwd()
  local id = require("shiba.store.features").get_current(root)
  if not id then return {} end
  return require("shiba.gates").refresh_drift({ root = root, feature = id }, make_env(root, id))
end

function M.new()
  local notify = require("shiba.notify")
  local i18n = require("shiba.i18n")
  vim.ui.input({ prompt = i18n.t("feature.prompt.title") }, function(name)
    if name == nil or vim.trim(name) == "" then return end
    local root = vim.fn.getcwd()
    local info, err = require("shiba.store.features").create(root, name)
    if not info then
      notify.error(err)
      return
    end
    notify.notify("feature.created", vim.log.levels.INFO, info.id, info.title)
    refresh_ws()
    M.chat(info.id)
  end)
end

function M.switch()
  local notify = require("shiba.notify")
  local i18n = require("shiba.i18n")
  local features = require("shiba.store.features")
  local root = vim.fn.getcwd()
  local list = features.list(root)
  if #list == 0 then
    notify.notify("feature.none", vim.log.levels.WARN)
    return
  end
  local items = {}
  for _, f in ipairs(list) do items[#items + 1] = f.id end
  local by_id = {}
  for _, f in ipairs(list) do by_id[f.id] = f end
  vim.ui.select(items, {
    prompt = i18n.t("feature.select.title"),
    format_item = function(id)
      local f = by_id[id]
      return f and (id .. " · " .. (f.title or f.slug or "")) or id
    end,
  }, function(id)
    if not id then return end
    local ok, err = features.set_current(root, id)
    if not ok then
      notify.error(err)
      return
    end
    notify.notify("feature.switched", vim.log.levels.INFO, id)
    refresh_ws()
  end)
end

function M.workspace()
  local root = vim.fn.getcwd()
  M.refresh_drift()
  ws_view = require("shiba.ui.workspace").open(root, {
    on_approve = function() M.approve() end,
    on_reopen = function() M.reopen() end,
    on_chat = function() M.chat() end,
    on_new = function() M.new() end,
    on_switch = function() M.switch() end,
  })
  return ws_view
end

function M.statusline()
  return require("shiba.ui.statusline").current_segment(vim.fn.getcwd())
end

-- Lệnh :Shiba <tên>
function M.command(args)
  local name = args and args[1]
  local fn = ({
    chat = function() M.chat() end,
    close = M.close,
    rerun = M.rerun,
    diff = M.diff,
    new = M.new,
    ws = M.workspace,
    approve = M.approve,
    reopen = M.reopen,
    feature = M.switch,
  })[name or "chat"]
  if not fn then
    require("shiba.notify").notify("error.unknown", vim.log.levels.WARN)
    return
  end
  fn()
end

return M
