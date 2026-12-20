local gates = require("shiba.gates")
local features = require("shiba.store.features")
local state = require("shiba.store.state")
local feature = require("shiba.core.feature")
local fsio = require("shiba.store.fsio")
local i18n = require("shiba.i18n")

local function setup()
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  local info = assert(features.create(root, "Giỏ hàng"))
  return root, info, { root = root, feature = info.id }
end

local function load(root, id) return assert(state.load(vim.fs.joinpath(root, ".shiba"), id)) end
local function save(root, id, st) assert(state.save(vim.fs.joinpath(root, ".shiba"), id, st)) end
local function raw(root, id) return assert(fsio.read(vim.fs.joinpath(root, ".shiba", id, "state.json"))) end

local function mkenv(over)
  local rec = { confirms = {}, changes = {}, selects = {}, answer = true }
  local env = {
    exists = function(p) return vim.uv.fs_stat(p) ~= nil end,
    confirm = function(text, cb)
      rec.confirms[#rec.confirms + 1] = text
      cb(rec.answer)
    end,
    select = function(items, title, cb)
      rec.selects[#rec.selects + 1] = { items = items, title = title }
      cb(rec.choice)
    end,
    fingerprints = function() return nil end,
    pending_proposals = function() return 0 end,
    on_change = function(st, info) rec.changes[#rec.changes + 1] = { st = st, info = info } end,
    now = function() return 1000 end,
  }
  for k, v in pairs(over or {}) do env[k] = v end
  return env, rec
end

local function capture_notify()
  local msgs, orig = {}, vim.notify
  vim.notify = function(m, lvl) msgs[#msgs + 1] = { m = m, lvl = lvl } end
  return msgs, function() vim.notify = orig end
end

local function has_msg(msgs, text)
  for _, x in ipairs(msgs) do if x.m == text then return true end end
  return false
end

local function write_file(root, info, name)
  fsio.write_atomic(vim.fs.joinpath(root, info.dir, name), "x")
end

-- đặt các Bước đầu thành approved (tới trước `upto`), Bước upto working
local function advance(root, id, upto)
  local st = load(root, id)
  for _, name in ipairs(feature.STEPS) do
    if name == upto then st.steps[name].status = "working" break end
    st.steps[name] = { status = "approved", fingerprint = "fp-" .. name, approved_at = 1 }
  end
  save(root, id, st)
end

describe("gates.approve", function()
  it("huỷ xác nhận → không ghi, không on_change", function()
    local root, info, opts = setup()
    local before = raw(root, info.id)
    local env, rec = mkenv()
    rec.answer = false
    gates.approve(opts, env)
    eq(1, #rec.confirms)
    truthy(rec.confirms[1]:find(i18n.t("gate.confirm.header", "mockup"), 1, true))
    eq(before, raw(root, info.id))
    eq(0, #rec.changes)
  end)

  it("đồng ý → mockup approved, prd working, on_change, notify", function()
    local root, info, opts = setup()
    local msgs, restore = capture_notify()
    local env, rec = mkenv({ fingerprints = function(s) return "fp-" .. s end })
    gates.approve(opts, env)
    restore()
    local st = load(root, info.id)
    eq("approved", st.steps.mockup.status)
    eq("fp-mockup", st.steps.mockup.fingerprint)
    eq(1000, st.steps.mockup.approved_at)
    eq("working", st.steps.prd.status)
    eq(1, #rec.changes)
    eq("approve", rec.changes[1].info.kind)
    eq("mockup", rec.changes[1].info.step)
    truthy(has_msg(msgs, i18n.t("gate.notify.approved", "mockup")))
  end)

  it("dòng xác nhận theo điều kiện", function()
    local root, info, opts = setup()
    advance(root, info.id, "prd")
    write_file(root, info, "prd.md")
    local st = load(root, info.id)
    st.steps.prd.fingerprint = "old"
    st.steps.design = { status = "stale", stale_reason = "reopened" }
    st.steps.tasks = { status = "stale", stale_reason = "reopened" }
    save(root, info.id, st)
    local env, rec = mkenv({
      pending_proposals = function() return 2 end,
      fingerprints = function() return "new" end,
    })
    rec.answer = false
    gates.approve(opts, env)
    local text = rec.confirms[1]
    truthy(text:find(i18n.t("gate.confirm.pending", 2), 1, true))
    truthy(text:find(i18n.t("gate.confirm.drift"), 1, true))
    truthy(text:find(i18n.t("gate.confirm.stale_after", "design, tasks"), 1, true))
    eq(nil, text:find(i18n.t("gate.confirm.manual_harness"), 1, true))

    local env2, rec2 = mkenv()
    rec2.answer = false
    gates.approve(opts, env2)
    local t2 = rec2.confirms[1]
    eq(nil, t2:find(i18n.t("gate.confirm.pending", 0), 1, true))
    eq(nil, t2:find(i18n.t("gate.confirm.drift"), 1, true))
  end)

  it("harness/acceptance có manual_harness", function()
    for _, step in ipairs({ "harness", "acceptance" }) do
      local root, info, opts = setup()
      advance(root, info.id, step)
      local env, rec = mkenv()
      rec.answer = false
      gates.approve(opts, env)
      truthy(rec.confirms[1]:find(i18n.t("gate.confirm.manual_harness"), 1, true), step)
    end
  end)

  it("prd chưa có prd.md → no_deliverable, không confirm; có tệp thì duyệt được", function()
    local root, info, opts = setup()
    advance(root, info.id, "prd")
    local before = raw(root, info.id)
    local msgs, restore = capture_notify()
    local env, rec = mkenv()
    gates.approve(opts, env)
    restore()
    eq(0, #rec.confirms)
    eq(before, raw(root, info.id))
    truthy(has_msg(msgs, i18n.t("gate.err.no_deliverable", "prd")))

    write_file(root, info, "prd.md")
    gates.approve(opts, env)
    eq(1, #rec.confirms)
    eq("approved", load(root, info.id).steps.prd.status)
    eq("working", load(root, info.id).steps.design.status)
  end)

  it("Feature đã đóng → gate.err.closed", function()
    local root, info, opts = setup()
    local st = load(root, info.id)
    for _, n in ipairs(feature.STEPS) do st.steps[n] = { status = "approved" } end
    save(root, info.id, st)
    local msgs, restore = capture_notify()
    local env, rec = mkenv()
    gates.approve(opts, env)
    restore()
    eq(0, #rec.confirms)
    truthy(has_msg(msgs, i18n.t("gate.err.closed")))
  end)

  it("state hỏng → notify.error, không ném", function()
    local root, info, opts = setup()
    fsio.write_atomic(vim.fs.joinpath(root, ".shiba", info.id, "state.json"), "{not json")
    local msgs, restore = capture_notify()
    local env, rec = mkenv()
    local ok = pcall(gates.approve, opts, env)
    local ok2 = pcall(gates.reopen, opts, env)
    local ok3, ch = pcall(gates.refresh_drift, opts, env)
    restore()
    truthy(ok and ok2 and ok3)
    eq({}, ch)
    eq(0, #rec.confirms)
    truthy(#msgs >= 3)
    eq(vim.log.levels.ERROR, msgs[1].lvl)
  end)
end)

describe("gates.reopen", function()
  it("không có Bước approved → not_approved", function()
    local root, info, opts = setup()
    local msgs, restore = capture_notify()
    local env, rec = mkenv()
    gates.reopen(opts, env)
    restore()
    eq(0, #rec.confirms)
    eq(0, #rec.selects)
    truthy(has_msg(msgs, i18n.t("gate.err.not_approved")))
  end)

  it("step=nil → select, mặc định là Bước đã duyệt cuối, rồi áp", function()
    local root, info, opts = setup()
    advance(root, info.id, "tasks")
    local st0 = load(root, info.id)
    local env, rec = mkenv()
    rec.choice = "prd"
    gates.reopen(opts, env)
    eq(1, #rec.selects)
    eq({ "design", "prd", "mockup" }, rec.selects[1].items)
    local text = rec.confirms[1]
    truthy(text:find(i18n.t("gate.confirm.reopen", "prd"), 1, true))
    truthy(text:find(i18n.t("gate.confirm.stale_after", table.concat(feature.stale_after(st0, "prd"), ", ")), 1, true))
    eq(feature.reopen(st0, "prd"), load(root, info.id))
    eq("reopen", rec.changes[1].info.kind)
  end)

  it("step truyền sẵn không gọi select", function()
    local root, info, opts = setup()
    advance(root, info.id, "prd")
    local env, rec = mkenv()
    gates.reopen(opts, env, "mockup")
    eq(0, #rec.selects)
    eq("working", load(root, info.id).steps.mockup.status)
    eq(1, #rec.changes)
  end)

  it("cb(false) hoặc select huỷ → không đổi", function()
    local root, info, opts = setup()
    advance(root, info.id, "design")
    local before = raw(root, info.id)
    local env, rec = mkenv()
    rec.answer = false
    rec.choice = "mockup"
    gates.reopen(opts, env)
    eq(1, #rec.confirms)
    eq(before, raw(root, info.id))
    eq(0, #rec.changes)

    local env2, rec2 = mkenv()
    rec2.choice = nil
    gates.reopen(opts, env2)
    eq(0, #rec2.confirms)
    eq(before, raw(root, info.id))
    eq(0, #rec2.changes)
  end)
end)

describe("gates.refresh_drift", function()
  it("vân tay trùng → không ghi", function()
    local root, info, opts = setup()
    advance(root, info.id, "design")
    local before = raw(root, info.id)
    local env, rec = mkenv({ fingerprints = function(s) return "fp-" .. s end })
    eq({}, gates.refresh_drift(opts, env))
    eq(before, raw(root, info.id))
    eq(0, #rec.changes)
  end)

  it("khác → ghi, on_change drift, notify từng Bước", function()
    local root, info, opts = setup()
    advance(root, info.id, "design")
    local msgs, restore = capture_notify()
    local env, rec = mkenv({
      fingerprints = function(s) return s == "prd" and "changed" or "fp-" .. s end,
    })
    local changed = gates.refresh_drift(opts, env)
    restore()
    eq({ "prd" }, changed)
    local st = load(root, info.id)
    eq("stale", st.steps.prd.status)
    eq("drift", st.steps.prd.stale_reason)
    eq("approved", st.steps.mockup.status)
    eq(1, #rec.changes)
    eq("drift", rec.changes[1].info.kind)
    truthy(has_msg(msgs, i18n.t("gate.notify.drift", "prd")))
  end)

  it("fingerprints luôn nil → không làm gì", function()
    local root, info, opts = setup()
    advance(root, info.id, "design")
    local before = raw(root, info.id)
    local env, rec = mkenv()
    eq({}, gates.refresh_drift(opts, env))
    eq(before, raw(root, info.id))
    eq(0, #rec.changes)
  end)
end)
