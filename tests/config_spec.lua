local config = require("shiba.config")
local shiba = require("shiba")
local keymaps = require("shiba.keymaps")
local notify = require("shiba.notify")
local i18n = require("shiba.i18n")

local MODES = { "n", "i", "v", "x", "s", "o", "c", "t" }

local function all_maps()
  local out = {}
  for _, m in ipairs(MODES) do
    for _, km in ipairs(vim.api.nvim_get_keymap(m)) do
      out[m .. "\0" .. km.lhsraw] = km
    end
  end
  return out
end

-- Phím toàn cục mới sinh ra bởi fn(), dạng { [lhsraw] = keymap }.
local function new_maps(fn)
  local before = all_maps()
  fn()
  local added = {}
  for k, km in pairs(all_maps()) do
    if not before[k] then added[km.lhsraw] = km end
  end
  return added
end

local function term(s) return vim.api.nvim_replace_termcodes(s, true, true, true) end

local function reset()
  keymaps.clear()
  config.reset()
  vim.g.mapleader = " "
end

describe("config.defaults", function()
  it("giá trị mặc định", function()
    local d = config.defaults
    eq("<leader>S", d.leader_prefix)
    eq(nil, d.locale)
    eq("claude", d.provider)
    eq(120000, d.timeout_ms)
    eq(false, d.ascii)
    eq({ new = "n", workspace = "w", mockup = "m", files = "f",
         approve = "a", reopen = "u", rerun = "r", close = "q", chat = "c" }, d.keys)
  end)
end)

describe("config.merge", function()
  it("opts rỗng cho ra mặc định, không sửa defaults", function()
    local cfg, err = config.merge(nil)
    eq(nil, err)
    eq(config.defaults, cfg)
    cfg.keys.new = "zzz"
    eq("n", config.defaults.keys.new)
  end)

  it("ghi đè một phím, giữ các phím còn lại", function()
    local cfg = config.merge({ keys = { new = "N" } })
    eq("N", cfg.keys.new)
    eq("w", cfg.keys.workspace)
    eq("q", cfg.keys.close)
  end)

  it("kiểu sai bị từ chối với khoá i18n", function()
    local bad = {
      { leader_prefix = 1 }, { leader_prefix = "" }, { locale = 5 }, { provider = {} },
      { timeout_ms = "120" }, { timeout_ms = -1 }, { ascii = "yes" },
      { keys = "x" }, { keys = { new = 1 } }, { keys = { new = "" } },
      { keys = { bogus = "b" } },
    }
    for i, opts in ipairs(bad) do
      local cfg, err = config.merge(opts)
      eq(nil, cfg, "case " .. i)
      truthy(type(err) == "table" and err.key and err.code, "case " .. i)
      truthy(err.key:match("^error%."), "case " .. i)
    end
    local cfg, err = config.merge("nope")
    eq(nil, cfg)
    truthy(err.key)
  end)
end)

