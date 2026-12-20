-- Tách khối đề xuất (diff / new-file / mockup-op) khỏi văn bản AI. Thuần: không gọi vim.api/vim.system.
local M = {}

local function err_unclosed()
  return nil, { code = "proposal.unclosed", key = "proposal.err.unclosed" }
end

local function err_bad_block()
  return nil, { code = "proposal.bad_block", key = "proposal.err.bad_block" }
end

-- Phân loại dòng mở rào. Trả về: nil (không phải rào mở), "plain" (khối code thường),
-- hoặc kind, path (đề xuất; path có thể nil nếu thiếu).
local function classify_open(line)
  local info = line:match("^```(.*)$")
  if not info or info:find("`", 1, true) then return nil end
  local lang, rest = info:match("^(%S*)%s*(.*)$")
  if lang == "diff" or lang == "new-file" then
    local path = rest:match("^path=(.*)$")
    if path then path = path:gsub("%s+$", "") end
    if path == "" then path = nil end
    return lang, path
  elseif lang == "mockup-op" then
    return lang, nil
  end
  return "plain"
end

local function count_diff(lines)
  local added, removed = 0, 0
  for _, l in ipairs(lines) do
    local c = l:sub(1, 1)
    if c == "+" then
      if l:sub(1, 3) ~= "+++" then added = added + 1 end
    elseif c == "-" then
      if l:sub(1, 3) ~= "---" then removed = removed + 1 end
    end
  end
  return added, removed
end

function M.parse(text)
  text = text or ""
  local blocks, prose = {}, {}
  local cur -- khối đang mở: {kind, path, lines}
  local in_plain = false
  local pos, len = 1, #text
  while pos <= len do
    local nl = text:find("\n", pos, true)
    local line
    if nl then
      line = text:sub(pos, nl - 1)
      pos = nl + 1
    else
      line = text:sub(pos)
      pos = len + 1
    end
    if line:sub(-1) == "\r" then line = line:sub(1, -2) end

    if cur then
      if line:match("^```%s*$") then
        local body = table.concat(cur.lines, "\n")
        local added, removed = 0, 0
        if cur.kind == "diff" then
          added, removed = count_diff(cur.lines)
        elseif cur.kind == "new-file" then
          added = #cur.lines
        end
        blocks[#blocks + 1] = {
          kind = cur.kind, path = cur.path, body = body, added = added, removed = removed,
        }
        cur = nil
      else
        cur.lines[#cur.lines + 1] = line
      end
    elseif in_plain then
      prose[#prose + 1] = line
      if line:match("^```%s*$") then in_plain = false end
    else
      local kind, path = classify_open(line)
      if kind == nil then
        prose[#prose + 1] = line
      elseif kind == "plain" then
        in_plain = true
        prose[#prose + 1] = line
      else
        if (kind == "diff" or kind == "new-file") and not path then return err_bad_block() end
        cur = { kind = kind, path = path, lines = {} }
      end
    end
  end
  if cur then return err_unclosed() end
  if #blocks == 0 then return { blocks = {}, prose = text } end
  return { blocks = blocks, prose = table.concat(prose, "\n") }
end

function M.summarize(blocks)
  local files, seen, added, removed = 0, {}, 0, 0
  for _, b in ipairs(blocks or {}) do
    if b.kind == "diff" or b.kind == "new-file" then
      if b.path == nil or not seen[b.path] then
        if b.path ~= nil then seen[b.path] = true end
        files = files + 1
      end
      added = added + (b.added or 0)
      removed = removed + (b.removed or 0)
    end
  end
  return { files = files, added = added, removed = removed }
end

return M
