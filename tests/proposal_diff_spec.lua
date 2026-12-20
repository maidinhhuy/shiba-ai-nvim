local D = require("shiba.proposal.diff")

local function ok_parse(body)
  local h, e = D.parse(body)
  truthy(h, "parse lỗi: " .. vim.inspect(e))
  return h
end

local function H(lines, extra)
  local ls = {}
  for _, s in ipairs(lines) do ls[#ls + 1] = { op = s:sub(1, 1), text = s:sub(2) } end
  return vim.tbl_extend("force", { header = "@@", old_start = 1, lines = ls }, extra or {})
end

describe("proposal.diff.parse", function()
  it("một hunk", function()
    local h = ok_parse("@@ -1,2 +1,2 @@\n a\n-b\n+c\n")
    eq(1, #h)
    eq("@@ -1,2 +1,2 @@", h[1].header)
    eq(1, h[1].old_start)
    eq({ { op = " ", text = "a" }, { op = "-", text = "b" }, { op = "+", text = "c" } }, h[1].lines)
    eq(1, h[1].added)
    eq(1, h[1].removed)
    eq(false, h[1].no_eol_old)
    eq(false, h[1].no_eol_new)
  end)

  it("nhiều hunk", function()
    local h = ok_parse("@@ -1 +1 @@\n-a\n+b\n@@ -10,1 +10,2 @@\n x\n+y\n")
    eq(2, #h)
    eq(10, h[2].old_start)
    eq(1, h[2].added)
    eq(0, h[2].removed)
  end)

  it("số đếm sai vẫn đúng; header không có số đếm", function()
    local h = ok_parse("@@ -1,99 +1,1 @@\n a\n+b\n")
    eq(1, h[1].added)
    eq(2, #h[1].lines)
    h = ok_parse("@@ -1 +1 @@\n-a\n+b")
    eq(1, h[1].removed)
  end)

  it("có/không ---/+++", function()
    local h = ok_parse("--- a/x\n+++ b/x\n@@ -1 +1 @@\n-a\n+b\n")
    eq(1, #h)
    eq(2, #h[1].lines)
    eq(1, #ok_parse("@@ -1 +1 @@\n-a\n+b\n"))
  end)

  it("No newline at end of file", function()
    local h = ok_parse("@@ -1 +1 @@\n-a\n\\ No newline at end of file\n+b\n")
    eq(true, h[1].no_eol_old)
    eq(false, h[1].no_eol_new)
    h = ok_parse("@@ -1 +1 @@\n-a\n+b\n\\ No newline at end of file\n")
    eq(false, h[1].no_eol_old)
    eq(true, h[1].no_eol_new)
    eq(2, #h[1].lines)
  end)

  it("CRLF", function()
    local h = ok_parse("@@ -1 +1 @@\r\n-a\r\n+b\r\n")
    eq({ { op = "-", text = "a" }, { op = "+", text = "b" } }, h[1].lines)
  end)

  it("dòng rỗng giữa hunk là ngữ cảnh rỗng", function()
    local h = ok_parse("@@ -1,3 +1,3 @@\n a\n\n-b\n+c\n")
    eq({ op = " ", text = "" }, h[1].lines[2])
    eq(4, #h[1].lines)
  end)

  it("rỗng / không có @@ → diff.empty", function()
    for _, b in ipairs({ "", "\n", "chỉ là văn bản", "--- a/x\n+++ b/x\n" }) do
      local h, e = D.parse(b)
      eq(nil, h)
      eq("diff.empty", e.code)
      eq("diff.empty", e.key)
    end
  end)

  it("dòng lạ → bad_diff kèm số dòng", function()
    local h, e = D.parse("@@ -1 +1 @@\n a\nxyz\n+b\n")
    eq(nil, h)
    eq("diff.bad", e.code)
    eq("diff.err.bad_diff", e.key)
    eq(3, e.detail)
  end)
end)

describe("proposal.diff.apply_hunk", function()
  it("thay một dòng", function()
    local f = { "a", "b", "c" }
    local out, pos = D.apply_hunk(f, H({ " a", "-b", "+B", " c" }), 1)
    eq({ "a", "B", "c" }, out)
    eq(1, pos)
  end)

  it("xoá", function()
    eq({ "a", "c" }, (D.apply_hunk({ "a", "b", "c" }, H({ " a", "-b", " c" }), 1)))
  end)

  it("chèn giữa có ngữ cảnh", function()
    eq({ "a", "x", "b" }, (D.apply_hunk({ "a", "b" }, H({ " a", "+x", " b" }), 1)))
  end)

  it("số dòng khai báo sai 20 dòng vẫn áp đúng", function()
    local f = {}
    for i = 1, 40 do f[i] = "l" .. i end
    local out, pos = D.apply_hunk(f, H({ " l30", "-l31", "+X" }, { old_start = 10 }), 10)
    eq(30, pos)
    eq("X", out[31])
    eq(40, #out)
  end)

  it("nhiều vị trí, hint phân biệt", function()
    local f = { "a", "x", "a", "x", "a", "x" }
    local out, pos = D.apply_hunk(f, H({ " a", "-x", "+y" }), 3)
    eq(3, pos)
    eq({ "a", "x", "a", "y", "a", "x" }, out)
  end)

  it("nhiều vị trí, hint không phân biệt → ambiguous", function()
    local f = { "a", "x", "a", "x" }
    for _, hint in ipairs({ 2, 100 }) do
      local out, e = D.apply_hunk(f, H({ " a", "-x" }), hint)
      eq(nil, out)
      eq("diff.nomatch", e.code)
      eq("diff.err.no_match", e.key)
      eq("ambiguous", e.detail)
    end
    local out, e = D.apply_hunk(f, H({ " a", "-x" }), nil)
    eq(nil, out)
    eq("ambiguous", e.detail)
  end)

  it("không khớp → nomatch, file không đổi", function()
    local f = { "a", "b", "c" }
    local before = vim.deepcopy(f)
    local out, e = D.apply_hunk(f, H({ " a", "-b", " Z" }), 1)
    eq(nil, out)
    eq("diff.nomatch", e.code)
    eq("diff.err.no_match", e.key)
    eq(nil, e.detail)
    eq(before, f)
  end)

  it("chèn thuần đầu/giữa/cuối", function()
    local f = { "a", "b" }
    eq({ "x", "a", "b" }, (D.apply_hunk(f, H({ "+x" }), 1)))
    eq({ "a", "x", "b" }, (D.apply_hunk(f, H({ "+x" }), 2)))
    local out, pos = D.apply_hunk(f, H({ "+x", "+y" }), 3)
    eq({ "a", "b", "x", "y" }, out)
    eq(3, pos)
  end)

  it("chèn thuần với hint ngoài khoảng → lỗi", function()
    local f = { "a", "b" }
    for _, hint in ipairs({ 0, 4, -1, 1.5 }) do
      local out, e = D.apply_hunk(f, H({ "+x" }), hint)
      eq(nil, out)
      eq("diff.nomatch", e.code)
    end
    local out = D.apply_hunk(f, H({ "+x" }), nil)
    eq(nil, out)
  end)

  it("file rỗng", function()
    eq({ "x" }, (D.apply_hunk({}, H({ "+x" }), 1)))
    local out, e = D.apply_hunk({}, H({ "-a" }), 1)
    eq(nil, out)
    eq("diff.nomatch", e.code)
  end)

  it("hunk dài hơn file", function()
    local out, e = D.apply_hunk({ "a" }, H({ " a", " b", "-c" }), 1)
    eq(nil, out)
    eq("diff.nomatch", e.code)
  end)

  it("không sửa mảng đầu vào", function()
    local f = { "a", "b", "c" }
    local before = vim.deepcopy(f)
    local hunk = H({ " a", "-b", "+B" })
    local hb = vim.deepcopy(hunk)
    local out = D.apply_hunk(f, hunk, 1)
    truthy(out ~= f)
    eq(before, f)
    eq(hb, hunk)
  end)
end)

describe("proposal.diff đối kháng", function()
  it("Unicode và tab khớp chính xác", function()
    local f = { "Xin chào — 世界 🐕", "\tindent", "z" }
    local out = D.apply_hunk(f, H({ " Xin chào — 世界 🐕", "-\tindent", "+\t\tdeeper" }), 1)
    eq({ "Xin chào — 世界 🐕", "\t\tdeeper", "z" }, out)
    local bad, e = D.apply_hunk(f, H({ "-    indent" }), 1)
    eq(nil, bad)
    eq("diff.nomatch", e.code)
  end)

  it("dòng chỉ khoảng trắng khớp chính xác", function()
    local f = { "a", "  ", "b" }
    eq({ "a", "c", "b" }, (D.apply_hunk(f, H({ " a", "-  ", "+c" }), 1)))
    local bad = D.apply_hunk(f, H({ " a", "-", "+c" }), 1)
    eq(nil, bad)
    bad = D.apply_hunk(f, H({ " a", "-   ", "+c" }), 1)
    eq(nil, bad)
  end)

  it("hunk toàn dòng xoá khớp nhiều chỗ", function()
    local f = { "x", "a", "x", "a" }
    local _, e = D.apply_hunk(f, H({ "-x", "-a" }), 2)
    eq("ambiguous", e.detail)
    local out, pos = D.apply_hunk(f, H({ "-x", "-a" }), 3)
    eq(3, pos)
    eq({ "x", "a" }, out)
  end)

  it("file 20000 dòng, áp dưới 200 ms", function()
    local f = {}
    for i = 1, 20000 do f[i] = "line " .. i end
    local t = vim.uv.hrtime()
    local out, pos = D.apply_hunk(f, H({ " line 19998", "-line 19999", "+changed" }), 1)
    local ms = (vim.uv.hrtime() - t) / 1e6
    eq(19998, pos)
    eq("changed", out[19999])
    eq(20000, #out)
    truthy(ms < 200, "chậm: " .. ms .. " ms")
  end)
end)
