-- Chặn khoá thô: mọi khoá i18n dùng trong mã phải có ở cả vi và en.
local tables = {
  vi = require("shiba.i18n.vi"),
  en = require("shiba.i18n.en"),
}

local PATTERNS = {
  't%("([%w_%.]+)"',
  'key%s*=%s*"([%w_%.]+)"',
}

local function used_keys()
  local keys = {}
  local files = vim.fn.glob("lua/shiba/**/*.lua", false, true)
  for _, f in ipairs(files) do
    if not f:find("lua/shiba/i18n/vi.lua", 1, true) and not f:find("lua/shiba/i18n/en.lua", 1, true) then
      local text = table.concat(vim.fn.readfile(f), "\n")
      for _, pat in ipairs(PATTERNS) do
        for k in text:gmatch(pat) do
          if k:find(".", 1, true) and k:sub(-1) ~= "." then keys[k] = true end
        end
      end
    end
  end
  return keys
end

describe("i18n keys", function()
  it("mọi khoá dùng trong mã có ở cả vi và en", function()
    local used = used_keys()
    truthy(next(used), "không rút được khoá nào")
    local missing = {}
    for k in pairs(used) do
      for loc, tbl in pairs(tables) do
        if tbl[k] == nil then missing[#missing + 1] = loc .. ":" .. k end
      end
    end
    table.sort(missing)
    eq({}, missing)
  end)

  it("không giá trị nào bằng chính khoá của nó", function()
    for loc, tbl in pairs(tables) do
      for k, v in pairs(tbl) do
        if v == k then error(loc .. " có giá trị thô cho khoá " .. k) end
      end
    end
  end)
end)
