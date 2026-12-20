-- Điều phối một lượt chat với provider (hiện chỉ claude). Mọi tiến trình qua proc.run.
local claude = require("shiba.providers.claude")
local config = require("shiba.config")
local proc = require("shiba.proc")

local M = {}

local function default_exec_check(name)
  return vim.fn.executable(name) == 1
end

local function now_ms()
  return vim.uv.hrtime() / 1e6
end

-- run_turn(prompt, opts, h) -> handle|nil, err
function M.run_turn(prompt, opts, h)
  opts = opts or {}
  h = h or {}
  local cfg = config.get() or config.defaults
  local check = opts.executable_check or default_exec_check
  if not check("claude") then
    return nil, { code = "provider.missing", key = "error.provider.missing", detail = "claude" }
  end

  local timeout_ms = opts.timeout_ms or cfg.timeout_ms
  local started = now_ms()
  local parts = {}
  local killed, finished = false, false
  local done_ev, rate_ev

  local function on_line(line)
    if killed then return end
    local ev = claude.parse_stream_line(line)
    if not ev then return end
    if h.on_event then h.on_event(ev) end
    if ev.type == "text" then
      parts[#parts + 1] = ev.text
      if h.on_text then h.on_text(ev.text) end
    elseif ev.type == "done" then
      done_ev = ev
    elseif ev.type == "rate_limit" then
      rate_ev = ev
    end
  end

  local function finish(r)
    if finished then return end
    local status, err
    local duration = (done_ev and done_ev.duration_ms) or (now_ms() - started)
    if killed then
      status = "stopped"
    elseif r.code == 124 then
      status = "timeout"
    elseif rate_ev then
      status, err = "error", "rate_limit: " .. tostring(rate_ev.status)
    elseif done_ev then
      if done_ev.ok then
        status = "ok"
      else
        status, err = "error", done_ev.error or "error"
      end
    elseif r.code ~= 0 then
      status = "error"
      err = (r.stderr and r.stderr ~= "") and r.stderr or ("exit code " .. tostring(r.code))
    else
      status, err = "error", "no result"
    end
    finished = true
    if h.on_done then
      h.on_done({ status = status, text = table.concat(parts), error = err, duration_ms = duration })
    end
  end

  local handle, perr = proc.run(claude.build_cmd(prompt), {
    cwd = opts.cwd,
    timeout = timeout_ms,
    on_stdout = on_line,
  }, finish)
  if not handle then return nil, perr end
  return {
    kill = function()
      if finished then return end
      killed = true
      handle.kill()
    end,
  }
end

return M
