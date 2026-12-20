-- Quản lý Feature trên đĩa: mã, slug, tạo, danh sách, Feature hiện hành.
local fsio = require("shiba.store.fsio")
local state = require("shiba.store.state")
local feature = require("shiba.core.feature")

local M = {}

local MAX_SLUG = 40
local GITIGNORE = "chat/\nsnapshots/\nlog/\ncurrent\n"

local FOLD = {
  a = "àáảãạăằắẳẵặâầấẩẫậ",
  e = "èéẻẽẹêềếểễệ",
  i = "ìíỉĩị",
  o = "òóỏõọôồốổỗộơờớởỡợ",
  u = "ùúủũụưừứửữự",
  y = "ỳýỷỹỵ",
  d = "đ",
}
local MAP = {}
for base, chars in pairs(FOLD) do
  for _, ch in ipairs(vim.fn.split(chars, "\\zs")) do
    MAP[ch] = base
    MAP[vim.fn.toupper(ch)] = base
  end
end

function M.slugify(title)
  local out = {}
  for _, ch in ipairs(vim.fn.split(tostring(title or ""), "\\zs")) do
    out[#out + 1] = MAP[ch] or ch
  end
  local s = table.concat(out):lower():gsub("[^a-z0-9]", "-"):gsub("%-+", "-")
  s = s:gsub("^%-", ""):gsub("%-$", "")
  if #s > MAX_SLUG then s = s:sub(1, MAX_SLUG):gsub("%-$", "") end
  if s == "" then return "feature" end
  return s
end

local function dirs_of(path)
  local names = {}
  local h = vim.uv.fs_scandir(path)
  if not h then return names end
  while true do
    local name, t = vim.uv.fs_scandir_next(h)
    if not name then break end
    if t == "directory" or t == nil then names[#names + 1] = name end
  end
  table.sort(names)
  return names
end

local function valid_id(id)
  return type(id) == "string" and id:match("^F%d%d%d$") ~= nil
end

local function shiba_dir(root) return vim.fs.joinpath(root, ".shiba") end

function M.next_id(root)
  local max = 0
  for _, name in ipairs(dirs_of(vim.fs.joinpath(root, "docs", "features"))) do
    local n = name:match("^F(%d%d%d)%-")
    if n then max = math.max(max, tonumber(n)) end
  end
  for _, name in ipairs(dirs_of(shiba_dir(root))) do
    local n = name:match("^F(%d%d%d)$")
    if n then max = math.max(max, tonumber(n)) end
  end
  return string.format("F%03d", max + 1)
end

function M.feature_dir(root, id)
  if not valid_id(id) then return nil end
  for _, name in ipairs(dirs_of(vim.fs.joinpath(root, "docs", "features"))) do
    if name:sub(1, 5) == id .. "-" then return "docs/features/" .. name end
  end
  return nil
end

function M.get_current(root)
  local data = fsio.read(vim.fs.joinpath(shiba_dir(root), "current"))
  if not data then return nil end
  local id = vim.trim(data)
  if not valid_id(id) then return nil end
  if not state.load(shiba_dir(root), id) then return nil end
  return id
end

function M.set_current(root, id)
  if not valid_id(id) then
    return nil, { code = "EINVAL", key = "feature.err.id", detail = tostring(id) }
  end
  local st, e = state.load(shiba_dir(root), id)
  if not st then
    return nil, { code = "EINVAL", key = "feature.err.id", detail = e and e.detail or tostring(id) }
  end
  return fsio.write_atomic(vim.fs.joinpath(shiba_dir(root), "current"), id)
end

function M.create(root, title)
  if type(title) ~= "string" or vim.trim(title) == "" then
    return nil, { code = "EINVAL", key = "feature.err.title" }
  end
  title = vim.trim(title)
  local id = M.next_id(root)
  local slug = M.slugify(title)
  local rel = "docs/features/" .. id .. "-" .. slug
  local abs = vim.fs.joinpath(root, rel)
  if vim.fn.mkdir(abs, "p") == 0 and vim.fn.isdirectory(abs) == 0 then
    return nil, { code = "EIO", key = "error.fsio.eio", detail = "cannot create " .. abs }
  end
  local st = feature.init(state.new(""))
  st.title, st.slug, st.created_at = title, slug, os.time()
  local ok, e = state.save(shiba_dir(root), id, st)
  if not ok then return nil, e end
  local gi = vim.fs.joinpath(shiba_dir(root), ".gitignore")
  if not vim.uv.fs_stat(gi) then
    local wok, werr = fsio.write_atomic(gi, GITIGNORE)
    if not wok then return nil, werr end
  end
  local sok, serr = M.set_current(root, id)
  if not sok then return nil, serr end
  return { id = id, slug = slug, title = title, dir = rel }
end

function M.list(root)
  local items, warnings = {}, {}
  for _, name in ipairs(dirs_of(shiba_dir(root))) do
    if valid_id(name) then
      local st, e = state.load(shiba_dir(root), name)
      if st then
        items[#items + 1] = {
          id = name, slug = st.slug, title = st.title,
          current_step = feature.current_step(st), closed = feature.is_closed(st),
        }
      elseif e and e.code ~= "ENOENT" then
        warnings[#warnings + 1] = { key = "error.state.schema", detail = name }
      end
    end
  end
  return items, warnings
end

return M
