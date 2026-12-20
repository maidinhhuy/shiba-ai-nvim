-- Dựng prompt cho một lượt chat. Thuần: không đọc đĩa (read_file được bơm vào).
local M = {}

M.MAX_HISTORY_TURNS = 10
M.MAX_TURN_CHARS = 4000
M.MAX_FILE_BYTES = 100000
M.MAX_TOTAL_BYTES = 200000

local SYSTEM = table.concat({
  "Bạn là trợ lý lập trình chạy bên trong Neovim. Trả lời bằng tiếng Việt, ngắn gọn.",
  "Bạn KHÔNG có công cụ nào: không đọc/ghi file, không chạy lệnh. Chỉ dùng nội dung được cung cấp bên dưới.",
  "Khi muốn sửa một file có sẵn, trả một khối mã mở bằng ```diff path=<relpath> chứa unified diff, đóng bằng ```.",
  "Khi muốn tạo file mới, trả một khối mở bằng ```new-file path=<relpath> chứa toàn bộ nội dung, đóng bằng ```.",
  "<relpath> là đường dẫn tương đối so với thư mục gốc dự án, không dùng `..` hay đường dẫn tuyệt đối.",
}, "\n")

local SENSITIVE_BASE = {
  "^%.env$", "^%.env%.", "%.pem$", "%.key$", "%.p12$", "%.pfx$",
  "^id_rsa", "^id_ed25519", "^credentials", "^%.netrc$",
}
local SENSITIVE_DIRS = { "/.ssh/", "/.aws/", "/.git/", "/.shiba/" }

--- Đường dẫn tương đối có nhạy cảm không.
function M.is_sensitive(relpath)
  if type(relpath) ~= "string" then return false end
  local p = relpath:gsub("\\", "/")
  local base = p:match("([^/]*)$")
  for _, pat in ipairs(SENSITIVE_BASE) do
    if base:find(pat) then return true end
  end
  local withroot = "/" .. p
  for _, d in ipairs(SENSITIVE_DIRS) do
    if withroot:find(d, 1, true) then return true end
  end
  return false
end

-- Đường dẫn thoát khỏi root.
local function escapes(p)
  if p:sub(1, 1) == "/" or p:match("^%a:[/\\]") or p:sub(1, 1) == "~" then return true end
  local q = p:gsub("\\", "/") .. "/"
  for seg in q:gmatch("([^/]*)/") do
    if seg == ".." then return true end
  end
  return false
end

local function cut_bytes(s, n)
  if #s <= n then return s end
  local cut = s:sub(1, n)
  -- bỏ ký tự UTF-8 dang dở ở cuối
  local i = #cut
  while i > 0 do
    local b = cut:byte(i)
    if b < 0x80 then break end
    if b >= 0xC0 then
      local need = b >= 0xF0 and 4 or (b >= 0xE0 and 3 or 2)
      if #cut - i + 1 < need then cut = cut:sub(1, i - 1) end
      break
    end
    i = i - 1
  end
  return cut
end

local function cut_chars(s, n)
  if vim.fn.strchars(s) <= n then return s end
  return vim.fn.strcharpart(s, 0, n)
end

local function extract_paths(message)
  local paths, seen = {}, {}
  for tok in (" " .. message):gmatch("%s@(%S+)") do
    local p = tok:gsub("[%.,;:%)]+$", "")
    if p ~= "" and not seen[p] then
      seen[p] = true
      paths[#paths + 1] = p
    end
  end
  return paths
end

local function attach(args, notes)
  local blocks = {}
  for _, path in ipairs(extract_paths(args.message or "")) do
    local rel = path:gsub("^%./", "")
    local blocked = escapes(rel) or M.is_sensitive(rel)
      or (args.is_blocked and args.is_blocked(rel)) or false
    if blocked then
      notes[#notes + 1] = { key = "context.blocked", detail = path }
    else
      local text = args.read_file(rel)
      if type(text) ~= "string" then
        notes[#notes + 1] = { key = "context.missing", detail = path }
      else
        if #text > M.MAX_FILE_BYTES then
          text = cut_bytes(text, M.MAX_FILE_BYTES)
          notes[#notes + 1] = { key = "context.truncated", detail = path }
        end
        blocks[#blocks + 1] = { path = path, text = text }
      end
    end
  end
  return blocks
end

local function render_files(blocks)
  local out = {}
  for _, b in ipairs(blocks) do
    out[#out + 1] = "### Tệp: " .. b.path .. "\n```\n" .. b.text .. "\n```"
  end
  return table.concat(out, "\n\n")
end

local function render_turn(t)
  local who = t.role == "ai" and "Trợ lý" or "Người dùng"
  return who .. ": " .. cut_chars(t.text or "", M.MAX_TURN_CHARS)
end

--- build(args) -> prompt, notes
function M.build(args)
  local notes = {}
  local blocks = attach(args, notes)
  local history = {}
  local src = args.history or {}
  for i = math.max(1, #src - M.MAX_HISTORY_TURNS + 1), #src do
    history[#history + 1] = render_turn(src[i])
  end
  local current = "## Tin nhắn hiện tại\n" .. (args.message or "")

  local function assemble()
    local parts = { SYSTEM }
    local files = render_files(blocks)
    if files ~= "" then parts[#parts + 1] = "## Tệp đính kèm\n" .. files end
    if #history > 0 then parts[#parts + 1] = "## Lịch sử\n" .. table.concat(history, "\n\n") end
    parts[#parts + 1] = current
    return table.concat(parts, "\n\n")
  end

  local prompt = assemble()
  -- Cắt lịch sử cũ trước.
  while #prompt > M.MAX_TOTAL_BYTES and #history > 0 do
    table.remove(history, 1)
    prompt = assemble()
  end
  -- Vẫn quá: cắt bớt tệp đính kèm từ cuối, tin nhắn hiện tại giữ nguyên.
  local i = #blocks
  while #prompt > M.MAX_TOTAL_BYTES and i > 0 do
    local excess = #prompt - M.MAX_TOTAL_BYTES
    local b = blocks[i]
    b.text = cut_bytes(b.text, math.max(0, #b.text - excess))
    notes[#notes + 1] = { key = "context.truncated", detail = b.path }
    prompt = assemble()
    i = i - 1
  end
  return prompt, notes
end

return M
