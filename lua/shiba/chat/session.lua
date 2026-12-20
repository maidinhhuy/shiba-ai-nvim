-- Phiên chat: điều phối buffers, history, context, provider, parser/validate.
-- Một phiên hiện hành duy nhất; mọi tiến trình đi qua providers.run_turn -> proc.run.
local buffers = require("shiba.chat.buffers")
local history = require("shiba.chat.history")
local apply = require("shiba.proposal.apply")
local config = require("shiba.config")
local diffview = require("shiba.ui.diffview")
local context = require("shiba.providers.context")
local fsio = require("shiba.store.fsio")
local i18n = require("shiba.i18n")
local notify = require("shiba.notify")
local parser = require("shiba.proposal.parser")
local providers = require("shiba.providers")
local validate = require("shiba.proposal.validate")

local M = {}
local t = i18n.t

local cur -- phiên hiện hành

local function realpath(p)
  return vim.uv.fs_realpath(p)
end

local function shiba_dir(s)
  return s.root .. "/.shiba"
end

local function timeout_ms(s)
  local cfg = s.cfg or {}
  return cfg.timeout_ms or (config.get() or config.defaults).timeout_ms
end

local function status_label(s, status, err)
  if status == "stopped" then return t("chat.status.stopped") end
  if status == "error" then return t("chat.status.error", tostring(err or "")) end
  if status == "timeout" then
    return t("chat.status.timeout", tostring(math.floor(timeout_ms(s) / 1000)))
  end
end

local function save(s, turn)
  local ok, err = history.save_turn(shiba_dir(s), s.feature, turn)
  if not ok then notify.error(err) end
  return ok
end

