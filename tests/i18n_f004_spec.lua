local vi = require("shiba.i18n.vi")
local en = require("shiba.i18n.en")

-- khoá -> số đối số (theo design.md, mục "Khoá i18n")
local KEYS = {
  ["gate.err.unknown_step"] = 1, ["gate.err.closed"] = 0,
  ["gate.err.not_current"] = 1, ["gate.err.no_deliverable"] = 1,
  ["gate.err.not_approved"] = 0,
  ["gate.confirm.header"] = 1, ["gate.confirm.pending"] = 1,
  ["gate.confirm.drift"] = 0, ["gate.confirm.manual_harness"] = 0,
  ["gate.confirm.stale_after"] = 1, ["gate.confirm.reopen"] = 1,
  ["gate.confirm.prompt"] = 0,
  ["gate.notify.approved"] = 1, ["gate.notify.reopened"] = 1,
  ["gate.notify.drift"] = 1, ["gate.select.reopen"] = 0,
  ["feature.err.title"] = 0, ["feature.err.id"] = 0,
  ["feature.prompt.title"] = 0, ["feature.created"] = 2,
  ["feature.none"] = 0, ["feature.closed"] = 0,
  ["feature.select.title"] = 0, ["feature.switched"] = 1,
  ["ws.panel.feature"] = 0, ["ws.panel.steps"] = 0, ["ws.hint"] = 0,
  ["ws.reason.reopened"] = 0, ["ws.reason.drift"] = 0,
  ["statusline.none"] = 0,
}

describe("i18n F004", function()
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
end)
