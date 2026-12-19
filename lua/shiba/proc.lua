-- Bọc vim.system: mọi tiến trình của plugin đi qua proc.run().
-- Không dùng :wait() ở đây; callback luôn qua vim.schedule.
local M = {}

-- Backend: function(cmd, o) -> handle|nil, err
--   o = {cwd, stdin, timeout, on_chunk(data), on_exit({code, signal, stderr})}
--   handle = {kill = function() end}
-- on_chunk/on_exit có thể được gọi từ luồng bất kỳ; proc.run tự schedule.
local function real_backend(cmd, o)
  local ok, obj = pcall(vim.system, cmd, {
    cwd = o.cwd,
    stdin = o.stdin,
    timeout = o.timeout, -- hết hạn: vim.system kill và trả code 124
    text = true,
    stdout = function(_, data)
      if data then o.on_chunk(data) end
    end,
  }, function(res)
    o.on_exit({ code = res.code, signal = res.signal, stderr = res.stderr or "" })
  end)
  if not ok then return nil, tostring(obj) end
  return { kill = function() pcall(obj.kill, obj, 15) end }
end

local backend = real_backend

function M.set_backend(b)
  backend = b or real_backend
end

-- Backend giả phát lại kịch bản {stdout_lines, stderr, code}.
function M.fake_backend(script)
  script = script or {}
  return function(_, o)
    local killed, finished = false, false
    local handle = {
      kill = function()
        if not finished then killed = true end
      end,
    }
    vim.schedule(function()
      if not killed then
        for _, line in ipairs(script.stdout_lines or {}) do
          o.on_chunk(line .. "\n")
        end
      end
      finished = true
      if killed then
        o.on_exit({ code = 143, signal = 15, stderr = "" })
      else
        o.on_exit({ code = script.code or 0, signal = 0, stderr = script.stderr or "" })
      end
    end)
    return handle
  end
end

function M.run(cmd, opts, on_done)
  opts = opts or {}
  if type(cmd) ~= "table" or #cmd == 0 then
    return nil, { code = "spawn", key = "error.proc.spawn", detail = "empty command" }
  end

  local buf = ""
  local done = false
  local function emit(line)
    if opts.on_stdout then opts.on_stdout(line) end
  end
  local function feed(data)
    buf = buf .. data
    while true do
      local i = buf:find("\n", 1, true)
      if not i then break end
      emit(buf:sub(1, i - 1))
      buf = buf:sub(i + 1)
    end
  end

  local handle, err = backend(cmd, {
    cwd = opts.cwd,
    stdin = opts.stdin,
    timeout = opts.timeout,
    on_chunk = function(data)
      vim.schedule(function()
        if not done then feed(data) end
      end)
    end,
    on_exit = function(res)
      vim.schedule(function()
        if done then return end
        if buf ~= "" then
          emit(buf)
          buf = ""
        end
        done = true
        if on_done then
          on_done({ code = res.code, signal = res.signal, stderr = res.stderr or "" })
        end
      end)
    end,
  })
  if not handle then
    return nil, { code = "spawn", key = "error.proc.spawn", detail = err }
  end
  return handle
end

return M
