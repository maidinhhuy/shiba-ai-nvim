local V = require("shiba.proposal.validate")

local function fake(p) return p end -- realpath giả: mọi đường dẫn "tồn tại", giữ nguyên
local function d(path) return { { kind = "diff", path = path, body = "" } } end

local function bad(path, key)
  local ok, e = V.check(d(path), "/repo", fake)
  eq(false, ok)
  eq("proposal.path", e.code)
  eq(key, e.key)
  eq(path, e.detail)
end

describe("proposal.validate", function()
  it("đường dẫn hợp lệ", function()
    eq(true, (V.check(d("lua/a.lua"), "/repo", fake)))
    eq(true, (V.check({ { kind = "new-file", path = "docs/x.md", body = "" } }, "/repo", fake)))
  end)

  it("rỗng / tuyệt đối / ..", function()
    bad("", "proposal.err.path_outside")
    bad("/etc/passwd", "proposal.err.path_outside")
    bad("../x", "proposal.err.path_outside")
    bad("a/../../x", "proposal.err.path_outside")
  end)

  it(".git và .shiba bị cấm", function()
    bad(".git/config", "proposal.err.path_forbidden")
    bad(".shiba/state.json", "proposal.err.path_forbidden")
    bad("./.git/hooks/x", "proposal.err.path_forbidden")
  end)

  it("a/./.git/x không bị chặn nhầm", function()
    eq(true, (V.check(d("a/./.git/x"), "/repo", fake)))
  end)

  it("mockup-op bị bỏ qua", function()
    eq(true, (V.check({ { kind = "mockup-op", body = "x" } }, "/repo", fake)))
  end)

  it("một khối xấu trong nhiều khối", function()
    local blocks = { d("lua/a.lua")[1], d("../evil")[1], d("docs/x.md")[1] }
    local ok, e = V.check(blocks, "/repo", fake)
    eq(false, ok)
    eq("../evil", e.detail)
  end)

  it("realpath thật: symlink ra ngoài và new-file thư mục chưa có", function()
    local base = vim.fn.tempname()
    local root, outside = base .. "/repo", base .. "/outside"
    vim.fn.mkdir(root .. "/sub", "p")
    vim.fn.mkdir(outside, "p")
    vim.uv.fs_symlink(outside, root .. "/link")
    vim.uv.fs_symlink(root .. "/sub", root .. "/inlink")
    local rp = vim.uv.fs_realpath
    local ok, e = V.check(d("link/x.lua"), root, rp)
    eq(false, ok)
    eq("proposal.err.path_outside", e.key)
    ok, e = V.check({ { kind = "new-file", path = "link/new/x.lua", body = "" } }, root, rp)
    eq(false, ok)
    eq("proposal.err.path_outside", e.key)
    eq(true, (V.check({ { kind = "new-file", path = "new/dir/x.lua", body = "" } }, root, rp)))
    eq(true, (V.check(d("inlink/x.lua"), root, rp)))
    vim.fn.delete(base, "rf")
  end)
end)
