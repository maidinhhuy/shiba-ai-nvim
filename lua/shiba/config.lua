-- Cấu hình: mặc định, gộp sâu, kiểm kiểu. Thuần (không gọi vim.api / vim.system).
local M = {}

M.defaults = {
  leader_prefix = "<leader>S",
  locale = nil,
  provider = "claude",
  timeout_ms = 120000,
  ascii = false,
  keys = {
    new = "n",
    workspace = "w",
    mockup = "m",
    files = "f",
    approve = "a",
    reopen = "u",
    rerun = "r",
    close = "q",
    chat = "c",
  },
}

local current

local function fail(field, expected, got)
  return nil, {
    code = "config.invalid",
    key = "error.config.type",
    detail = string.format("%s: %s (got %s)", field, expected, type(got)),
  }
end

local function nonempty_str(v) return type(v) == "string" and v ~= "" end

local function validate(cfg)
  if not nonempty_str(cfg.leader_prefix) then
    return fail("leader_prefix", "non-empty string", cfg.leader_prefix)
  end
  if cfg.locale ~= nil and type(cfg.locale) ~= "string" then
    return fail("locale", "string or nil", cfg.locale)
  end
  if not nonempty_str(cfg.provider) then return fail("provider", "non-empty string", cfg.provider) end
  if type(cfg.timeout_ms) ~= "number" or cfg.timeout_ms <= 0 or cfg.timeout_ms ~= cfg.timeout_ms then
    return fail("timeout_ms", "positive number", cfg.timeout_ms)
  end
  if type(cfg.ascii) ~= "boolean" then return fail("ascii", "boolean", cfg.ascii) end
  if type(cfg.keys) ~= "table" then return fail("keys", "table", cfg.keys) end
  for action, suffix in pairs(cfg.keys) do
    if M.defaults.keys[action] == nil then
      return fail("keys." .. tostring(action), "known action", action)
    end
    if not nonempty_str(suffix) then
      return fail("keys." .. action, "non-empty string", suffix)
    end
  end
  return cfg
end

-- Gộp sâu opts lên mặc định. Trả cfg, hoặc (nil, {code,key,detail}).
function M.merge(opts)
  if opts ~= nil and type(opts) ~= "table" then return fail("opts", "table or nil", opts) end
  local cfg = vim.deepcopy(M.defaults)
  for k, v in pairs(opts or {}) do
    if k == "keys" and type(v) == "table" then
      for a, s in pairs(v) do cfg.keys[a] = s end
    else
      cfg[k] = v
    end
  end
  return validate(cfg)
end

function M.set(cfg) current = cfg end

function M.get()
  if not current then current = vim.deepcopy(M.defaults) end
  return current
end

function M.reset() current = nil end

return M
