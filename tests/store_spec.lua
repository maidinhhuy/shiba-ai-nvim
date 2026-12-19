local fsio = require("shiba.store.fsio")
local state = require("shiba.store.state")

local function tmp() return vim.fn.tempname() end

describe("fsio", function()
  it("write_atomic tạo thư mục cha, đọc lại được, không để .tmp", function()
    local p = tmp() .. "/a/b/f.txt"
    truthy(fsio.write_atomic(p, "hello"))
    eq("hello", fsio.read(p))
    eq(0, vim.fn.filereadable(p .. ".tmp"))
    truthy(fsio.write_atomic(p, "world"))
    eq("world", fsio.read(p))
    eq(0, vim.fn.filereadable(p .. ".tmp"))
  end)
  it("read file không tồn tại trả lỗi", function()
    local d, e = fsio.read(tmp())
    eq(nil, d)
    eq("ENOENT", e.code)
    truthy(e.key)
  end)
end)

describe("state", function()
  local function write(root, content)
    truthy(fsio.write_atomic(root .. "/F001/state.json", content))
  end
  it("new hợp lệ và có 6 Bước pending", function()
    local st = state.new("p1")
    truthy(state.validate(st))
    for _, n in ipairs({ "mockup", "prd", "design", "tasks", "harness", "acceptance" }) do
      eq("pending", st.steps[n].status)
    end
  end)
  it("save rồi load vòng tròn", function()
    local root = tmp()
    local st = state.new("p1")
    st.steps.mockup = { status = "approved", fingerprint = "abc" }
    st.waived = { x = true }
    truthy(state.save(root, "F001", st))
    eq(0, vim.fn.filereadable(root .. "/F001/state.json.tmp"))
    local got, e = state.load(root, "F001")
    eq(nil, e)
    eq(st, got)
  end)
  it("state.new lưu rồi load được (waived rỗng)", function()
    local root = tmp()
    truthy(state.save(root, "F001", state.new("p")))
    local got = state.load(root, "F001")
    eq("p", got.project_id)
    eq({}, got.waived)
  end)
  it("JSON hỏng → error.state.schema", function()
    local root = tmp()
    write(root, "{not json")
    local st, e = state.load(root, "F001")
    eq(nil, st)
    eq("error.state.schema", e.key)
    truthy(e.code)
  end)
  it("sai schema → error.state.schema", function()
    local root = tmp()
    local bad = {
      '{"schema_version":2,"project_id":"p","steps":{},"waived":{}}',
      '{"project_id":"p","steps":{},"waived":{}}',
      '{"schema_version":1,"steps":{},"waived":{}}',
      '{"schema_version":1,"project_id":5,"steps":{},"waived":{}}',
      '{"schema_version":1,"project_id":"p","waived":{}}',
      '{"schema_version":1,"project_id":"p","steps":{}}',
      '{"schema_version":1,"project_id":"p","steps":{"prd":{"status":"zzz"}},"waived":{}}',
      '{"schema_version":1,"project_id":"p","steps":{"prd":{"status":"pending","fingerprint":1}},"waived":{}}',
      "[]",
    }
    for _, c in ipairs(bad) do
      write(root, c)
      local st, e = state.load(root, "F001")
      eq(nil, st, c)
      eq("error.state.schema", e.key, c)
    end
  end)
  it("save từ chối state sai và không ghi file", function()
    local root = tmp()
    local ok, e = state.save(root, "F001", { schema_version = 1 })
    eq(nil, ok)
    eq("error.state.schema", e.key)
    eq(0, vim.fn.filereadable(root .. "/F001/state.json"))
  end)
  it("load thiếu file trả lỗi có key", function()
    local st, e = state.load(tmp(), "F001")
    eq(nil, st)
    truthy(e.key)
  end)
end)
