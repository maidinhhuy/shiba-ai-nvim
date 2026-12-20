-- Phân tích unified diff và áp hunk theo nội dung. Thuần: không vim.api/vim.system/đọc đĩa.
local M = {}

local function nomatch(detail)
  return { code = "diff.nomatch", key = "diff.err.no_match", detail = detail }
end

-- parse(body) -> hunks | nil, err
function M.parse(body)
  if type(body) ~= "string" or body == "" then
    return nil, { code = "diff.empty", key = "diff.empty" }
  end
  local raw = vim.split(body, "\n", { plain = true })
  -- bỏ dòng rỗng ở cuối (do "\n" cuối hoặc đệm thừa)
  while #raw > 0 and (raw[#raw] == "" or raw[#raw] == "\r") do raw[#raw] = nil end

  local hunks, cur = {}, nil
  for i, line in ipairs(raw) do
    if line:sub(-1) == "\r" then line = line:sub(1, -2) end
    if line:sub(1, 2) == "@@" then
      local a = line:match("^@@%s+%-(%d+)")
      if not a then return nil, { code = "diff.bad", key = "diff.err.bad_diff", detail = i } end
      cur = {
        header = line, old_start = tonumber(a), lines = {},
        added = 0, removed = 0, no_eol_old = false, no_eol_new = false,
      }
      hunks[#hunks + 1] = cur
    elseif cur then
      local c = line:sub(1, 1)
      if c == " " or c == "+" or c == "-" then
        cur.lines[#cur.lines + 1] = { op = c, text = line:sub(2) }
        if c == "+" then cur.added = cur.added + 1 elseif c == "-" then cur.removed = cur.removed + 1 end
      elseif line == "" then
        cur.lines[#cur.lines + 1] = { op = " ", text = "" }
      elseif c == "\\" then
        local prev = cur.lines[#cur.lines]
        if prev then
          if prev.op == "-" or prev.op == " " then cur.no_eol_old = true end
          if prev.op == "+" or prev.op == " " then cur.no_eol_new = true end
        end
      else
        return nil, { code = "diff.bad", key = "diff.err.bad_diff", detail = i }
      end
    end
    -- trước hunk đầu: bỏ qua (---, +++, diff --git, ...)
  end
  if #hunks == 0 then return nil, { code = "diff.empty", key = "diff.empty" } end
  return hunks
end

-- apply_hunk(file_lines, hunk, hint) -> new_lines, pos | nil, err
function M.apply_hunk(file_lines, hunk, hint)
  local n = #file_lines
  local pat = {}
  for _, l in ipairs(hunk.lines) do
    if l.op ~= "+" then pat[#pat + 1] = l.text end
  end
  local m = #pat

  local pos
  if m == 0 then
    if type(hint) ~= "number" or hint % 1 ~= 0 or hint < 1 or hint > n + 1 then
      return nil, nomatch()
    end
    pos = hint
  else
    local found, count = {}, 0
    local first = pat[1]
    for p = 1, n - m + 1 do
      if file_lines[p] == first then
        local ok = true
        for k = 2, m do
          if file_lines[p + k - 1] ~= pat[k] then ok = false; break end
        end
        if ok then count = count + 1; found[count] = p end
      end
    end
    if count == 0 then return nil, nomatch() end
    if count == 1 then
      pos = found[1]
    else
      local chosen, hits = nil, 0
      for _, p in ipairs(found) do
        if p == hint then chosen = p; hits = hits + 1 end
      end
      if hits ~= 1 then return nil, nomatch("ambiguous") end
      pos = chosen
    end
  end

  local out = {}
  for i = 1, pos - 1 do out[#out + 1] = file_lines[i] end
  for _, l in ipairs(hunk.lines) do
    if l.op ~= "-" then out[#out + 1] = l.text end
  end
  for i = pos + m, n do out[#out + 1] = file_lines[i] end
  return out, pos
end

return M
