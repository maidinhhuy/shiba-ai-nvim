-- Provider Claude CLI: dựng lệnh và phân tích stream-json. Thuần (không vim.api/vim.system).
local M = {}

function M.build_cmd(prompt)
  return {
    "claude", "-p", prompt,
    "--tools", "",
    "--setting-sources", "",
    "--strict-mcp-config",
    "--no-session-persistence",
    "--output-format", "stream-json",
    "--verbose",
    "--include-partial-messages",
  }
end

local function str(v)
  if type(v) == "string" then return v end
  return nil
end

local function num(v)
  if type(v) == "number" then return v end
  return nil
end

function M.parse_stream_line(line)
  if type(line) ~= "string" or line:match("^%s*$") then return nil end
  local ok, obj = pcall(vim.json.decode, line)
  if not ok or type(obj) ~= "table" then return nil end
  local t = obj.type

  if t == "stream_event" then
    local ev = obj.event
    if type(ev) ~= "table" or ev.type ~= "content_block_delta" then return nil end
    local d = ev.delta
    if type(d) == "table" and d.type == "text_delta" and type(d.text) == "string" then
      return { type = "text", text = d.text }
    end
    return nil
  end

  if t == "result" then
    local is_err = obj.is_error == true
    local ev = {
      type = "done",
      ok = not is_err,
      reason = str(obj.terminal_reason),
      duration_ms = num(obj.duration_ms),
      cost_usd = num(obj.total_cost_usd),
    }
    if is_err then
      local msg = str(obj.result)
      if not msg or msg == "" then msg = str(obj.subtype) end
      if not msg or msg == "" then msg = "error" end
      ev.error = msg
    end
    return ev
  end

  if t == "rate_limit_event" then
    local info = obj.rate_limit_info
    if type(info) ~= "table" then return nil end
    local status = str(info.status)
    if not status or status == "allowed" then return nil end
    return { type = "rate_limit", status = status, resets_at = num(info.resetsAt) }
  end

  return nil
end

return M
