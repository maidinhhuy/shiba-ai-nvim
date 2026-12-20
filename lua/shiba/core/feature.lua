-- Máy trạng thái Bước của Feature (thuần: không I/O, mọi hàm trả bản sao).
local M = {}

M.STEPS = { "mockup", "prd", "design", "tasks", "harness", "acceptance" }

local DELIVERABLES = { prd = "prd.md", design = "design.md", tasks = "tasks.md" }

local function index_of(step)
  for i, name in ipairs(M.STEPS) do
    if name == step then return i end
  end
end

local function err(key, detail)
  return nil, { code = key, key = key, detail = detail }
end

local function status_of(st, name)
  local s = st.steps and st.steps[name]
  return s and s.status or "pending"
end

function M.init(st)
  local st2 = vim.deepcopy(st)
  st2.steps = st2.steps or {}
  st2.steps.mockup = st2.steps.mockup or {}
  st2.steps.mockup.status = "working"
  return st2
end

function M.current_step(st)
  for _, name in ipairs(M.STEPS) do
    if status_of(st, name) ~= "approved" then return name end
  end
  return nil
end

function M.is_closed(st)
  return M.current_step(st) == nil
end

function M.deliverable(step)
  return DELIVERABLES[step]
end

function M.display_status(st, step, has_deliverable)
  local stored = status_of(st, step)
  if stored == "working" and has_deliverable and step == M.current_step(st) then
    return "awaiting_approval"
  end
  return stored
end

function M.approve(st, step, opts)
  opts = opts or {}
  if not index_of(step) then return err("gate.err.unknown_step", step) end
  local cur = M.current_step(st)
  if cur == nil then return err("gate.err.closed") end
  if cur ~= step then return err("gate.err.not_current", step) end
  if DELIVERABLES[step] and opts.has_deliverable ~= true then
    return err("gate.err.no_deliverable", step)
  end
  local st2 = vim.deepcopy(st)
  st2.steps[step] = st2.steps[step] or {}
  local s = st2.steps[step]
  s.status = "approved"
  s.fingerprint = opts.fingerprint
  s.approved_at = opts.now
  s.stale_reason = nil
  local nxt = M.STEPS[index_of(step) + 1]
  if nxt then
    st2.steps[nxt] = st2.steps[nxt] or { status = "pending" }
    if st2.steps[nxt].status == "pending" then st2.steps[nxt].status = "working" end
  end
  return st2
end

local LIVE = { approved = true, working = true, awaiting_approval = true }

function M.stale_after(st, step)
  local out = {}
  local i = index_of(step)
  if not i then return out end
  for j = i + 1, #M.STEPS do
    local name = M.STEPS[j]
    if LIVE[status_of(st, name)] then out[#out + 1] = name end
  end
  return out
end

function M.reopen(st, step, _opts)
  if not index_of(step) then return err("gate.err.unknown_step", step) end
  if status_of(st, step) ~= "approved" then return err("gate.err.not_approved", step) end
  local targets = M.stale_after(st, step)
  local st2 = vim.deepcopy(st)
  local s = st2.steps[step]
  s.status = "working"
  s.fingerprint = nil
  s.approved_at = nil
  s.stale_reason = nil
  for _, name in ipairs(targets) do
    st2.steps[name].status = "stale"
    st2.steps[name].stale_reason = "reopened"
  end
  return st2
end

function M.check_drift(st, current_fps)
  current_fps = current_fps or {}
  local st2 = vim.deepcopy(st)
  local marked = {}
  for i, name in ipairs(M.STEPS) do
    local s = st.steps and st.steps[name]
    if s and s.status == "approved" and s.fingerprint ~= nil
      and current_fps[name] ~= nil and current_fps[name] ~= s.fingerprint then
      marked[name] = true
      for j = i + 1, #M.STEPS do
        if status_of(st, M.STEPS[j]) == "approved" then marked[M.STEPS[j]] = true end
      end
    end
  end
  local changed = {}
  for _, name in ipairs(M.STEPS) do
    if marked[name] then
      st2.steps[name].status = "stale"
      st2.steps[name].stale_reason = "drift"
      changed[#changed + 1] = name
    end
  end
  return st2, changed
end

return M
