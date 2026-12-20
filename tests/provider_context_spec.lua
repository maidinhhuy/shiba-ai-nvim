local ctx = require("shiba.providers.context")

local function reader(files, calls)
  return function(rel)
    calls[#calls + 1] = rel
    local t = files[rel]
    if t == nil then return nil, "enoent" end
    return t
  end
end

local function keys(notes)
  local r = {}
  for _, n in ipairs(notes) do r[#r + 1] = n.key .. ":" .. tostring(n.detail) end
  return r
end

describe("context.is_sensitive", function()
  for _, p in ipairs({
    ".env", ".env.local", "a/.env.prod", "x.pem", "d/y.key", "z.p12", "id_rsa", "id_rsa.pub",
    "id_ed25519", "k.pfx", "credentials", "credentials.json", ".netrc", "home/.ssh/config",
    "a/.aws/credentials", "a/.git/config", ".git/config", ".shiba/x.md", "p/.shiba/y",
  }) do
    it("chặn " .. p, function() truthy(ctx.is_sensitive(p)) end)
  end
  for _, p in ipairs({ "environment.md", "keyboard.lua", "docs/key-notes.md", "src/main.lua", "README.md" }) do
    it("không chặn " .. p, function() falsy(ctx.is_sensitive(p)) end)
  end
end)

describe("context.build", function()
  it("hướng dẫn hệ thống", function()
    local p = ctx.build({ message = "hi", history = {}, root = "/r", read_file = reader({}, {}) })
    truthy(p:find("```diff path=", 1, true))
    truthy(p:find("```new-file path=", 1, true))
    truthy(p:find("KHÔNG có công cụ", 1, true))
    truthy(p:find("hi", 1, true))
  end)

  it("mở rộng @path", function()
    local calls = {}
    local msg = "xem @src/a.lua, và @b.md."
    local p, notes = ctx.build({ message = msg, history = {}, root = "/r",
      read_file = reader({ ["src/a.lua"] = "AAA", ["b.md"] = "BBB" }, calls) })
    truthy(p:find("### Tệp: src/a.lua", 1, true))
    truthy(p:find("AAA", 1, true))
    truthy(p:find("### Tệp: b.md", 1, true))
    truthy(p:find(msg, 1, true))
    eq({ "src/a.lua", "b.md" }, calls)
    eq({}, notes)
  end)

  it("file nhạy cảm bị chặn, không đọc", function()
    local calls = {}
    local p, notes = ctx.build({ message = "@.env và @k/server.pem", history = {}, root = "/r",
      read_file = reader({ [".env"] = "SECRET" }, calls) })
    eq({}, calls)
    falsy(p:find("SECRET", 1, true))
    eq({ "context.blocked:.env", "context.blocked:k/server.pem" }, keys(notes))
  end)

  it("chống thoát", function()
    local calls = {}
    local _, notes = ctx.build({ message = "@../x @/etc/passwd @.git/config @.shiba/a.md @a/../../b",
      history = {}, root = "/r", read_file = reader({}, calls) })
    eq({}, calls)
    eq(5, #notes)
    for _, n in ipairs(notes) do eq("context.blocked", n.key) end
  end)

  it("is_blocked tuỳ chọn", function()
    local calls = {}
    local _, notes = ctx.build({ message = "@a.txt", history = {}, root = "/r",
      read_file = reader({ ["a.txt"] = "x" }, calls), is_blocked = function() return true end })
    eq({}, calls)
    eq({ "context.blocked:a.txt" }, keys(notes))
  end)

  it("đọc lỗi -> missing", function()
    local _, notes = ctx.build({ message = "@nope.lua", history = {}, root = "/r", read_file = reader({}, {}) })
    eq({ "context.missing:nope.lua" }, keys(notes))
  end)

  it("file > 100000 byte bị cắt", function()
    local big = string.rep("a", 150000)
    local p, notes = ctx.build({ message = "@big.txt", history = {}, root = "/r",
      read_file = reader({ ["big.txt"] = big }, {}) })
    eq({ "context.truncated:big.txt" }, keys(notes))
    truthy(#p < 110000)
    truthy(p:find(string.rep("a", 100000), 1, true))
    falsy(p:find(string.rep("a", 100001), 1, true))
  end)

  it("lịch sử: 10 lượt cuối, mỗi lượt ≤ 4000 ký tự", function()
    local h = {}
    for i = 1, 30 do
      h[i] = { role = i % 2 == 1 and "user" or "ai", text = string.format("TURN%02dx", i) }
    end
    h[30].text = "TURN30" .. string.rep("é", 6000)
    local p = ctx.build({ message = "now", history = h, root = "/r", read_file = reader({}, {}) })
    falsy(p:find("TURN20x", 1, true))
    truthy(p:find("TURN21x", 1, true))
    truthy(p:find("TURN30", 1, true))
    truthy(p:find(string.rep("é", 3990), 1, true))
    falsy(p:find(string.rep("é", 4000), 1, true))
  end)

  it("tổng ≤ 200000 byte, cắt lịch sử cũ trước, giữ tin nhắn hiện tại", function()
    local h = {}
    for i = 1, 10 do h[i] = { role = "user", text = "H" .. i .. "Z" .. string.rep("z", 3900) } end
    local files = { ["a.txt"] = string.rep("q", 100000), ["b.txt"] = string.rep("w", 100000) }
    local msg = "@a.txt @b.txt CURRENT-MSG"
    local p = ctx.build({ message = msg, history = h, root = "/r", read_file = reader(files, {}) })
    truthy(#p <= 200000, "size " .. #p)
    truthy(p:find("CURRENT-MSG", 1, true))
    falsy(p:find("H1Z", 1, true))
  end)

  it("lịch sử đầy vẫn ≤ 200000 byte", function()
    local h = {}
    for i = 1, 10 do h[i] = { role = "user", text = string.rep("é", 4000) } end
    local p = ctx.build({ message = "m", history = h, root = "/r", read_file = reader({}, {}) })
    truthy(#p <= 200000)
  end)
end)
