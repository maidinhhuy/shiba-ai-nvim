local proc = require("shiba.proc")
local session = require("shiba.chat.session")
local history = require("shiba.chat.history")
local claude = require("shiba.providers.claude")
local i18n = require("shiba.i18n")
local t = i18n.t

local FEATURE = "F900"
local prev_locale = i18n.get_locale()
i18n.set_locale("vi")

local function fixture_lines()
  local out = {}
  for l in io.lines("tests/fixtures/stream-S1.jsonl") do out[#out + 1] = l end
  return out
end

local function text_line(text)
  return vim.json.encode({
    type = "stream_event",
    event = { type = "content_block_delta", delta = { type = "text_delta", text = text } },
  })
end

local function result_line(text)
  return vim.json.encode({ type = "result", is_error = false, result = text, duration_ms = 3 })
end

local function make_repo()
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  local f = io.open(root .. "/a.txt", "w")
  f:write("hello")
  f:close()
  return root
end

local function log_text(view)
  return table.concat(vim.api.nvim_buf_get_lines(view.log_buf, 0, -1, false), "\n")
end

local notes
local orig_notify = vim.notify
local function capture()
  notes = {}
  vim.notify = function(msg, level) notes[#notes + 1] = { msg = msg, level = level } end
end
local function noted(msg)
  for _, n in ipairs(notes) do
    if n.msg == msg then return true end
  end
  return false
end

local present = function() return true end
local absent = function() return false end

-- Chạy f với backend giả; luôn trả backend thật.
local function with_backend(backend, f)
  vim.cmd("silent! only")
  capture()
  proc.set_backend(backend)
  local ok, err = pcall(f)
  proc.set_backend(nil)
  pcall(session.close)
  vim.notify = orig_notify
  if not ok then error(err, 0) end
end

local function wait_idle()
  vim.wait(3000, function() return session.current() and not session.current().busy end, 10)
  vim.wait(30)
end

local function open(root, cfg)
  cfg = cfg or {}
  cfg.executable_check = cfg.executable_check or present
  return session.open({ root = root, feature = FEATURE, cfg = cfg })
end

local function ai_proposal_script(text)
  return { stdout_lines = { text_line(text), result_line(text) }, code = 0 }
end

local function item_lines(view)
  local out = {}
  for n, item in pairs(view.items) do out[#out + 1] = { n = n, item = item } end
  table.sort(out, function(a, b) return a.n < b.n end)
  return out
end

describe("chat.session", function()
  it("send: log có user+ai, history 2 lượt ok, dòng Đề xuất 2 file (+2 −1)", function()
    local root = make_repo()
    with_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }), function()
      local s = open(root)
      session.send("sửa a.txt")
      wait_idle()
      local log = log_text(s.view)
      truthy(log:find(t("chat.role.user"), 1, true))
      truthy(log:find(t("chat.role.ai"), 1, true))
      truthy(log:find("sửa a.txt", 1, true))
      truthy(log:find("```diff path=a.txt", 1, true))
      truthy(log:find("xin chào", 1, true))
      local turns = history.load(root .. "/.shiba", FEATURE)
      eq(2, #turns)
      eq("user", turns[1].role)
      eq("ai", turns[2].role)
      eq("ok", turns[1].status)
      eq("ok", turns[2].status)
      eq(turns[1].seq, turns[2].seq)
      local pending = t("chat.proposal.pending", 2, 2, 1)
      truthy(pending:find("2 file (+2 −1)", 1, true), pending)
      truthy(log:find(pending, 1, true), log)
      local items = item_lines(s.view)
      eq(1, #items)
      notes = {}
      s.view.handlers.on_item(items[1].item)
      eq(2, #vim.api.nvim_list_tabpages())
      truthy(vim.api.nvim_buf_get_name(0):find("shiba://diff/", 1, true))
      truthy(not noted(t("chat.proposal.no_diff")))
      vim.cmd("tabclose")
    end)
  end)

  it("bận: send lần hai báo chat.busy, không thêm lượt; tin rỗng bị bỏ qua", function()
    local root = make_repo()
    with_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }), function()
      open(root)
      session.send("   \n ")
      session.send("")
      eq(0, #history.load(root .. "/.shiba", FEATURE))
      eq(false, session.current().busy)
      session.send("một")
      truthy(session.current().busy)
      session.send("hai")
      truthy(noted(t("chat.busy")))
      wait_idle()
      local turns = history.load(root .. "/.shiba", FEATURE)
      eq(2, #turns)
      eq("một", turns[1].text)
    end)
  end)

  it("stop giữa chừng: stopped, giữ phần đã stream, gửi tiếp được ngay", function()
    local root = make_repo()
    local first = text_line("phần đầu ")
    local backend = function(_, o)
      local killed = false
      vim.schedule(function()
        if killed then return end
        o.on_chunk(first .. "\n")
      end)
      return { kill = function()
        if killed then return end
        killed = true
        o.on_exit({ code = 143, signal = 15, stderr = "" })
      end }
    end
    with_backend(backend, function()
      local s = open(root)
      session.send("chạy")
      vim.wait(2000, function() return log_text(s.view):find("phần đầu", 1, true) ~= nil end, 10)
      truthy(log_text(s.view):find("phần đầu", 1, true))
      session.stop()
      vim.wait(50)
      eq(false, session.current().busy)
      local log = log_text(s.view)
      truthy(log:find("phần đầu", 1, true))
      truthy(log:find(t("chat.status.stopped"), 1, true))
      local turns = history.load(root .. "/.shiba", FEATURE)
      eq(2, #turns)
      eq("stopped", turns[2].status)
      eq("phần đầu ", turns[2].text)
      -- gửi tiếp ngay
      proc.set_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }))
      session.send("tiếp")
      truthy(session.current().busy)
      wait_idle()
      eq(4, #history.load(root .. "/.shiba", FEATURE))
      falsy(noted(t("chat.busy")))
    end)
  end)

  it("lỗi: result is_error -> chat.status.error, lượt ai status=error", function()
    local root = make_repo()
    local line = vim.json.encode({ type = "result", is_error = true, result = "boom", duration_ms = 5 })
    with_backend(proc.fake_backend({ stdout_lines = { line }, code = 1 }), function()
      local s = open(root)
      session.send("x")
      wait_idle()
      truthy(log_text(s.view):find(t("chat.status.error", "boom"), 1, true))
      eq("error", history.load(root .. "/.shiba", FEATURE)[2].status)
    end)
  end)

  it("timeout (mã 124) -> chat.status.timeout", function()
    local root = make_repo()
    with_backend(proc.fake_backend({ stdout_lines = {}, code = 124 }), function()
      local s = open(root, { timeout_ms = 5000 })
      session.send("x")
      wait_idle()
      truthy(log_text(s.view):find(t("chat.status.timeout", "5"), 1, true))
      eq("timeout", history.load(root .. "/.shiba", FEATURE)[2].status)
    end)
  end)

  it("thiếu CLI: error.provider.missing, không treo bận", function()
    local root = make_repo()
    with_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }), function()
      open(root, { executable_check = absent })
      session.send("x")
      truthy(noted(t("error.provider.missing", "claude")))
      eq(false, session.current().busy)
      eq(0, #history.load(root .. "/.shiba", FEATURE))
    end)
  end)

  it("khối sai đường dẫn / không đóng -> rejected, không có pending", function()
    local root = make_repo()
    local bad = {
      "```diff path=../x\n--- a/x\n+++ b/x\n@@ -1 +1 @@\n-a\n+b\n```\n",
      "```new-file path=n.txt\nchưa đóng\n",
    }
    for _, text in ipairs(bad) do
      with_backend(proc.fake_backend(ai_proposal_script(text)), function()
        local s = open(root)
        session.send("x")
        wait_idle()
        local log = log_text(s.view)
        truthy(log:find(t("chat.proposal.rejected", ""):gsub("%s+$", ""), 1, true), log)
        falsy(log:find("[chờ duyệt]", 1, true))
        eq(0, #item_lines(s.view))
        session.close()
        vim.fn.delete(root .. "/.shiba", "rf")
      end)
    end
    -- lý do cụ thể
    with_backend(proc.fake_backend(ai_proposal_script(bad[1])), function()
      local s = open(root)
      session.send("x")
      wait_idle()
      truthy(log_text(s.view):find(t("proposal.err.path_forbidden", "../x"), 1, true)
        or log_text(s.view):find(t("proposal.err.path_outside", "../x"), 1, true))
    end)
  end)

  it("rerun: thay lượt ai cuối, không nhân đôi user; chưa có lượt -> chat.rerun.none", function()
    local root = make_repo()
    with_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }), function()
      open(root)
      session.rerun()
      truthy(noted(t("chat.rerun.none")))
      session.send("lần một")
      wait_idle()
      proc.set_backend(proc.fake_backend(ai_proposal_script("trả lời mới")))
      session.rerun()
      wait_idle()
      local turns = history.load(root .. "/.shiba", FEATURE)
      eq(2, #turns)
      eq("lần một", turns[1].text)
      eq("trả lời mới", turns[2].text)
    end)
  end)

  it("mở lại: phục hồi lượt, bỏ qua tệp hỏng, nhãn stopped/error", function()
    local root = make_repo()
    with_backend(proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 }), function()
      open(root)
      session.send("câu một")
      wait_idle()
      session.close()
      local dir = root .. "/.shiba/chat/" .. FEATURE
      history.save_turn(root .. "/.shiba", FEATURE,
        { seq = 2, role = "user", text = "câu hai", status = "ok", ts = 1 })
      history.save_turn(root .. "/.shiba", FEATURE,
        { seq = 2, role = "ai", text = "dở dang", status = "stopped", ts = 2 })
      history.save_turn(root .. "/.shiba", FEATURE,
        { seq = 3, role = "ai", text = "hỏng", status = "error", ts = 3 })
      local f = io.open(dir .. "/zz-bad.md", "w")
      f:write("rác")
      f:close()
      local s = open(root)
      local log = log_text(s.view)
      truthy(log:find("câu một", 1, true))
      truthy(log:find("câu hai", 1, true))
      truthy(log:find("dở dang", 1, true))
      truthy(log:find(t("chat.status.stopped"), 1, true))
      truthy(log:find((t("chat.status.error", ""):gsub("%s+$", "")), 1, true))
      truthy(log:find(t("chat.restore.skipped", "zz-bad.md"), 1, true))
    end)
  end)

  it("prompt chứa tin nhắn và lịch sử; @a.txt đưa nội dung, @.env thì không", function()
    local root = make_repo()
    local f = io.open(root .. "/.env", "w")
    f:write("SECRET=abc")
    f:close()
    local prompts = {}
    local inner = proc.fake_backend({ stdout_lines = fixture_lines(), code = 0 })
    local backend = function(cmd, o)
      for i, a in ipairs(cmd) do
        if a == "-p" then prompts[#prompts + 1] = cmd[i + 1] end
      end
      return inner(cmd, o)
    end
    with_backend(backend, function()
      open(root)
      session.send("câu đầu tiên")
      wait_idle()
      session.send("xem @a.txt và @.env")
      wait_idle()
      eq(2, #prompts)
      truthy(prompts[1]:find("câu đầu tiên", 1, true))
      truthy(prompts[2]:find("xem @a.txt và @.env", 1, true))
      truthy(prompts[2]:find("câu đầu tiên", 1, true), "thiếu lịch sử")
      truthy(prompts[2]:find("hello", 1, true))
      falsy(prompts[2]:find("SECRET=abc", 1, true))
      falsy(prompts[1]:find("hello", 1, true))
    end)
  end)

  it("khôi phục locale", function() i18n.set_locale(prev_locale) end)
end)