-- Cho phép đọc @path trong repo, chặn đường dẫn (kể cả symlink) thoát khỏi root.
local function make_read_file(s)
  local rroot = realpath(s.root)
  return function(rel)
    local full = s.root .. "/" .. rel
    local real = realpath(full)
    if not real or not rroot or not (real == rroot or real:sub(1, #rroot + 1) == rroot .. "/") then
      return nil, "missing"
    end
    return fsio.read(full)
  end
end

-- Nội dung dòng đề xuất theo trạng thái duyệt của plan (nil plan => chưa duyệt gì).
local function proposal_text(sum, plan)
  if plan then
    local c = apply.counts(plan)
    local waiting = #apply.pending(plan)
    local reviewed = c.applied + c.rejected
    if waiting == 0 and reviewed > 0 then
      return t("chat.proposal.reviewed", c.applied, c.rejected)
    elseif waiting > 0 and reviewed > 0 then
      return t("chat.proposal.partial", waiting)
    end
  end
  return t("chat.proposal.pending", sum.files, sum.added, sum.removed)
end

local function add_proposal_line(s, p, plan)
  s.proposals = s.proposals or {}
  s.proposals[p.seq] = p
  buffers.append_item(s.view, { kind = "proposal", seq = p.seq, blocks = p.blocks, summary = p.summary },
    proposal_text(p.summary, plan))
end

-- Dựng plan và phục hồi trạng thái duyệt đã lưu.
local function build_plan(s, p)
  local plan, err = apply.plan(s.root, p.blocks)
  if not plan then return nil, err end
  apply.restore_states(plan, history.load_review(shiba_dir(s), s.feature, p.seq))
  return plan
end

local function open_diff(s, p)
  local plan, err = build_plan(s, p)
  if not plan then
    if err and err.key then
      notify.error(err)
    else
      notify.notify("chat.proposal.no_diff", vim.log.levels.WARN)
    end
    return
  end
  for _, b in ipairs(p.blocks) do
    if b.kind == "mockup-op" then
      notify.notify("diff.note.mockup_op", vim.log.levels.INFO)
      break
    end
  end
  local function persist()
    local ok, serr = history.save_review(shiba_dir(s), s.feature, p.seq, apply.export_states(plan))
    if not ok then notify.error(serr) end
  end
  s.diffview = diffview.open(plan, {
    accept = function(fi, hi) return apply.accept(plan, fi, hi) end,
    reject = function(fi, hi) return apply.reject(plan, fi, hi) end,
    on_change = function()
      persist()
      if cur == s then add_proposal_line(s, p, plan) end
    end,
    on_close = function()
      persist()
    end,
  })
end

local function proposal_line(s, res_text, seq, restoring)
  local parsed, perr = parser.parse(res_text)
  if not parsed then
    buffers.append_item(s.view, nil, t("chat.proposal.rejected", t(perr.key, perr.detail)))
    return
  end
  local sum = parser.summarize(parsed.blocks)
  if sum.files == 0 then return end
  local ok, verr = validate.check(parsed.blocks, s.root, realpath)
  if not ok then
    buffers.append_item(s.view, nil, t("chat.proposal.rejected", t(verr.key, verr.detail)))
    return
  end
  local p = { seq = seq, blocks = parsed.blocks, summary = sum }
  s.last_proposal = p
  local plan
  if restoring then plan = build_plan(s, p) end
  add_proposal_line(s, p, plan)
end

-- Kết thúc một lượt (chỉ một lần cho mỗi run).
local function finish(s, run, res)
  if run.finished then return end
  run.finished = true
  if s.run == run then s.run = nil end
  s.busy = false
  save(s, { seq = run.seq, role = "ai", text = res.text or "", status = res.status, ts = os.time() })
  s.turns[#s.turns + 1] = {
    seq = run.seq, role = "ai", text = res.text or "", status = res.status, ts = os.time(),
  }
  local label = status_label(s, res.status, res.error)
  if label then buffers.append_item(s.view, nil, label) end
  if res.status == "ok" then proposal_line(s, res.text or "", run.seq) end
  buffers.view_busy(s.view, false)
end

-- Chạy một lượt AI cho `message` với lịch sử `hist`; seq dùng chung cho cặp user/ai.
-- user_turn: lượt user cần ghi (nil khi rerun).
local function start(s, message, hist, seq, user_turn)
  local prompt, notes = context.build({
    message = message,
    history = hist,
    root = s.root,
    read_file = make_read_file(s),
  })
  local run = { seq = seq, text = {} }
  local cfg = s.cfg or {}
  local handle, err = providers.run_turn(prompt, {
    cwd = s.root,
    timeout_ms = cfg.timeout_ms,
    executable_check = cfg.executable_check,
  }, {
    on_text = function(chunk)
      if run.finished then return end
      run.text[#run.text + 1] = chunk
      buffers.append_text(s.view, chunk)
    end,
    on_done = function(res)
      finish(s, run, res)
    end,
  })
  if not handle then
    notify.error(err)
    return false
  end
  run.handle = handle
  s.run = run
  s.busy = true
  for _, n in ipairs(notes or {}) do
    notify.notify(n.key, vim.log.levels.WARN, n.detail)
  end
  if user_turn then
    save(s, user_turn)
    s.turns[#s.turns + 1] = user_turn
    buffers.append_turn_header(s.view, "user", seq)
    buffers.append_text(s.view, message)
  end
  buffers.append_turn_header(s.view, "ai", seq)
  buffers.view_busy(s.view, true)
  return true
end

local function render_turn(s, turn)
  buffers.append_turn_header(s.view, turn.role, turn.seq)
  buffers.append_text(s.view, turn.text)
  if turn.role == "ai" then
    local label = status_label(s, turn.status, "")
    if label then buffers.append_item(s.view, nil, label) end
    if turn.status == "ok" then proposal_line(s, turn.text or "", turn.seq, true) end
  end
end

function M.open(opts)
  opts = opts or {}
  if cur then M.close() end
  local s = {
    root = opts.root,
    feature = opts.feature,
    cfg = opts.cfg or {},
    busy = false,
    turns = {},
  }
  cur = s
  s.view = buffers.open(s.feature, {
    on_send = function(text) M.send(text) end,
    on_stop = function() M.stop() end,
    on_rerun = function() M.rerun() end,
    on_item = function(item)
      if item and item.kind == "proposal" then open_diff(s, item) end
    end,
  })
  local turns, warnings = history.load(shiba_dir(s), s.feature)
  s.turns = turns
  for _, turn in ipairs(turns) do render_turn(s, turn) end
  for _, w in ipairs(warnings) do
    buffers.append_item(s.view, nil, t(w.key, w.detail))
  end
  return s
end

function M.send(text)
  local s = cur
  if not s then return end
  if type(text) ~= "string" or text:match("^%s*$") then return end
  if s.busy then
    notify.notify("chat.busy", vim.log.levels.WARN)
    return
  end
  local seq = history.next_seq(s.turns)
  local hist = {}
  for _, turn in ipairs(s.turns) do hist[#hist + 1] = { role = turn.role, text = turn.text } end
  local user_turn = { seq = seq, role = "user", text = text, status = "ok", ts = os.time() }
  if start(s, text, hist, seq, user_turn) then buffers.clear_input(s.view) end
end

function M.open_last_proposal()
  local s = cur
  if not s or not s.last_proposal then
    notify.notify("chat.diff.none", vim.log.levels.INFO)
    return
  end
  open_diff(s, s.last_proposal)
end

function M.stop()
  local s = cur
  if not s or not s.run then return end
  local run = s.run
  run.handle.kill()
  -- Kết thúc ngay để có thể gửi tiếp; on_done muộn của run này bị bỏ qua.
  finish(s, run, { status = "stopped", text = table.concat(run.text) })
end

function M.rerun()
  local s = cur
  if not s then return end
  if s.busy then
    notify.notify("chat.busy", vim.log.levels.WARN)
    return
  end
  local idx
  for i = #s.turns, 1, -1 do
    if s.turns[i].role == "user" then idx = i; break end
  end
  if not idx then
    notify.notify("chat.rerun.none", vim.log.levels.INFO)
    return
  end
  local user = s.turns[idx]
  local hist = {}
  for i = 1, idx - 1 do hist[#hist + 1] = { role = s.turns[i].role, text = s.turns[i].text } end
  -- Bỏ lượt ai cũ (cùng seq) khỏi bộ nhớ; tệp được ghi đè khi lượt mới xong.
  local kept = {}
  for _, turn in ipairs(s.turns) do
    if not (turn.role == "ai" and turn.seq == user.seq) then kept[#kept + 1] = turn end
  end
  local old = s.turns
  if s.proposals then s.proposals[user.seq] = nil end
  s.turns = kept
  if not start(s, user.text, hist, user.seq, nil) then s.turns = old end
end

function M.close()
  local s = cur
  if not s then return end
  if s.run then
    s.run.finished = true
    pcall(s.run.handle.kill)
    s.run = nil
  end
  cur = nil
  if s.view then buffers.close(s.view) end
end

function M.current()
  return cur
end

-- Số dòng đề xuất còn hunk chờ duyệt trong phiên hiện tại (0 khi chưa mở).
function M.pending_proposals()
  local s = cur
  if not s or not s.proposals then return 0 end
  local n = 0
  for _, p in pairs(s.proposals) do
    local ok, plan = pcall(build_plan, s, p)
    if ok and plan and #apply.pending(plan) > 0 then n = n + 1 end
  end
  return n
end

return M