describe("shiba.setup", function()
  it("đăng ký phím toàn cục chỉ dạng <leader>S…", function()
    reset()
    local added = new_maps(function() shiba.setup({}) end)
    local n = 0
    for lhsraw, km in pairs(added) do
      n = n + 1
      truthy(vim.startswith(lhsraw, term("<leader>S")), "phím ngoài tiền tố: " .. vim.inspect(km.lhs))
      eq("n", km.mode)
    end
    eq(9, n)
    truthy(added[term("<leader>Sn")])
    truthy(added[term("<leader>Sq")])
    truthy(added[term("<leader>Sc")])
  end)

  it("không có phím đơn toàn cục", function()
    reset()
    local added = new_maps(function() shiba.setup({}) end)
    for lhsraw in pairs(added) do
      truthy(#lhsraw > 1, "phím đơn toàn cục: " .. lhsraw)
    end
  end)

  it("ghi đè một phím", function()
    reset()
    local added = new_maps(function() shiba.setup({ keys = { new = "N" } }) end)
    truthy(added[term("<leader>SN")])
    falsy(added[term("<leader>Sn")])
    truthy(added[term("<leader>Sw")])
  end)

  it("tiền tố khác", function()
    reset()
    local added = new_maps(function() shiba.setup({ leader_prefix = "<leader>X" }) end)
    local n = 0
    for lhsraw in pairs(added) do
      n = n + 1
      truthy(vim.startswith(lhsraw, term("<leader>X")), lhsraw)
    end
    eq(9, n)
  end)

  it("gọi lại setup thay phím cũ", function()
    reset()
    shiba.setup({})
    local added = new_maps(function() shiba.setup({ leader_prefix = "<leader>X" }) end)
    truthy(added[term("<leader>Xn")])
    falsy(all_maps()["n\0" .. term("<leader>Sn")])
  end)

  it("kiểu sai trả lỗi, không ném, không đăng ký phím", function()
    reset()
    local orig = vim.notify
    vim.notify = function() end
    local res, err
    local added = new_maps(function()
      local ok, a, b = pcall(shiba.setup, { timeout_ms = "x" })
      truthy(ok, "setup ném lỗi thô")
      res, err = a, b
    end)
    vim.notify = orig
    eq(nil, res)
    truthy(err and err.key and err.key:match("^error%."))
    eq(0, vim.tbl_count(added))
  end)

  it("áp locale cho i18n", function()
    reset()
    shiba.setup({ locale = "vi" })
    eq("vi", i18n.get_locale())
    shiba.setup({ locale = "en" })
    eq("en", i18n.get_locale())
    eq("en", config.get().locale)
  end)

  it("config.get trả cấu hình đã gộp", function()
    reset()
    shiba.setup({ provider = "other", timeout_ms = 5 })
    eq("other", config.get().provider)
    eq(5, config.get().timeout_ms)
  end)
end)

describe("keymaps.buffer_local", function()
  it("đặt phím đơn buffer-local trong buffer nomodifiable", function()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].modifiable = false
    local hit = 0
    local added = new_maps(function()
      local ok, err = keymaps.buffer_local(buf, {
        a = function() hit = hit + 1 end,
        q = { function() end, desc = "đóng" },
      })
      truthy(ok, vim.inspect(err))
    end)
    eq(0, vim.tbl_count(added), "không được có phím toàn cục")
    local bm = {}
    for _, km in ipairs(vim.api.nvim_buf_get_keymap(buf, "n")) do bm[km.lhs] = km end
    truthy(bm.a and bm.q)
    eq("đóng", bm.q.desc)
    bm.a.callback()
    eq(1, hit)
  end)

  it("từ chối buffer còn modifiable", function()
    local buf = vim.api.nvim_create_buf(false, true)
    local ok, err = keymaps.buffer_local(buf, { a = function() end })
    eq(nil, ok)
    truthy(err.key)
    eq(0, #vim.api.nvim_buf_get_keymap(buf, "n"))
  end)
end)

describe("notify", function()
  it("bọc vim.notify dùng khoá i18n", function()
    local orig = vim.notify
    local got
    vim.notify = function(msg, level, o) got = { msg, level, o } end
    i18n.set_locale("en")
    notify.notify("error.provider.missing", vim.log.levels.WARN, "claude")
    vim.notify = orig
    eq("Provider not found: claude", got[1])
    eq(vim.log.levels.WARN, got[2])
  end)

  it("notify.error hiển thị lỗi {code,key,detail}", function()
    local orig = vim.notify
    local got
    vim.notify = function(msg, level) got = { msg, level } end
    i18n.set_locale("en")
    notify.error({ code = "x", key = "error.provider.missing", detail = "claude" })
    vim.notify = orig
    eq("Provider not found: claude", got[1])
    eq(vim.log.levels.ERROR, got[2])
  end)
end)

describe("plugin/shiba.lua", function()
  it("tải lười: có lệnh :Shiba, không chạy setup", function()
    reset()
    local saved = package.loaded["shiba"]
    package.loaded["shiba"] = nil
    vim.g.loaded_shiba = nil
    local added = new_maps(function()
      vim.cmd("runtime plugin/shiba.lua")
    end)
    eq(0, vim.tbl_count(added))
    eq(2, vim.fn.exists(":Shiba"))
    eq(nil, package.loaded["shiba"], "plugin/ không được require shiba khi nạp")
    truthy(pcall(vim.cmd, "Shiba"))
    package.loaded["shiba"] = saved
  end)
end)
