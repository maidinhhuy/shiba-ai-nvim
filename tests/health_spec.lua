local health = require("shiba.health")
local proc = require("shiba.proc")

-- Backend giả cho proc thật (đủ phụ thuộc).
local function with_backend(script, fn)
  proc.set_backend(proc.fake_backend(script))
  local ok, err = pcall(fn)
  proc.set_backend(nil)
  assert(ok, err)
end

-- Proc giả: lệnh không tồn tại / chạy ra mã lỗi.
local missing = { run = function() return nil, { code = "spawn" } end }
local failing = {
  run = function(_, _, cb)
    vim.schedule(function() cb({ code = 1, signal = 0, stderr = "" }) end)
    return { kill = function() end }
  end,
}

describe("health", function()
  it("nvim >= 0.10", function()
    eq("ok", health.check_nvim().level)
  end)

  it("claude đủ", function()
    with_backend({ stdout_lines = { "1.0.0" } }, function()
      local r = health.check_claude(proc)
      eq("ok", r.level)
      truthy(r.msg:find("1.0.0", 1, true))
    end)
  end)

  it("claude thiếu", function()
    local r = health.check_claude(missing)
    eq("error", r.level)
    truthy(r.advice)
    truthy(r.msg:find("claude", 1, true))
    eq("error", health.check_claude(failing).level)
  end)

  it("mockup-studio đủ/thiếu", function()
    with_backend({ stdout_lines = { "usage" } }, function()
      eq("ok", health.check_studio(proc).level)
    end)
    local r = health.check_studio(missing)
    eq("error", r.level)
    truthy(r.advice)
  end)

  it("git đủ/thiếu", function()
    with_backend({ stdout_lines = { "git version 2" } }, function()
      eq("ok", health.check_git(proc).level)
    end)
    eq("error", health.check_git(missing).level)
  end)

  it("docs được theo dõi / chưa", function()
    with_backend({ stdout_lines = { "docs/PRD.md" } }, function()
      eq("ok", health.check_docs(proc, ".").level)
    end)
    with_backend({ stdout_lines = {} }, function()
      local r = health.check_docs(proc, ".")
      eq("warn", r.level)
      truthy(r.advice)
    end)
  end)

  it(".shiba ghi được / không", function()
    local d = vim.fn.tempname()
    vim.fn.mkdir(d .. "/.shiba", "p")
    eq("ok", health.check_shiba_dir(d).level)
    vim.fn.mkdir(d .. "/ro/.shiba", "p")
    vim.uv.fs_chmod(d .. "/ro/.shiba", 292) -- 0444
    if vim.uv.getuid() ~= 0 then eq("error", health.check_shiba_dir(d .. "/ro").level) end
    vim.uv.fs_chmod(d .. "/ro/.shiba", 493)
    vim.fn.delete(d, "rf")
  end)
end)
