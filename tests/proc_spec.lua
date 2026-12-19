local proc = require("shiba.proc")

local function run(cmd, opts)
  local r = { lines = {} }
  opts = opts or {}
  opts.on_stdout = function(l) r.lines[#r.lines + 1] = l end
  local h, err = proc.run(cmd, opts, function(res) r.res = res end)
  r.handle, r.err = h, err
  if h then
    truthy(vim.wait(5000, function() return r.res ~= nil end, 10), "timeout chờ on_done")
  end
  return r
end

describe("proc", function()
  it("echo thật", function()
    proc.set_backend(nil)
    local r = run({ "echo", "hello" })
    eq(0, r.res.code)
    eq({ "hello" }, r.lines)
  end)

  it("stdin và stderr", function()
    proc.set_backend(nil)
    local r = run({ "sh", "-c", "cat; echo oops >&2" }, { stdin = "a\nb\n" })
    eq({ "a", "b" }, r.lines)
    truthy(r.res.stderr:find("oops", 1, true))
  end)

  it("timeout trả 124", function()
    proc.set_backend(nil)
    local r = run({ "sleep", "5" }, { timeout = 100 })
    eq(124, r.res.code)
  end)

  it("kill dừng tiến trình", function()
    proc.set_backend(nil)
    local r = {}
    local h = proc.run({ "sleep", "5" }, {}, function(res) r.res = res end)
    h.kill()
    truthy(vim.wait(3000, function() return r.res ~= nil end, 10))
    truthy(r.res.code ~= 0 or r.res.signal ~= 0)
  end)

  it("đệm dòng dở và flush khi kết thúc", function()
    proc.set_backend(nil)
    local r = run({ "sh", "-c", "printf 'a\\nb'; sleep 0.2; printf 'c\\nd'" })
    eq({ "a", "bc", "d" }, r.lines)
  end)

  it("backend giả", function()
    proc.set_backend(proc.fake_backend({ stdout_lines = { "x", "y" }, stderr = "e", code = 3 }))
    local r = run({ "anything" })
    proc.set_backend(nil)
    eq({ "x", "y" }, r.lines)
    eq(3, r.res.code)
    eq("e", r.res.stderr)
  end)

  it("backend giả: kill", function()
    proc.set_backend(proc.fake_backend({ stdout_lines = { "x" } }))
    local r = {}
    local h = proc.run({ "x" }, { on_stdout = function(l) r.l = l end }, function(res) r.res = res end)
    h.kill()
    truthy(vim.wait(1000, function() return r.res ~= nil end, 10))
    proc.set_backend(nil)
    eq(nil, r.l)
    eq(15, r.res.signal)
  end)

  it("lỗi spawn trả (nil, err), không ném", function()
    proc.set_backend(nil)
    local h, err = proc.run({ "shiba-no-such-binary-xyz" }, {}, function() end)
    eq(nil, h)
    eq("spawn", err.code)
    eq("error.proc.spawn", err.key)
    truthy(err.detail)
  end)

  it("callback chạy qua vim.schedule, không đồng bộ", function()
    proc.set_backend(proc.fake_backend({ code = 0 }))
    local called = false
    proc.run({ "x" }, {}, function() called = true end)
    falsy(called)
    truthy(vim.wait(1000, function() return called end, 10))
    proc.set_backend(nil)
  end)
end)
