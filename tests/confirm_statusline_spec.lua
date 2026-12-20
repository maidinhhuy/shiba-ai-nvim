local confirm = require("shiba.ui.confirm")
local sl = require("shiba.ui.statusline")
local features = require("shiba.store.features")
local state = require("shiba.store.state")
local feature = require("shiba.core.feature")
local i18n = require("shiba.i18n")

i18n.set_locale("vi")
local function root() local r = vim.fn.tempname(); vim.fn.mkdir(r, "p"); return r end

local function ask_with(answer, text)
  local orig_input, orig_notify = vim.ui.input, vim.notify
  local prompts, notes, calls, res = {}, {}, 0, nil
  vim.ui.input = function(o, cb) prompts[#prompts + 1] = o.prompt; cb(answer); cb(answer) end
  vim.notify = function(m) notes[#notes + 1] = m end
  confirm.ask(text or "x", function(v) calls = calls + 1; res = v end)
  vim.ui.input, vim.notify = orig_input, orig_notify
  return res, calls, prompts, notes
end

describe("confirm.ask", function()
  it("y/Y → true", function()
    eq(true, (ask_with("y"))); eq(true, (ask_with("Y")))
  end)
  it("còn lại → false", function()
    for _, a in ipairs({ "", "n", "N", "yes" }) do eq(false, (ask_with(a))) end
    eq(false, (ask_with(nil)))
  end)
  it("cb đúng một lần, prompt có [y/N], văn bản nhiều dòng qua notify", function()
    local res, calls, prompts, notes = ask_with("y", "dòng 1\ndòng 2")
    eq(1, calls); eq(true, res)
    truthy(prompts[1]:find("[y/N]", 1, true))
    eq({ "dòng 1", "dòng 2" }, notes)
  end)
end)

describe("statusline.chip", function()
  it("5 trạng thái, Unicode và ASCII, luôn có chữ", function()
    local u = { pending = "○ chờ", working = "● đang làm", awaiting_approval = "◐ chờ duyệt",
      approved = "✓ đã duyệt", stale = "⚠ lệch" }
    local a = { pending = "[ ] chờ", working = "[~] đang làm", awaiting_approval = "[?] chờ duyệt",
      approved = "[x] đã duyệt", stale = "[!] lệch" }
    for k, v in pairs(u) do eq(v, sl.chip(k, false)) end
    for k, v in pairs(a) do eq(v, sl.chip(k, true)) end
  end)
end)

describe("statusline.segment", function()
  it("các dạng", function()
    eq("F004 · prd · chờ duyệt", sl.segment({ id = "F004", step = "prd", status = "awaiting_approval" }))
    eq("F004 · mockup · đang làm", sl.segment({ id = "F004", step = "mockup", status = "working" }))
    eq("F004 · prd · lệch", sl.segment({ id = "F004", step = "prd", status = "stale" }))
    eq("F004 · đã đóng", sl.segment({ id = "F004", closed = true }))
    eq("shiba", sl.segment(nil))
  end)
end)

describe("statusline.current_segment", function()
  it("không có .shiba → none", function() eq("shiba", sl.current_segment(root())) end)
  it("chuỗi giai đoạn", function()
    require("shiba.config").reset()
    local r = root()
    local info = features.create(r, "Demo")
    local sdir = r .. "/.shiba"
    eq(info.id .. " · mockup · đang làm", sl.current_segment(r))
    local st = state.load(sdir, info.id)
    st = feature.approve(st, "mockup", { now = 1, has_deliverable = true })
    state.save(sdir, info.id, st)
    eq(info.id .. " · prd · đang làm", sl.current_segment(r))
    vim.fn.writefile({ "x" }, r .. "/" .. info.dir .. "/prd.md")
    eq(info.id .. " · prd · chờ duyệt", sl.current_segment(r))
    st.steps.prd.status = "stale"
    state.save(sdir, info.id, st)
    eq(info.id .. " · prd · lệch", sl.current_segment(r))
    for _, s in ipairs(feature.STEPS) do st.steps[s].status = "approved" end
    state.save(sdir, info.id, st)
    eq(info.id .. " · đã đóng", sl.current_segment(r))
  end)
  it("ascii=true từ config", function()
    local cfg = require("shiba.config")
    local r = root()
    local info = features.create(r, "Demo")
    cfg.set(vim.tbl_extend("force", cfg.get(), { ascii = true }))
    eq(info.id .. " · mockup · [~] đang làm", sl.current_segment(r))
    cfg.reset()
  end)
  it("state.json hỏng → rỗng, không ném lỗi", function()
    local r = root()
    local info = features.create(r, "Demo")
    vim.fn.writefile({ "{not json" }, r .. "/.shiba/" .. info.id .. "/state.json")
    eq("", sl.current_segment(r))
  end)
end)
