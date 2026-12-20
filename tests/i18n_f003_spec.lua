local vi = require("shiba.i18n.vi")
local en = require("shiba.i18n.en")

-- khoá -> số đối số (theo design.md, mục "Khoá i18n")
local KEYS = {
  ["diff.title"] = 1, ["diff.file.edit"] = 1, ["diff.file.new"] = 1,
  ["diff.hunk.pending"] = 0, ["diff.hunk.applied"] = 0,
  ["diff.hunk.rejected"] = 0, ["diff.hunk.stale"] = 0, ["diff.hunk.none"] = 0,
  ["diff.hint"] = 0, ["diff.empty"] = 0, ["diff.done"] = 3,
  ["diff.confirm.all"] = 1, ["diff.confirm.sensitive"] = 0,
  ["diff.note.mockup_op"] = 0,
  ["diff.err.changed"] = 1, ["diff.err.exists"] = 1, ["diff.err.no_match"] = 1,
  ["diff.err.bad_diff"] = 1, ["diff.err.buffer_modified"] = 1,
  ["diff.err.write"] = 1, ["diff.err.state"] = 0,
  ["chat.proposal.partial"] = 1, ["chat.proposal.reviewed"] = 2,
  ["chat.diff.none"] = 0,
}

describe("i18n F003", function()
  for key, n in pairs(KEYS) do
    it("khoá " .. key, function()
      for _, tbl in ipairs({ vi, en }) do
        eq("string", type(tbl[key]))
        local args = {}
        for i = 1, n do args[i] = i end
        local ok, err = pcall(string.format, tbl[key], unpack(args))
        eq(true, ok, tostring(err))
        local _, count = tbl[key]:gsub("%%[sd]", "")
        eq(n, count)
      end
    end)
  end

  it("diff.done và hint khớp gợi ý vi", function()
    eq("Đã duyệt: 1 chấp nhận, 2 từ chối, 3 bị bỏ", string.format(vi["diff.done"], 1, 2, 3))
    assert(vi["diff.hint"]:find("]h/[h", 1, true))
  end)
end)
