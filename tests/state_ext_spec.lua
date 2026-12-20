local state = require("shiba.store.state")
local fsio = require("shiba.store.fsio")

local function full()
  local st = state.new("")
  st.title, st.slug, st.created_at = "T", "t", 1700000000
  st.steps.prd = { status = "approved", fingerprint = "x", approved_at = 5 }
  st.steps.design = { status = "stale", stale_reason = "drift" }
  return st
end

describe("state mở rộng", function()
  it("state đủ trường mới hợp lệ, project_id rỗng ok", function()
    truthy(state.validate(full()))
  end)
  it("trường sai kiểu bị từ chối", function()
    local function bad(mut)
      local st = full()
      mut(st)
      local ok, e = state.validate(st)
      eq(nil, ok)
      eq("error.state.schema", e.key)
    end
    bad(function(s) s.title = 1 end)
    bad(function(s) s.slug = {} end)
    bad(function(s) s.created_at = "x" end)
    bad(function(s) s.steps.design.stale_reason = "x" end)
    bad(function(s) s.steps.prd.approved_at = "x" end)
  end)
  it("state cũ không trường mới vẫn load/save", function()
    local root = vim.fn.tempname()
    truthy(state.save(root, "F001", state.new("p")))
    truthy(state.load(root, "F001"))
  end)
  it("vòng tròn giữ nguyên trường mới", function()
    local root = vim.fn.tempname()
    local st = full()
    truthy(state.save(root, "F001", st))
    eq(st, state.load(root, "F001"))
    truthy(fsio.read(root .. "/F001/state.json"))
  end)
end)
