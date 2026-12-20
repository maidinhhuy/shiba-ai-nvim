local P = require("shiba.proposal.parser")

local DIFF = "```diff path=lua/a.lua\n--- a/lua/a.lua\n+++ b/lua/a.lua\n@@ -1,2 +1,2 @@\n ctx\n-old\n+new\n+more\n```"
local NEW = "```new-file path=docs/x.md\nl1\nl2\nl3\n```"

describe("proposal.parser", function()
  it("một diff + một new-file", function()
    local r, e = P.parse("Mở đầu\n" .. DIFF .. "\ngiữa\n" .. NEW .. "\nkết")
    falsy(e)
    eq(2, #r.blocks)
    eq("diff", r.blocks[1].kind)
    eq("lua/a.lua", r.blocks[1].path)
    eq(2, r.blocks[1].added)
    eq(1, r.blocks[1].removed)
    eq("new-file", r.blocks[2].kind)
    eq(3, r.blocks[2].added)
    eq(0, r.blocks[2].removed)
    eq("l1\nl2\nl3", r.blocks[2].body)
    eq("Mở đầu\ngiữa\nkết", r.prose)
    eq({ files = 2, added = 5, removed = 1 }, P.summarize(r.blocks))
  end)

  it("không có khối", function()
    local t = "chỉ văn bản\nhai dòng\n"
    eq({ blocks = {}, prose = t }, P.parse(t))
  end)

  it("khối lua nằm trong prose", function()
    local t = "x\n```lua\nprint(1)\n```\ny"
    local r = P.parse(t)
    eq(0, #r.blocks)
    eq(t, r.prose)
  end)

  it("khối đề xuất lồng trong khối code thường bị bỏ qua", function()
    local r = P.parse("```md\n```diff path=a\n```\nsau")
    eq(0, #r.blocks)
  end)

  it("diff không đóng", function()
    local r, e = P.parse("a\n```diff path=a.lua\n+x\n")
    eq(nil, r)
    eq({ code = "proposal.unclosed", key = "proposal.err.unclosed" }, e)
  end)

  it("không đóng: không trả khối nào dù có khối trước đó", function()
    local r, e = P.parse(NEW .. "\n```diff path=b\n+x")
    eq(nil, r)
    eq("proposal.unclosed", e.code)
  end)

  it("diff/new-file thiếu path", function()
    local _, e = P.parse("```diff\n+x\n```")
    eq({ code = "proposal.bad_block", key = "proposal.err.bad_block" }, e)
    local _, e2 = P.parse("```new-file\nx\n```")
    eq("proposal.bad_block", e2.code)
    local _, e3 = P.parse("```diff path=\n+x\n```")
    eq("proposal.bad_block", e3.code)
  end)

  it("mockup-op", function()
    local r = P.parse("```mockup-op\nadd screen\n```")
    eq("mockup-op", r.blocks[1].kind)
    eq(nil, r.blocks[1].path)
    eq("add screen", r.blocks[1].body)
    eq({ files = 0, added = 0, removed = 0 }, P.summarize(r.blocks))
  end)

  it("hai khối cùng path tính một file", function()
    local r = P.parse(DIFF .. "\n" .. DIFF)
    eq({ files = 1, added = 4, removed = 2 }, P.summarize(r.blocks))
  end)

  it("bỏ qua +++ --- @@ và dòng ngữ cảnh", function()
    local r = P.parse("```diff path=a\n--- a\n+++ b\n@@ -1 +1 @@\n ctx\n+ a\n- b\n```")
    eq(1, r.blocks[1].added)
    eq(1, r.blocks[1].removed)
  end)

  it("rào 4 dấu hoặc rào thụt đầu dòng không đóng khối", function()
    local r = P.parse("```new-file path=a.md\n````\n  ```\nx\n```")
    eq(1, #r.blocks)
    eq("````\n  ```\nx", r.blocks[1].body)
    eq(3, r.blocks[1].added)
  end)

  it("rào mở thụt đầu dòng không phải khối", function()
    local r = P.parse("  ```diff path=a\n+x\n  ```")
    eq(0, #r.blocks)
  end)

  it("\\r\\n", function()
    local r = P.parse("a\r\n```diff path=a.lua\r\n+x\r\n-y\r\n```\r\nb")
    eq(1, #r.blocks)
    eq("a.lua", r.blocks[1].path)
    eq("+x\n-y", r.blocks[1].body)
    eq(1, r.blocks[1].added)
    eq(1, r.blocks[1].removed)
    eq("a\nb", r.prose)
  end)

  it("path cắt khoảng trắng cuối", function()
    local r = P.parse("```diff path=a b.lua  \t\n+x\n```")
    eq("a b.lua", r.blocks[1].path)
  end)

  it("văn bản ≥ 1 MB chạy < 1 giây", function()
    local big = string.rep("dòng văn bản bình thường\n", 20000) .. DIFF .. "\n" ..
      "```new-file path=big\n" .. string.rep("hàng dữ liệu dài\n", 60000) .. "```\n"
    truthy(#big >= 1024 * 1024)
    local t0 = vim.uv.hrtime()
    local r = P.parse(big)
    local ms = (vim.uv.hrtime() - t0) / 1e6
    eq(2, #r.blocks)
    eq(60000, r.blocks[2].added)
    truthy(ms < 1000, "quá chậm: " .. ms .. "ms")
  end)
end)
