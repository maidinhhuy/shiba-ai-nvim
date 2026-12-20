-- Cổng duyệt/mở lại/làm mới lệch của Feature. Biên I/O; tương tác qua `env`.
local feature = require("shiba.core.feature")
local state = require("shiba.store.state")
local features = require("shiba.store.features")
local notify = require("shiba.notify")
local i18n = require("shiba.i18n")

local M = {}

local function shiba_dir(opts) return vim.fs.joinpath(opts.root, ".shiba") end

local function load(opts)
  local st, e = state.load(shiba_dir(opts), opts.feature)
  if not st then
    notify.error(e)
    return nil
  end
  return st
end

local function has_deliverable(opts, env, step)
  local file = feature.deliverable(step)
  if not file then return false end
  local rel = features.feature_dir(opts.root, opts.feature)
  if not rel then return false end
  return env.exists(vim.fs.joinpath(opts.root, rel, file)) and true or false
end

local function stale_later(st, step)
  local out, found = {}, false
  for _, name in ipairs(feature.STEPS) do
    if found and st.steps[name] and st.steps[name].status == "stale" then out[#out + 1] = name end
    if name == step then found = true end
  end
  return out
end

-- Lưu st2, gọi on_change, notify; trả true nếu thành công.
local function commit(opts, env, st2, info, notify_key)
  local ok, e = state.save(shiba_dir(opts), opts.feature, st2)
  if not ok then
    notify.error(e)
    return false
  end
  if env.on_change then env.on_change(st2, info) end
  notify.notify(notify_key, nil, info.step)
  return true
end

function M.approve(opts, env, done)
  local function finish(ok, st) if done then done(ok, st) end end
  local st = load(opts)
  if not st then return finish(false) end
  local step = feature.current_step(st)
  if not step then
    notify.error({ key = "gate.err.closed" })
    return finish(false)
  end
  local has = has_deliverable(opts, env, step)
  -- kiểm trước để không hỏi xác nhận khi chắc chắn lỗi
  local _, perr = feature.approve(st, step, { has_deliverable = has, now = env.now() })
  if perr then
    notify.error(perr)
    return finish(false)
  end

  local lines = { i18n.t("gate.confirm.header", step) }
  local n = env.pending_proposals()
  if n and n > 0 then lines[#lines + 1] = i18n.t("gate.confirm.pending", n) end
  local fp = env.fingerprints(step)
  local saved = st.steps[step] and st.steps[step].fingerprint
  if fp ~= nil and saved ~= nil and fp ~= saved then
    lines[#lines + 1] = i18n.t("gate.confirm.drift")
  end
  if step == "harness" or step == "acceptance" then
    lines[#lines + 1] = i18n.t("gate.confirm.manual_harness")
  end
  local stale = stale_later(st, step)
  if #stale > 0 then
    lines[#lines + 1] = i18n.t("gate.confirm.stale_after", table.concat(stale, ", "))
  end

  env.confirm(table.concat(lines, "\n"), function(yes)
    if not yes then return finish(false) end
    local st2, err = feature.approve(st, step, { fingerprint = fp, now = env.now(), has_deliverable = has })
    if not st2 then
      notify.error(err)
      return finish(false)
    end
    local ok = commit(opts, env, st2, { kind = "approve", step = step }, "gate.notify.approved")
    finish(ok, ok and st2 or nil)
  end)
end

function M.reopen(opts, env, step, done)
  local function finish(ok, st) if done then done(ok, st) end end
  local st = load(opts)
  if not st then return finish(false) end
  local approved = {}
  for _, name in ipairs(feature.STEPS) do
    if st.steps[name] and st.steps[name].status == "approved" then approved[#approved + 1] = name end
  end
  if #approved == 0 then
    notify.error({ key = "gate.err.not_approved" })
    return finish(false)
  end

  local function apply(target)
    local _, perr = feature.reopen(st, target)
    if perr then
      notify.error(perr)
      return finish(false)
    end
    local lines = { i18n.t("gate.confirm.reopen", target) }
    local after = feature.stale_after(st, target)
    if #after > 0 then
      lines[#lines + 1] = i18n.t("gate.confirm.stale_after", table.concat(after, ", "))
    end
    env.confirm(table.concat(lines, "\n"), function(yes)
      if not yes then return finish(false) end
      local st2, err = feature.reopen(st, target)
      if not st2 then
        notify.error(err)
        return finish(false)
      end
      local ok = commit(opts, env, st2, { kind = "reopen", step = target }, "gate.notify.reopened")
      finish(ok, ok and st2 or nil)
    end)
  end

  if step then return apply(step) end
  -- Bước đã duyệt cuối (mục mặc định) đặt đầu danh sách
  local items = {}
  for i = #approved, 1, -1 do items[#items + 1] = approved[i] end
  env.select(items, i18n.t("gate.select.reopen"), function(choice)
    if choice == nil then return finish(false) end
    apply(choice)
  end)
end

function M.refresh_drift(opts, env)
  local st = load(opts)
  if not st then return {} end
  local fps = {}
  for _, name in ipairs(feature.STEPS) do fps[name] = env.fingerprints(name) end
  local st2, changed = feature.check_drift(st, fps)
  if #changed == 0 then return {} end
  local ok, e = state.save(shiba_dir(opts), opts.feature, st2)
  if not ok then
    notify.error(e)
    return {}
  end
  if env.on_change then env.on_change(st2, { kind = "drift", steps = changed }) end
  for _, name in ipairs(changed) do notify.notify("gate.notify.drift", nil, name) end
  return changed
end

return M
