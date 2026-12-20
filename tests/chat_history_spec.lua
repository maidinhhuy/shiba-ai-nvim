local history = require("shiba.chat.history")
local fsio = require("shiba.store.fsio")

local function tmp() return vim.fn.tempname() end
local function dir(root) return root .. "/chat/F002" end

describe("chat.history", function()
  it("lưu 3 lượt rồi load đúng thứ tự, nguyên vẹn", function()
    local root = tmp()
    local t1 = { seq = 1, role = "user", text = "Xin chào\n\n\nTiếng Việt: ắ ế ộ", status = "ok", ts = 100 }
    local t2 = { seq = 1, role = "ai", text = "<!-- ghi chú -->\nthân\n\n\ncuối", status = "ok", ts = 101 }
    local t3 = { seq = 2, role = "user", text = "", status = "ok", ts = 102 }
    for _, t in ipairs({ t3, t1, t2 }) do truthy(history.save_turn(root, "F002", t)) end
    local turns, warns = history.load(root, "F002")
    eq({}, warns)
    eq({ t1, t2, t3 }, turns)
    eq(0, #vim.fn.glob(dir(root) .. "/*.tmp", false, true))
  end)

  it("giữ nguyên stopped/error", function()
    local root = tmp()
    local a = { seq = 1, role = "ai", text = "dở dang", status = "stopped", ts = 5 }
    local b = { seq = 2, role = "ai", text = "lỗi", status = "error", ts = 6 }
    truthy(history.save_turn(root, "F002", a))
    truthy(history.save_turn(root, "F002", b))
    eq({ a, b }, (history.load(root, "F002")))
  end)

  it("bỏ qua tệp sai tên/rỗng/thiếu dòng đầu", function()
    local root = tmp()
    local good = { seq = 1, role = "user", text = "ok", status = "ok", ts = 1 }
    truthy(history.save_turn(root, "F002", good))
    truthy(fsio.write_atomic(dir(root) .. "/abc.md", "<!-- shiba status=ok ts=1 -->\nx"))
    truthy(fsio.write_atomic(dir(root) .. "/0002-user.md", ""))
    truthy(fsio.write_atomic(dir(root) .. "/0003-ai.md", "không có dòng đầu\nx"))
    local turns, warns = history.load(root, "F002")
    eq({ good }, turns)
    local names = {}
    for _, w in ipairs(warns) do
      eq("chat.restore.skipped", w.key)
      names[#names + 1] = w.detail
    end
    table.sort(names)
    eq({ "0002-user.md", "0003-ai.md", "abc.md" }, names)
  end)

  it("thư mục chưa có → rỗng", function()
    local turns, warns = history.load(tmp(), "F002")
    eq({}, turns)
    eq({}, warns)
  end)

  it("next_seq", function()
    eq(1, history.next_seq({}))
    local root = tmp()
    for i = 1, 3 do
      history.save_turn(root, "F002", { seq = i, role = "user", text = "x", status = "ok", ts = i })
    end
    eq(4, history.next_seq((history.load(root, "F002"))))
  end)

  it("từ chối feature có / hoặc ..", function()
    local root = tmp()
    local t = { seq = 1, role = "user", text = "x", status = "ok", ts = 1 }
    for _, f in ipairs({ "../x", "a/b", "..", "" }) do
      local ok, e = history.save_turn(root, f, t)
      eq(nil, ok)
      truthy(e and e.code)
    end
    eq(0, vim.fn.isdirectory(root))
  end)
end)
