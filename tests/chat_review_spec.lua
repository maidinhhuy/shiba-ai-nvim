local history = require("shiba.chat.history")
local fsio = require("shiba.store.fsio")

local function tmp() return vim.fn.tempname() end
local function dir(root) return root .. "/chat/F003" end

describe("chat.history review", function()
  it("vòng tròn lưu/đọc, không để .tmp", function()
    local root = tmp()
    local m = { ["1:1"] = "applied", ["1:2"] = "rejected" }
    truthy(history.save_review(root, "F003", 2, m))
    eq(m, history.load_review(root, "F003", 2))
    truthy(vim.uv.fs_stat(dir(root) .. "/0002-review.json"))
    eq(0, #vim.fn.glob(dir(root) .. "/*.tmp", false, true))
  end)

  it("không có tệp → {}", function()
    eq({}, history.load_review(tmp(), "F003", 1))
  end)

  it("ghi đè", function()
    local root = tmp()
    truthy(history.save_review(root, "F003", 1, { ["1:1"] = "applied" }))
    truthy(history.save_review(root, "F003", 1, { ["1:1"] = "rejected", ["1:2"] = "applied" }))
    eq({ ["1:1"] = "rejected", ["1:2"] = "applied" }, history.load_review(root, "F003", 1))
  end)

  it("seq khác nhau độc lập", function()
    local root = tmp()
    truthy(history.save_review(root, "F003", 1, { ["1:1"] = "applied" }))
    truthy(history.save_review(root, "F003", 2, { ["1:1"] = "rejected" }))
    eq({ ["1:1"] = "applied" }, history.load_review(root, "F003", 1))
    eq({ ["1:1"] = "rejected" }, history.load_review(root, "F003", 2))
  end)

  it("JSON hỏng hoặc không phải bảng → {}", function()
    local root = tmp()
    truthy(fsio.write_atomic(dir(root) .. "/0001-review.json", "{hỏng"))
    truthy(fsio.write_atomic(dir(root) .. "/0002-review.json", "42"))
    eq({}, history.load_review(root, "F003", 1))
    eq({}, history.load_review(root, "F003", 2))
  end)

  it("khoá/giá trị lạ bị loại", function()
    local root = tmp()
    truthy(fsio.write_atomic(dir(root) .. "/0001-review.json",
      '{"1:1":"applied","1:2":"pending","1:3":5,"1:4":"rejected"}'))
    eq({ ["1:1"] = "applied", ["1:4"] = "rejected" }, history.load_review(root, "F003", 1))
  end)

  it("tệp review không lẫn vào lượt và không sinh cảnh báo", function()
    local root = tmp()
    local t = { seq = 1, role = "ai", text = "x", status = "ok", ts = 1 }
    truthy(history.save_turn(root, "F003", t))
    truthy(history.save_review(root, "F003", 1, { ["1:1"] = "applied" }))
    local turns, warns = history.load(root, "F003")
    eq({ t }, turns)
    eq({}, warns)
  end)

  it("feature xấu → nil, err", function()
    local root = tmp()
    for _, f in ipairs({ "a/b", "..", "x..y" }) do
      local r, e = history.save_review(root, f, 1, {})
      eq(nil, r)
      truthy(e)
    end
  end)
end)
