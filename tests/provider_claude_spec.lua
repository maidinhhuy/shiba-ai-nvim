local claude = require("shiba.providers.claude")

local function fixture_lines()
  local out = {}
  for l in io.lines("tests/fixtures/stream-S1.jsonl") do out[#out + 1] = l end
  return out
end

describe("providers.claude.build_cmd", function()
  it("đúng thứ tự cờ", function()
    eq({ "claude", "-p", "hi", "--tools", "", "--setting-sources", "", "--strict-mcp-config",
      "--no-session-persistence", "--output-format", "stream-json", "--verbose",
      "--include-partial-messages" }, claude.build_cmd("hi"))
  end)
  it("prompt là một phần tử dù có khoảng trắng, xuống dòng, nháy", function()
    local p = "a b\n\"c\" 'd' $x"
    local cmd = claude.build_cmd(p)
    eq(p, cmd[3])
    eq(13, #cmd)
  end)
end)

describe("providers.claude.parse_stream_line", function()
  it("fixture S1: ghép text và một done", function()
    local text, dones = {}, {}
    for _, l in ipairs(fixture_lines()) do
      local ev = claude.parse_stream_line(l)
      if ev and ev.type == "text" then text[#text + 1] = ev.text end
      if ev and ev.type == "done" then dones[#dones + 1] = ev end
    end
    local s = table.concat(text)
    eq("```diff path=a.txt", s:sub(1, 18))
    truthy(s:find("```new-file path=notes.txt", 1, true))
    eq(1, #dones)
    eq(true, dones[1].ok)
    eq("completed", dones[1].reason)
  end)

  it("nil cho dòng rỗng, JSON hỏng", function()
    eq(nil, claude.parse_stream_line(""))
    eq(nil, claude.parse_stream_line("   "))
    eq(nil, claude.parse_stream_line("{not json"))
    eq(nil, claude.parse_stream_line("123"))
  end)

  it("nil cho thinking, signature, assistant, system/init", function()
    local function delta(d)
      return vim.json.encode({ type = "stream_event",
        event = { type = "content_block_delta", index = 0, delta = d } })
    end
    eq(nil, claude.parse_stream_line(delta({ type = "thinking_delta", thinking = "x" })))
    eq(nil, claude.parse_stream_line(delta({ type = "signature_delta", signature = "x" })))
    eq(nil, claude.parse_stream_line('{"type":"assistant","message":{}}'))
    eq(nil, claude.parse_stream_line('{"type":"system","subtype":"init"}'))
  end)

  it("result lỗi", function()
    local ev = claude.parse_stream_line(vim.json.encode({
      type = "result", subtype = "error", is_error = true, result = "Not logged in" }))
    eq("done", ev.type)
    eq(false, ev.ok)
    eq("Not logged in", ev.error)
    ev = claude.parse_stream_line('{"type":"result","is_error":true}')
    eq(false, ev.ok)
    truthy(type(ev.error) == "string" and ev.error ~= "")
  end)

  it("rate_limit_event", function()
    eq(nil, claude.parse_stream_line(
      '{"type":"rate_limit_event","rate_limit_info":{"status":"allowed","resetsAt":1}}'))
    eq({ type = "rate_limit", status = "rejected", resets_at = 1797651000 },
      claude.parse_stream_line(
        '{"type":"rate_limit_event","rate_limit_info":{"status":"rejected","resetsAt":1797651000}}'))
  end)
end)
