local vi = require("shiba.i18n.vi")
local en = require("shiba.i18n.en")

-- khoá -> số đối số
local KEYS = {
  ["proposal.err.unclosed"] = 0, ["proposal.err.bad_block"] = 0,
  ["proposal.err.path_outside"] = 1, ["proposal.err.path_forbidden"] = 1,
  ["provider.err.auth"] = 0, ["provider.err.rate_limit"] = 1,
  ["provider.err.failed"] = 1, ["provider.err.timeout"] = 1,
  ["context.blocked"] = 1, ["context.missing"] = 1, ["context.truncated"] = 0,
  ["chat.title"] = 1, ["chat.empty"] = 0, ["chat.busy"] = 0,
  ["chat.hint.log"] = 0, ["chat.hint.input"] = 0,
  ["chat.role.user"] = 0, ["chat.role.ai"] = 0,
  ["chat.status.running"] = 0, ["chat.status.stopped"] = 0,
  ["chat.status.error"] = 1, ["chat.status.timeout"] = 1,
  ["chat.proposal.pending"] = 3, ["chat.proposal.rejected"] = 1,
  ["chat.proposal.no_diff"] = 0, ["chat.rerun.none"] = 0,
  ["chat.restore.skipped"] = 1, ["chat.opened"] = 1,
}

describe("i18n F002", function()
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

  it("pending dùng được với 3 số", function()
    eq("[chờ duyệt] sửa 1 file (+2 −3)", string.format(vi["chat.proposal.pending"], 1, 2, 3))
  end)

  it("auth nêu /login", function()
    assert(vi["provider.err.auth"]:find("/login", 1, true))
    assert(en["provider.err.auth"]:find("/login", 1, true))
  end)
end)
