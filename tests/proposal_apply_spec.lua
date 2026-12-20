local A = require("shiba.proposal.apply")
local parser = require("shiba.proposal.parser")

local function new_repo()
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  return vim.uv.fs_realpath(root)
end

local function write(path, data)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  local f = assert(io.open(path, "wb"))
  f:write(data)
  f:close()
end

local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local d = f:read("*a")
  f:close()
  return d
end

local function env(modified)
  return {
    realpath = vim.uv.fs_realpath,
    buf_modified = function() return modified and true or false end,
  }
end

local function blocks(text)
  local r = assert(parser.parse(text))
  return r.blocks
end

local function fence(kind, path, body)
  return "```" .. kind .. " path=" .. path .. "\n" .. body .. "\n```\n"
end

local function nums(n)
  local t = {}
  for i = 1, n do t[#t + 1] = "l" .. i end
  return table.concat(t, "\n") .. "\n"
end

local THREE = "@@ -1,1 +1,1 @@\n-l1\n+L1\n@@ -10,1 +10,1 @@\n-l10\n+L10\n@@ -20,1 +20,1 @@\n-l20\n+L20"

local function leftovers(root)
  return vim.fn.glob(root .. "/**/*.tmp", false, true)
end

describe("proposal.apply.plan", function()
  it("diff + new-file → hai file, hunk pending", function()
    local root = new_repo()
    write(root .. "/a.txt", "x\ny\n")
    local text = fence("diff", "a.txt", "@@ -1,2 +1,2 @@\n x\n-y\n+z")
      .. fence("new-file", "n/b.txt", "p\nq")
      .. fence("mockup-op", "m", "{}")
    local plan = assert(A.plan(root, blocks(text), env()))
    eq(2, #plan.files)
    eq("edit", plan.files[1].kind)
    eq("ok", plan.files[1].status)
    eq(vim.fn.sha256("x\ny\n"), plan.files[1].hash)
    eq("pending", plan.files[1].hunks[1].state)
    eq(1, plan.files[1].hunks[1].added)
    eq(1, plan.files[1].hunks[1].removed)
    eq("new", plan.files[2].kind)
    eq("", plan.files[2].hash)
    eq(2, plan.files[2].hunks[1].added)
    eq("p", plan.files[2].hunks[1].lines[1].text)
  end)

  it("đường dẫn xấu → lỗi cả lượt, không ghi", function()
    local root = new_repo()
    write(root .. "/a.txt", "x\n")
    for _, p in ipairs({ "../x", ".git/config", ".shiba/x" }) do
      local text = fence("diff", "a.txt", "@@ -1 +1 @@\n-x\n+y") .. fence("new-file", p, "z")
      local plan, err = A.plan(root, blocks(text), env())
      eq(nil, plan)
      eq("proposal.path", err.code)
    end
    eq("x\n", read(root .. "/a.txt"))
  end)

  it("hai khối cùng path gộp hunk", function()
    local root = new_repo()
    write(root .. "/a.txt", nums(20))
    local text = fence("diff", "a.txt", "@@ -1 +1 @@\n-l1\n+L1") .. fence("diff", "a.txt", "@@ -5 +5 @@\n-l5\n+L5")
    local plan = assert(A.plan(root, blocks(text), env()))
    eq(1, #plan.files)
    eq(2, #plan.files[1].hunks)
    eq(2, plan.files[1].hunks[2].index)
  end)

  it("diff sai định dạng → file stale, file khác ok", function()
    local root = new_repo()
    write(root .. "/a.txt", "x\n")
    write(root .. "/b.txt", "x\n")
    local text = fence("diff", "a.txt", "@@ -1 +1 @@\n-x\n?bad") .. fence("diff", "b.txt", "@@ -1 +1 @@\n-x\n+y")
    local plan = assert(A.plan(root, blocks(text), env()))
    eq("stale", plan.files[1].status)
    eq("diff.err.bad_diff", plan.files[1].reason_key)
    eq("ok", plan.files[2].status)
  end)

  it("file edit không tồn tại → stale; new đã tồn tại → stale exists", function()
    local root = new_repo()
    write(root .. "/e.txt", "old\n")
    local text = fence("diff", "missing.txt", "@@ -1 +1 @@\n-x\n+y") .. fence("new-file", "e.txt", "n")
    local plan = assert(A.plan(root, blocks(text), env()))
    eq("stale", plan.files[1].status)
    eq("diff.err.no_match", plan.files[1].reason_key)
    eq("stale", plan.files[2].status)
    eq("diff.err.exists", plan.files[2].reason_key)
    eq({}, A.pending(plan))
  end)
end)

describe("proposal.apply.accept", function()
  local function setup3()
    local root = new_repo()
    write(root .. "/a.txt", nums(25))
    local plan = assert(A.plan(root, blocks(fence("diff", "a.txt", THREE)), env()))
    return root, plan
  end

  it("áp hunk 1 → chỉ đổi hunk 1, không sót .tmp", function()
    local root, plan = setup3()
    eq(true, A.accept(plan, 1, 1, env()))
    local expect = nums(25):gsub("l1\n", "L1\n", 1)
    eq(expect, read(root .. "/a.txt"))
    eq("applied", plan.files[1].hunks[1].state)
    eq("pending", plan.files[1].hunks[2].state)
    eq("pending", plan.files[1].hunks[3].state)
    eq({}, leftovers(root))
  end)

  it("thứ tự bất kỳ dù độ dài file đổi", function()
    local root = new_repo()
    write(root .. "/a.txt", nums(25))
    local body = "@@ -1,1 +1,3 @@\n-l1\n+A\n+B\n+C\n@@ -10,1 +12,1 @@\n-l10\n+L10\n@@ -20,1 +22,1 @@\n-l20\n+L20"
    local plan = assert(A.plan(root, blocks(fence("diff", "a.txt", body)), env()))
    eq(true, A.accept(plan, 1, 3, env()))
    eq(true, A.accept(plan, 1, 1, env()))
    eq(true, A.accept(plan, 1, 2, env()))
    local lines = vim.split(read(root .. "/a.txt"), "\n", { plain = true })
    eq("A", lines[1])
    eq("L10", lines[12])
    eq("L20", lines[22])
    eq(27, #lines - 1)
  end)

  it("reject rồi accept → diff.err.state", function()
    local root, plan = setup3()
    eq(true, A.reject(plan, 1, 2))
    local ok, err = A.accept(plan, 1, 2, env())
    eq(nil, ok)
    eq("diff.err.state", err.key)
    eq(nums(25), read(root .. "/a.txt"))
    -- applied rồi accept lại
    eq(true, A.accept(plan, 1, 1, env()))
    local _, e2 = A.accept(plan, 1, 1, env())
    eq("diff.err.state", e2.key)
  end)

  it("giữ nguyên quyền file", function()
    local root, plan = setup3()
    vim.uv.fs_chmod(root .. "/a.txt", tonumber("600", 8))
    eq(true, A.accept(plan, 1, 1, env()))
    eq(tonumber("600", 8), vim.uv.fs_stat(root .. "/a.txt").mode % 4096)
  end)

  it("giữ CRLF và newline cuối", function()
    local root = new_repo()
    write(root .. "/c.txt", "a\r\nb\r\nc\r\n")
    write(root .. "/n.txt", "a\nb\nc")
    local text = fence("diff", "c.txt", "@@ -2 +2 @@\n-b\n+B") .. fence("diff", "n.txt", "@@ -2 +2 @@\n-b\n+B")
    local plan = assert(A.plan(root, blocks(text), env()))
    eq(true, A.accept(plan, 1, 1, env()))
    eq(true, A.accept(plan, 2, 1, env()))
    eq("a\r\nB\r\nc\r\n", read(root .. "/c.txt"))
    eq("a\nB\nc", read(root .. "/n.txt"))
  end)

  it("no_eol_new bỏ newline cuối", function()
    local root = new_repo()
    write(root .. "/a.txt", "a\nb\n")
    local body = "@@ -2 +2 @@\n-b\n+B\n\\ No newline at end of file"
    local plan = assert(A.plan(root, blocks(fence("diff", "a.txt", body)), env()))
    eq(true, A.accept(plan, 1, 1, env()))
    eq("a\nB", read(root .. "/a.txt"))
  end)

  it("sửa tay giữa chừng → changed, stale, không ghi", function()
    local root, plan = setup3()
    write(root .. "/a.txt", nums(25) .. "extra\n")
    local ok, err = A.accept(plan, 1, 1, env())
    eq(nil, ok)
    eq("diff.err.changed", err.key)
    eq(nums(25) .. "extra\n", read(root .. "/a.txt"))
    for _, h in ipairs(plan.files[1].hunks) do eq("stale", h.state) end
    eq({ applied = 0, rejected = 0, stale = 3, pending = 0 }, A.counts(plan))
  end)

  it("buffer đang sửa → buffer_modified, không ghi", function()
    local root, plan = setup3()
    local ok, err = A.accept(plan, 1, 1, env(true))
    eq(nil, ok)
    eq("diff.err.buffer_modified", err.key)
    eq(nums(25), read(root .. "/a.txt"))
    eq("stale", plan.files[1].hunks[1].state)
  end)

  it("new-file tạo thư mục cha", function()
    local root = new_repo()
    local plan = assert(A.plan(root, blocks(fence("new-file", "d/e/f.txt", "p\nq")), env()))
    eq(true, A.accept(plan, 1, 1, env()))
    eq("p\nq\n", read(root .. "/d/e/f.txt"))
    eq("applied", plan.files[1].hunks[1].state)
    eq({}, leftovers(root))
  end)

  it("new-file bị tạo ngoài tay → exists, không ghi đè", function()
    local root = new_repo()
    local plan = assert(A.plan(root, blocks(fence("new-file", "f.txt", "p")), env()))
    write(root .. "/f.txt", "mine\n")
    local ok, err = A.accept(plan, 1, 1, env())
    eq(nil, ok)
    eq("diff.err.exists", err.key)
    eq("mine\n", read(root .. "/f.txt"))
  end)

  it("symlink trỏ ra ngoài repo bị từ chối", function()
    local root = new_repo()
    local outside = new_repo() .. "/out.txt"
    write(outside, "x\ny\n")
    write(root .. "/a.txt", "x\ny\n")
    local plan = assert(A.plan(root, blocks(fence("diff", "a.txt", "@@ -1,2 +1,2 @@\n x\n-y\n+z")), env()))
    vim.uv.fs_unlink(root .. "/a.txt")
    assert(vim.uv.fs_symlink(outside, root .. "/a.txt"))
    local ok, err = A.accept(plan, 1, 1, env())
    eq(nil, ok)
    eq("proposal.path", err.code)
    eq("x\ny\n", read(outside))
  end)
end)

describe("proposal.apply.needs_confirm", function()
  local function nc(path, text)
    local root = new_repo()
    write(root .. "/" .. path, "# Title\ncommands:\n  - a\nallowed_write:\n  - x\n")
    local plan = assert(A.plan(root, blocks(fence("diff", path, text)), env()))
    return plan.files[1].hunks[1].needs_confirm
  end

  it("TASK file: thêm lệnh dưới commands: → true", function()
    eq(true, nc("tasks/TASK-001.md", "@@ -2,2 +2,3 @@\n commands:\n   - a\n+    - \"make test\""))
  end)

  it("TASK file: allowed_write → true", function()
    eq(true, nc("tasks/TASK-001.md", "@@ -4,2 +4,2 @@\n allowed_write:\n-  - x\n+  - y"))
  end)

  it("TASK file: sửa tiêu đề → false", function()
    eq(false, nc("tasks/TASK-001.md", "@@ -1 +1 @@\n-# Title\n+# New"))
  end)

  it("file khác tên chứa verification → false", function()
    eq(false, nc("docs/x.md", "@@ -1 +1 @@\n-# Title\n+# verification"))
  end)
end)

describe("proposal.apply states", function()
  it("export/restore vòng tròn và counts", function()
    local root = new_repo()
    write(root .. "/a.txt", nums(25))
    local text = fence("diff", "a.txt", THREE)
    local plan = assert(A.plan(root, blocks(text), env()))
    eq({ applied = 0, rejected = 0, stale = 0, pending = 3 }, A.counts(plan))
    eq(true, A.accept(plan, 1, 1, env()))
    eq(true, A.reject(plan, 1, 3))
    eq({ applied = 1, rejected = 1, stale = 0, pending = 1 }, A.counts(plan))
    eq({ { 1, 2 } }, A.pending(plan))
    local map = A.export_states(plan)
    eq({ ["1:1"] = "applied", ["1:3"] = "rejected" }, map)

    local plan2 = assert(A.plan(root, blocks(text), env()))
    A.restore_states(plan2, map)
    eq({ applied = 1, rejected = 1, stale = 0, pending = 1 }, A.counts(plan2))
    eq({ { 1, 2 } }, A.pending(plan2))
    -- applied không ghi lại đĩa: hunk 2 vẫn áp được
    eq(true, A.accept(plan2, 1, 2, env()))
  end)
end)
