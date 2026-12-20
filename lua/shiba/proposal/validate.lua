-- Kiểm allow-list đường dẫn của khối đề xuất. Thuần: realpath do người gọi bơm vào.
local M = {}

local function fail(key, path)
  return false, { code = "proposal.path", key = key, detail = path }
end

-- Chuẩn hoá: bỏ thành phần rỗng và ".". Trả về danh sách thành phần, hoặc nil, key nếu sai.
local function normalize(path)
  if type(path) ~= "string" or path == "" then return nil, "proposal.err.path_outside" end
  if path:sub(1, 1) == "/" or path:sub(1, 1) == "\\" or path:match("^%a:[/\\]") then
    return nil, "proposal.err.path_outside"
  end
  local parts = {}
  for comp in path:gsub("\\", "/"):gmatch("[^/]+") do
    if comp == ".." then return nil, "proposal.err.path_outside" end
    if comp ~= "." then parts[#parts + 1] = comp end
  end
  if #parts == 0 then return nil, "proposal.err.path_outside" end
  if parts[1] == ".git" or parts[1] == ".shiba" then return nil, "proposal.err.path_forbidden" end
  return parts
end

-- realpath của đường dẫn, hoặc của cha gần nhất tồn tại (new-file chưa có).
local function resolve(realpath, full)
  local p = full
  while p and p ~= "" and p ~= "/" do
    local r = realpath(p)
    if r then return r end
    p = p:match("^(.*)/[^/]*$")
  end
  return realpath("/")
end

local function inside(real, base)
  if base == "/" then return true end
  return real == base or real:sub(1, #base + 1) == base .. "/"
end

function M.check(blocks, root, realpath)
  local rroot = realpath(root)
  for _, b in ipairs(blocks or {}) do
    if b.kind == "diff" or b.kind == "new-file" then
      local parts, key = normalize(b.path)
      if not parts then return fail(key, b.path) end
      if not rroot then return fail("proposal.err.path_outside", b.path) end
      local real = resolve(realpath, root .. "/" .. table.concat(parts, "/"))
      if not real or not inside(real, rroot) then
        return fail("proposal.err.path_outside", b.path)
      end
      local rel = real:sub(#rroot + 2)
      local first = rel:match("^[^/]+")
      if first == ".git" or first == ".shiba" then
        return fail("proposal.err.path_forbidden", b.path)
      end
    end
  end
  return true
end

return M
