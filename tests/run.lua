-- Test runner tự viết. Dùng: nvim --headless -u tests/minimal_init.lua -l tests/run.lua [thư_mục_spec]
local dir = arg and arg[1] or "tests"
local passed, failed = 0, 0
local failures = {}
local prefix = {}

local function fail(name, err)
  failed = failed + 1
  failures[#failures + 1] = name .. "\n    " .. tostring(err)
  io.stdout:write("  FAIL " .. name .. "\n")
end

function describe(name, fn)
  prefix[#prefix + 1] = name
  local ok, err = pcall(fn)
  if not ok then fail(table.concat(prefix, " > ") .. " (describe)", err) end
  prefix[#prefix] = nil
end

function it(name, fn)
  local full = table.concat(prefix, " > ") .. (#prefix > 0 and " > " or "") .. name
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    io.stdout:write("  ok   " .. full .. "\n")
  else
    fail(full, err)
  end
end

function eq(expected, actual, msg)
  if not vim.deep_equal(expected, actual) then
    error(string.format("%sexpected %s, got %s", msg and (msg .. ": ") or "",
      vim.inspect(expected), vim.inspect(actual)), 2)
  end
end

function truthy(v, msg)
  if not v then error(msg or ("expected truthy, got " .. vim.inspect(v)), 2) end
end

function falsy(v, msg)
  if v then error(msg or ("expected falsy, got " .. vim.inspect(v)), 2) end
end

-- raises(fn, pattern?): fn phải ném lỗi (khớp pattern nếu có, tìm văn bản thuần).
function raises(fn, pattern)
  local ok, err = pcall(fn)
  if ok then error("expected error, but none raised", 2) end
  if pattern and not tostring(err):find(pattern, 1, true) then
    error(string.format("error %q does not match %q", tostring(err), pattern), 2)
  end
end

local files = vim.fn.glob(dir .. "/*_spec.lua", false, true)
table.sort(files)
for _, f in ipairs(files) do
  io.stdout:write(f .. "\n")
  local chunk, err = loadfile(f)
  if not chunk then
    fail(f .. " (load)", err)
  else
    local ok, e = pcall(chunk)
    if not ok then fail(f .. " (run)", e) end
  end
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
for _, m in ipairs(failures) do io.stdout:write("FAILED: " .. m .. "\n") end
os.exit(failed == 0 and 0 or 1)
