-- Lưu/phục hồi lịch sử chat: <root>/chat/<feature>/NNNN-<role>.md
-- Dòng đầu: <!-- shiba status=<s> ts=<n> -->, sau đó là văn bản nguyên vẹn.
local fsio = require("shiba.store.fsio")

local M = {}

local ROLES = { user = true, ai = true }
local STATUSES = { ok = true, error = true, stopped = true, timeout = true }

local function bad(code, detail)
  return nil, { code = code, key = "error.unknown", detail = detail }
end

local function is_int(n)
  return type(n) == "number" and n % 1 == 0
end

local function valid_feature(feature)
  return type(feature) == "string" and feature ~= ""
    and not feature:find("/", 1, true)
    and not feature:find("\\", 1, true)
    and not feature:find("..", 1, true)
end

local function chat_dir(root, feature)
  return root .. "/chat/" .. feature
end

function M.save_turn(root, feature, turn)
  if type(root) ~= "string" or root == "" then return bad("chat.bad_root", root) end
  if not valid_feature(feature) then return bad("chat.bad_feature", feature) end
  if type(turn) ~= "table" or not is_int(turn.seq) or turn.seq < 0
    or not ROLES[turn.role] or type(turn.text) ~= "string"
    or not STATUSES[turn.status] or not is_int(turn.ts) then
    return bad("chat.bad_turn", vim.inspect(turn))
  end
  local path = string.format("%s/%04d-%s.md", chat_dir(root, feature), turn.seq, turn.role)
  local header = string.format("<!-- shiba status=%s ts=%d -->", turn.status, turn.ts)
  return fsio.write_atomic(path, header .. "\n" .. turn.text)
end

local function parse(name, data)
  local seq, role = name:match("^(%d%d%d%d+)%-(%a+)%.md$")
  if not seq or not ROLES[role] then return nil end
  local header, text = data:match("^([^\n]*)\n(.*)$")
  if not header then header, text = data, "" end
  local status, ts = header:match("^<!%-%- shiba status=(%a+) ts=(%d+) %-%->$")
  if not status or not STATUSES[status] then return nil end
  return { seq = tonumber(seq), role = role, text = text, status = status, ts = tonumber(ts) }
end

function M.load(root, feature)
  local turns, warnings = {}, {}
  if type(root) ~= "string" or not valid_feature(feature) then return turns, warnings end
  local dir = chat_dir(root, feature)
  for _, path in ipairs(vim.fn.glob(dir .. "/*", false, true)) do
    local name = vim.fs.basename(path)
    local data = fsio.read(path)
    local turn = data and parse(name, data) or nil
    if name:match("^%d%d%d%d+%-review%.json$") then
      -- tệp trạng thái duyệt, không phải lượt: bỏ qua im lặng
    elseif turn then
      turns[#turns + 1] = turn
    else
      warnings[#warnings + 1] = { key = "chat.restore.skipped", detail = name }
    end
  end
  table.sort(turns, function(a, b)
    if a.seq ~= b.seq then return a.seq < b.seq end
    return a.role == "user" and b.role ~= "user" -- cùng seq: user trước ai
  end)
  return turns, warnings
end

local REVIEW_VALUES = { applied = true, rejected = true }

local function review_path(root, feature, seq)
  return string.format("%s/%04d-review.json", chat_dir(root, feature), seq)
end

function M.save_review(root, feature, seq, map)
  if type(root) ~= "string" or root == "" then return bad("chat.bad_root", root) end
  if not valid_feature(feature) then return bad("chat.bad_feature", feature) end
  if not is_int(seq) or seq < 0 or type(map) ~= "table" then
    return bad("chat.bad_turn", vim.inspect(seq))
  end
  local clean, any = {}, false
  for k, v in pairs(map) do
    if type(k) == "string" and REVIEW_VALUES[v] then
      clean[k] = v
      any = true
    end
  end
  local json = any and vim.json.encode(clean) or "{}"
  return fsio.write_atomic(review_path(root, feature, seq), json)
end

function M.load_review(root, feature, seq)
  local out = {}
  if type(root) ~= "string" or not valid_feature(feature) or not is_int(seq) then return out end
  local data = fsio.read(review_path(root, feature, seq))
  if not data then return out end
  local ok, t = pcall(vim.json.decode, data)
  if not ok or type(t) ~= "table" then return out end
  for k, v in pairs(t) do
    if type(k) == "string" and REVIEW_VALUES[v] then out[k] = v end
  end
  return out
end

function M.next_seq(turns)
  local max = 0
  for _, t in ipairs(turns or {}) do
    if t.seq > max then max = t.seq end
  end
  return max + 1
end

return M
