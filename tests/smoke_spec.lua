local function run_specs(body)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile(vim.split(body, "\n"), dir .. "/x_spec.lua")
  local res = vim.system({ "nvim", "--headless", "-u", "tests/minimal_init.lua", "-l", "tests/run.lua", dir },
    { text = true }):wait()
  vim.fn.delete(dir, "rf")
  return res
end

describe("smoke", function()
  it("assertions cơ bản", function()
    eq({ 1, 2 }, { 1, 2 })
    truthy(1)
    falsy(nil)
    raises(function() error("boom") end, "boom")
  end)

  it("repo nằm trong runtimepath", function()
    truthy(#vim.api.nvim_get_runtime_file("lua/shiba", false) > 0)
  end)
end)

describe("runner", function()
  it("thoát 0 khi spec xanh", function()
    eq(0, run_specs('it("a", function() eq(1, 1) end)').code)
  end)

  it("thoát khác 0 khi có test đỏ", function()
    truthy(run_specs('it("a", function() eq(1, 2) end)').code ~= 0)
  end)

  it("thoát khác 0 khi spec lỗi cú pháp", function()
    truthy(run_specs("this is not lua (").code ~= 0)
  end)
end)
