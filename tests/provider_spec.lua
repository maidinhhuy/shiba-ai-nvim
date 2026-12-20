local proc = require("shiba.proc")
local providers = require("shiba.providers")

local function fixture_lines()
  local out = {}
  for l in io.lines("tests/fixtures/stream-S1.jsonl") do out[#out + 1] = l end
  return out
end

local present = function() return true end

-- Chạy một lượt với backend giả; trả về {chunks, dones, handle}.
local function turn(script, opts, on_text_hook)
  proc.set_backend(proc.fake_backend(script))
  local r = { chunks = {}, dones = {} }
  opts = opts or {}
  opts.executable_check = present
  local h, err = providers.run_turn("hi", opts, {
    on_text = function(c)
      r.chunks[#r.chunks + 1] = c
      if on_text_hook then on_text_hook(r, c) end
    end,
    on_done = function(res) r.dones[#r.dones + 1] = res end,
  })
  r.handle, r.err = h, err
  if h then vim.wait(3000, function() return #r.dones > 0 end, 10) end
  vim.wait(50)
  proc.set_backend(nil)
  return r
end

describe("providers.run_turn", function()
  it("S1: text theo thứ tự, một on_done ok", function()
    local r = turn({ stdout_lines = fixture_lines(), code = 0 })
    eq(1, #r.dones)
    local res = r.dones[1]
    eq("ok", res.status)
    truthy(#r.chunks > 0)
    eq(table.concat(r.chunks), res.text)
    truthy(res.text ~= "")
    eq("number", type(res.duration_ms))
  end)

  it("result is_error=true -> error", function()
    local line = vim.json.encode({ type = "result", is_error = true, result = "boom", duration_ms = 5 })
    local r = turn({ stdout_lines = { line }, code = 1 })
    eq(1, #r.dones)
    eq("error", r.dones[1].status)
    truthy(r.dones[1].error:find("boom", 1, true))
  end)

  it("rate_limit bị từ chối -> error nêu nguyên nhân", function()
    local line = vim.json.encode({ type = "rate_limit_event", rate_limit_info = { status = "rejected" } })
    local r = turn({ stdout_lines = { line }, code = 1 })
    eq(1, #r.dones)
    eq("error", r.dones[1].status)
    truthy(r.dones[1].error:find("rejected", 1, true))
  end)

  it("thoát != 0 không có result -> error kèm stderr", function()
    local r = turn({ stdout_lines = {}, stderr = "bad things", code = 2 })
    eq(1, #r.dones)
    eq("error", r.dones[1].status)
    truthy(r.dones[1].error:find("bad things", 1, true))
  end)

  it("kill giữa chừng -> stopped, giữ text đã nhận", function()
    local r = turn({ stdout_lines = fixture_lines(), code = 0 }, nil, function(rr)
      if #rr.chunks == 1 then rr.handle.kill() end
    end)
    eq(1, #r.dones)
    eq("stopped", r.dones[1].status)
    eq(table.concat(r.chunks), r.dones[1].text)
    truthy(#r.chunks >= 1)
  end)

  it("kill ngay -> stopped, text rỗng", function()
    proc.set_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }))
    local dones = {}
    local h = providers.run_turn("hi", { executable_check = present }, {
      on_text = function() end,
      on_done = function(res) dones[#dones + 1] = res end,
    })
    h.kill()
    vim.wait(3000, function() return #dones > 0 end, 10)
    vim.wait(50)
    proc.set_backend(nil)
    eq(1, #dones)
    eq("stopped", dones[1].status)
    eq("", dones[1].text)
  end)

  it("mã 124 -> timeout", function()
    local r = turn({ stdout_lines = {}, code = 124 })
    eq(1, #r.dones)
    eq("timeout", r.dones[1].status)
  end)

  it("thiếu claude -> (nil, err) và không gọi on_done", function()
    local called = false
    local h, err = providers.run_turn("hi", { executable_check = function() return false end }, {
      on_text = function() end,
      on_done = function() called = true end,
    })
    eq(nil, h)
    eq("provider.missing", err.code)
    eq("error.provider.missing", err.key)
    eq("claude", err.detail)
    vim.wait(50)
    falsy(called)
  end)

  it("stdin không treo khi không truyền stdin", function()
    proc.set_backend(nil)
    local res
    local lines = {}
    local t0 = vim.uv.hrtime()
    proc.run({ "sh", "-c", "cat; echo done" }, { on_stdout = function(l) lines[#lines + 1] = l end },
      function(r) res = r end)
    truthy(vim.wait(2000, function() return res ~= nil end, 10), "stdin treo")
    truthy((vim.uv.hrtime() - t0) / 1e6 < 2000)
    eq({ "done" }, lines)
  end)
end)
