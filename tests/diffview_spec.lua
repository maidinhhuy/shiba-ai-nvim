local diffview = require("shiba.ui.diffview")
local i18n = require("shiba.i18n")
local t = i18n.t

local function feed(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "x", false)
end
local function gmaps() return #vim.api.nvim_get_keymap("n") end

local function mkhunk(i, extra)
  local h = {
    index = i, header = "@@ -" .. i .. ",1 +" .. i .. ",1 @@", added = 1, removed = 1,
    needs_confirm = false, state = "pending",
    lines = { { op = " ", text = "ctx" .. i }, { op = "-", text = "old" .. i }, { op = "+", text = "new" .. i } },
  }
  for k, v in pairs(extra or {}) do h[k] = v end
  return h
end

local function mkplan()
  return {
    root = "/tmp/x",
    files = {
      { path = "a.lua", kind = "edit", status = "ok", hash = "h", hunks = { mkhunk(1), mkhunk(2) } },
      { path = "b.lua", kind = "new", status = "ok", hash = "", hunks = { mkhunk(1) } },
      { path = "c.lua", kind = "edit", status = "stale", reason_key = "diff.err.no_match",
        reason_detail = "c.lua", hunks = {} },
    },
  }
end

-- ops giả: ghi lại lời gọi, đổi state của plan như apply thật.
local function fake(plan, over)
  local calls = { accept = {}, reject = {}, confirm = {}, on_change = 0, on_close = 0 }
  local ops = {
    accept = function(fi, hi)
      calls.accept[#calls.accept + 1] = { fi, hi }
      plan.files[fi].hunks[hi].state = "applied"
      return true
    end,
    reject = function(fi, hi)
      calls.reject[#calls.reject + 1] = { fi, hi }
      plan.files[fi].hunks[hi].state = "rejected"
      return true
    end,
    confirm = function(text, cb)
      calls.confirm[#calls.confirm + 1] = text
      cb(true)
    end,
    on_change = function() calls.on_change = calls.on_change + 1 end,
    on_close = function() calls.on_close = calls.on_close + 1 end,
  }
  for k, v in pairs(over or {}) do ops[k] = v end
  return ops, calls
end

local function lines(v) return vim.api.nvim_buf_get_lines(v.buf, 0, -1, false) end
local function find(v, pat)
  for i, l in ipairs(lines(v)) do if l:find(pat, 1, true) then return i end end
end
local function goto_line(v, n) vim.api.nvim_win_set_cursor(v.win, { n, 0 }) end

local notes
local orig_notify = vim.notify
local function capture()
  notes = {}
  vim.notify = function(msg, level) notes[#notes + 1] = { msg = msg, level = level } end
end
local function restore() vim.notify = orig_notify end
local function has_note(text)
  for _, n in ipairs(notes) do if n.msg:find(text, 1, true) then return n end end
end

describe("ui.diffview", function()
  it("open: tab mới, buffer nomodifiable, filetype, phím buffer-local, winbar", function()
    local before_tabs, before_maps = #vim.api.nvim_list_tabpages(), gmaps()
    local plan = mkplan()
    local ops = fake(plan)
    local v = diffview.open(plan, ops)
    eq(before_tabs + 1, #vim.api.nvim_list_tabpages())
    eq(before_maps, gmaps())
    eq(false, vim.bo[v.buf].modifiable)
    eq("shibadiff", vim.bo[v.buf].filetype)
    eq("nofile", vim.bo[v.buf].buftype)
    truthy(vim.api.nvim_buf_get_name(v.buf):find("shiba://diff/", 1, true))
    local lhs = {}
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(v.buf, "n")) do lhs[m.lhs] = true end
    for _, k in ipairs({ "]h", "[h", "a", "r", "A", "q" }) do truthy(lhs[k], k) end
    truthy(vim.wo[v.win].winbar:find("]h", 1, true))
    diffview.close(v)
  end)

  it("nội dung: tiêu đề, file, header kèm nhãn, tiền tố dòng, stale lý do", function()
    local plan = mkplan()
    plan.files[1].hunks[2].state = "applied"
    plan.files[2].hunks[1].state = "rejected"
    local v = diffview.open(plan, fake(plan))
    local all = table.concat(lines(v), "\n")
    truthy(all:find(t("diff.title", "/tmp/x"), 1, true))
    truthy(all:find(t("diff.file.edit", "a.lua"), 1, true))
    truthy(all:find(t("diff.file.new", "b.lua"), 1, true))
    truthy(find(v, "@@ -1,1 +1,1 @@  [" .. t("diff.hunk.pending") .. "]"))
    truthy(find(v, "@@ -2,1 +2,1 @@  [" .. t("diff.hunk.applied") .. "]"))
    truthy(find(v, "[" .. t("diff.hunk.rejected") .. "]"))
    truthy(find(v, "+new1"))
    truthy(find(v, "-old1"))
    truthy(find(v, " ctx1"))
    truthy(all:find(t("diff.err.no_match", "c.lua"), 1, true))
    diffview.close(v)
  end)

  it("hunk stale hiện nhãn bị bỏ", function()
    local plan = mkplan()
    plan.files[1].hunks[1].state = "stale"
    local v = diffview.open(plan, fake(plan))
    truthy(find(v, "[" .. t("diff.hunk.stale") .. "]"))
    diffview.close(v)
  end)

  it("plan rỗng hiện diff.empty", function()
    local plan = { root = "/tmp/x", files = {} }
    local v = diffview.open(plan, fake(plan))
    truthy(find(v, t("diff.empty")))
    eq(false, vim.bo[v.buf].modifiable)
    diffview.close(v)
  end)

  it("]h/[h nhảy giữa header, dừng ở biên", function()
    local plan = mkplan()
    local v = diffview.open(plan, fake(plan))
    local h1 = find(v, "@@ -1,1 +1,1 @@  [")
    local h2 = find(v, "@@ -2,1 +2,1 @@  [")
    truthy(h1 and h2 and h2 > h1)
    goto_line(v, h1)
    feed("]h")
    eq(h2, vim.api.nvim_win_get_cursor(v.win)[1])
    feed("]h")
    local h3 = vim.api.nvim_win_get_cursor(v.win)[1]
    truthy(h3 > h2)
    feed("]h")
    eq(h3, vim.api.nvim_win_get_cursor(v.win)[1])
    feed("[h")
    eq(h2, vim.api.nvim_win_get_cursor(v.win)[1])
    feed("[h")
    feed("[h")
    eq(h1, vim.api.nvim_win_get_cursor(v.win)[1])
    diffview.close(v)
  end)

  it("a gọi ops.accept đúng chỉ số, vẽ lại nhãn, on_change", function()
    capture()
    local plan = mkplan()
    local ops, calls = fake(plan)
    local v = diffview.open(plan, ops)
    local h2 = find(v, "@@ -2,1 +2,1 @@  [")
    goto_line(v, h2 + 1) -- trong thân hunk
    feed("a")
    restore()
    eq({ { 1, 2 } }, calls.accept)
    eq(1, calls.on_change)
    truthy(find(v, "@@ -2,1 +2,1 @@  [" .. t("diff.hunk.applied") .. "]"))
    eq(false, vim.bo[v.buf].modifiable)
    diffview.close(v)
  end)

  it("accept lỗi → notify.error, không đổi nhãn", function()
    capture()
    local plan = mkplan()
    local ops = fake(plan, {
      accept = function() return nil, { code = "x", key = "diff.err.write", detail = "a.lua" } end,
    })
    local v = diffview.open(plan, ops)
    goto_line(v, find(v, "@@ -1,1 +1,1 @@  ["))
    feed("a")
    restore()
    truthy(has_note(t("diff.err.write", "a.lua")))
    eq(vim.log.levels.ERROR, has_note(t("diff.err.write", "a.lua")).level)
    truthy(find(v, "@@ -1,1 +1,1 @@  [" .. t("diff.hunk.pending") .. "]"))
    diffview.close(v)
  end)

  it("r gọi ops.reject", function()
    capture()
    local plan = mkplan()
    local ops, calls = fake(plan)
    local v = diffview.open(plan, ops)
    goto_line(v, find(v, "+new1"))
    feed("r")
    restore()
    eq({ { 1, 1 } }, calls.reject)
    truthy(find(v, "[" .. t("diff.hunk.rejected") .. "]"))
    eq(1, calls.on_change)
    diffview.close(v)
  end)

  it("a/r ngoài hunk hoặc hunk không pending: không gọi ops, có thông báo", function()
    capture()
    local plan = mkplan()
    plan.files[1].hunks[1].state = "applied"
    local ops, calls = fake(plan)
    local v = diffview.open(plan, ops)
    goto_line(v, 1)
    feed("a")
    truthy(has_note(t("diff.hunk.none")))
    notes = {}
    goto_line(v, find(v, "@@ -1,1 +1,1 @@  ["))
    feed("r")
    feed("a")
    restore()
    truthy(has_note(t("diff.hunk.applied")))
    eq({}, calls.accept)
    eq({}, calls.reject)
    eq(0, calls.on_change)
    diffview.close(v)
  end)

  it("needs_confirm: a hỏi trước; false → không accept; true → accept", function()
    capture()
    local plan = mkplan()
    plan.files[1].hunks[1].needs_confirm = true
    local answer = false
    local ops, calls = fake(plan, {})
    ops.confirm = function(text, cb) calls.confirm[#calls.confirm + 1] = text; cb(answer) end
    local v = diffview.open(plan, ops)
    goto_line(v, find(v, "@@ -1,1 +1,1 @@  ["))
    feed("a")
    eq({}, calls.accept)
    eq({ t("diff.confirm.sensitive") }, calls.confirm)
    answer = true
    feed("a")
    restore()
    eq({ { 1, 1 } }, calls.accept)
    eq(2, #calls.confirm)
    diffview.close(v)
  end)

  it("A: confirm(diff.confirm.all) false → không làm gì; true → accept mọi pending", function()
    capture()
    local plan = mkplan()
    local answer = false
    local ops, calls = fake(plan)
    ops.confirm = function(text, cb) calls.confirm[#calls.confirm + 1] = text; cb(answer) end
    local v = diffview.open(plan, ops)
    feed("A")
    eq({ t("diff.confirm.all", 3) }, calls.confirm)
    eq({}, calls.accept)
    eq(0, calls.on_change)
    answer = true
    feed("A")
    restore()
    eq({ { 1, 1 }, { 1, 2 }, { 2, 1 } }, calls.accept)
    eq(1, calls.on_change)
    truthy(has_note(t("diff.done", 3, 0, 0)))
    diffview.close(v)
  end)

  it("A dừng ở lỗi đầu tiên, giữ những cái đã áp", function()
    capture()
    local plan = mkplan()
    local ops, calls = fake(plan)
    local base = ops.accept
    ops.accept = function(fi, hi)
      if fi == 1 and hi == 2 then
        calls.accept[#calls.accept + 1] = { fi, hi }
        return nil, { code = "x", key = "diff.err.write", detail = "a.lua" }
      end
      return base(fi, hi)
    end
    local v = diffview.open(plan, ops)
    feed("A")
    restore()
    eq({ { 1, 1 }, { 1, 2 } }, calls.accept)
    eq("applied", plan.files[1].hunks[1].state)
    eq("pending", plan.files[2].hunks[1].state)
    truthy(has_note(t("diff.err.write", "a.lua")))
    truthy(find(v, "@@ -1,1 +1,1 @@  [" .. t("diff.hunk.applied") .. "]"))
    eq(1, calls.on_change)
    diffview.close(v)
  end)

  it("A: hunk needs_confirm hỏi riêng; từ chối thì bỏ qua", function()
    capture()
    local plan = mkplan()
    plan.files[1].hunks[2].needs_confirm = true
    local ops, calls = fake(plan)
    ops.confirm = function(text, cb)
      calls.confirm[#calls.confirm + 1] = text
      cb(text ~= t("diff.confirm.sensitive"))
    end
    local v = diffview.open(plan, ops)
    feed("A")
    restore()
    eq({ { 1, 1 }, { 2, 1 } }, calls.accept)
    eq({ t("diff.confirm.all", 3), t("diff.confirm.sensitive") }, calls.confirm)
    eq("pending", plan.files[1].hunks[2].state)
    diffview.close(v)
  end)

  it("q đóng tab, on_close đúng một lần", function()
    local tabs = #vim.api.nvim_list_tabpages()
    local plan = mkplan()
    local ops, calls = fake(plan)
    local v = diffview.open(plan, ops)
    feed("q")
    eq(1, calls.on_close)
    eq(tabs, #vim.api.nvim_list_tabpages())
    diffview.close(v)
    eq(1, calls.on_close)
  end)

  it("đóng bằng cách khác (xoá buffer) vẫn gọi on_close một lần", function()
    local plan = mkplan()
    local ops, calls = fake(plan)
    local v = diffview.open(plan, ops)
    vim.api.nvim_buf_delete(v.buf, { force = true })
    eq(1, calls.on_close)
    diffview.close(v)
    eq(1, calls.on_close)
    pcall(vim.cmd, "silent! tabonly")
  end)

  it("confirm mặc định: chỉ y/Y đồng ý", function()
    local orig = vim.ui.input
    local function ask(answer)
      local got
      vim.ui.input = function(_, cb) cb(answer) end
      diffview.confirm("?", function(ok) got = ok end)
      return got
    end
    eq(true, ask("y"))
    eq(true, ask("Y"))
    eq(false, ask(""))
    eq(false, ask("n"))
    eq(false, ask("yes"))
    eq(false, ask(nil))
    vim.ui.input = orig
  end)

  it("ui.hl có ShibaDiffAdd/ShibaDiffDel và giữ group cũ", function()
    require("shiba.ui.hl").setup()
    eq("DiffAdd", vim.api.nvim_get_hl(0, { name = "ShibaDiffAdd" }).link)
    eq("DiffDelete", vim.api.nvim_get_hl(0, { name = "ShibaDiffDel" }).link)
    eq("Title", vim.api.nvim_get_hl(0, { name = "ShibaRole" }).link)
  end)
end)
