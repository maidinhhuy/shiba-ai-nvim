-- Kế hoạch áp đề xuất, kiểm hash và ghi nguyên tử. Nơi DUY NHẤT của F003 ghi file đề xuất.
local validate = require("shiba.proposal.validate")
local diff = require("shiba.proposal.diff")
local fsio = require("shiba.store.fsio")

local M = {}

local SENSITIVE_PATH = "^tasks/TASK%-[^/]+%.md$"
local SENSITIVE_WORDS = { "allowed_write", "verification", "commands:" }

local function default_buf_modified(path)
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) and vim.api.nvim_buf_get_name(b) == path then
      return vim.bo[b].modified
    end
  end
  return false
end

local function with_env(env)
  env = env or {}
  return {
    realpath = env.realpath or vim.uv.fs_realpath,
    buf_modified = env.buf_modified or default_buf_modified,
  }
end

local function abs_path(root, path)
  local rel = path:gsub("\\", "/"):gsub("^%./", "")
  return root .. "/" .. rel
end

local function hash_of(s) return vim.fn.sha256(s) end

local function mk_err(key, detail, code)
  return nil, { code = code or key, key = key, detail = detail }
end

local function needs_confirm(path, hunk_lines)
  if not path:match(SENSITIVE_PATH) then return false end
  for _, l in ipairs(hunk_lines) do
    for _, w in ipairs(SENSITIVE_WORDS) do
      if l.text:find(w, 1, true) then return true end
    end
  end
  return false
end

-- Tách nội dung file thành dòng, kiểu xuống dòng và cờ newline cuối.
local function split_content(content)
  local crlf = content:find("\r\n", 1, true) ~= nil
  local has_eol = content == "" or content:sub(-1) == "\n"
  local lines = vim.split(content, "\n", { plain = true })
  if content:sub(-1) == "\n" or content == "" then lines[#lines] = nil end
  if crlf then
    for i, l in ipairs(lines) do
      if l:sub(-1) == "\r" then lines[i] = l:sub(1, -2) end
    end
  end
  return lines, crlf, has_eol
end

local function join_content(lines, crlf, final_eol)
  local eol = crlf and "\r\n" or "\n"
  local s = table.concat(lines, eol)
  if final_eol and #lines > 0 then s = s .. eol end
  return s
end

local function new_hunk(index, h)
  return {
    index = index, header = h.header, lines = h.lines, added = h.added, removed = h.removed,
    needs_confirm = false, state = "pending",
    old_start = h.old_start, no_eol_new = h.no_eol_new,
  }
end

function M.plan(root, blocks, env)
  env = with_env(env)
  local ok, err = validate.check(blocks, root, env.realpath)
  if not ok then return nil, err end

  local plan = { root = root, files = {} }
  local by_path = {}
  for _, b in ipairs(blocks or {}) do
    if b.kind == "diff" or b.kind == "new-file" then
      local file = by_path[b.path]
      if not file then
        file = {
          path = b.path, kind = b.kind == "diff" and "edit" or "new", status = "ok",
          hash = "", hunks = {},
        }
        by_path[b.path] = file
        plan.files[#plan.files + 1] = file
        local full = abs_path(root, b.path)
        if file.kind == "edit" then
          local content = fsio.read(full)
          if content then
            file.hash = hash_of(content)
          else
            file.status, file.reason_key, file.reason_detail = "stale", "diff.err.no_match", b.path
          end
        elseif vim.uv.fs_stat(full) then
          file.status, file.reason_key, file.reason_detail = "stale", "diff.err.exists", b.path
        end
      end

      if b.kind == "new-file" then
        local ls = {}
        if b.body ~= "" then
          for _, t in ipairs(vim.split(b.body, "\n", { plain = true })) do
            ls[#ls + 1] = { op = "+", text = t }
          end
        end
        local h = new_hunk(#file.hunks + 1, {
          header = "@@ -0,0 +1," .. #ls .. " @@", lines = ls, added = #ls, removed = 0,
          old_start = 0, no_eol_new = false,
        })
        file.hunks[#file.hunks + 1] = h
      else
        local hunks, perr = diff.parse(b.body)
        if hunks then
          for _, ph in ipairs(hunks) do
            file.hunks[#file.hunks + 1] = new_hunk(#file.hunks + 1, ph)
          end
        elseif file.status == "ok" then
          file.status = "stale"
          file.reason_key = (perr and perr.key == "diff.empty") and "diff.empty" or "diff.err.bad_diff"
          file.reason_detail = b.path
        end
      end
    end
  end

  for _, file in ipairs(plan.files) do
    for _, h in ipairs(file.hunks) do
      h.needs_confirm = needs_confirm(file.path, h.lines)
      if file.status == "stale" then
        h.state, h.reason_key, h.reason_detail = "stale", file.reason_key, file.reason_detail
      end
    end
  end
  return plan
end

local function stale_pending(file, key)
  for _, h in ipairs(file.hunks) do
    if h.state == "pending" then
      h.state, h.reason_key, h.reason_detail = "stale", key, file.path
    end
  end
end

local function stale_hunk(file, hunk, key)
  hunk.state, hunk.reason_key, hunk.reason_detail = "stale", key, file.path
end

local function applied_shift(file, hunk)
  local shift = 0
  for _, h in ipairs(file.hunks) do
    if h ~= hunk and h.state == "applied" and (h.old_start or 0) < (hunk.old_start or 0) then
      shift = shift + h.added - h.removed
    end
  end
  return shift
end

local function write_file(full, data, file, mode)
  local ok = fsio.write_atomic(full, data)
  if not ok then return mk_err("diff.err.write", file.path) end
  if mode then
    local st = vim.uv.fs_stat(full)
    if st and st.mode ~= mode then vim.uv.fs_chmod(full, mode % 4096) end
  end
  return true
end

function M.accept(plan, fi, hi, env)
  env = with_env(env)
  local file = plan.files[fi]
  local hunk = file and file.hunks[hi]
  if not hunk then return mk_err("diff.err.state") end
  if hunk.state ~= "pending" or file.status ~= "ok" then
    return mk_err("diff.err.state", file.path)
  end

  local ok, verr = validate.check({ { kind = file.kind == "edit" and "diff" or "new-file", path = file.path } },
    plan.root, env.realpath)
  if not ok then return nil, verr end

  local full = abs_path(plan.root, file.path)

  if file.kind == "new" then
    if vim.uv.fs_stat(full) then
      stale_hunk(file, hunk, "diff.err.exists")
      return mk_err("diff.err.exists", file.path)
    end
    local ls = {}
    for _, l in ipairs(hunk.lines) do ls[#ls + 1] = l.text end
    local wok, werr = write_file(full, join_content(ls, false, true), file)
    if not wok then return nil, werr end
    file.hash = hash_of(join_content(ls, false, true))
    hunk.state = "applied"
    return true
  end

  local content = fsio.read(full)
  if not content or hash_of(content) ~= file.hash then
    stale_pending(file, "diff.err.changed")
    return mk_err("diff.err.changed", file.path)
  end
  if env.buf_modified(full) then
    stale_pending(file, "diff.err.buffer_modified")
    return mk_err("diff.err.buffer_modified", file.path)
  end

  local lines, crlf, has_eol = split_content(content)
  local hint = math.max(1, (hunk.old_start or 1) + applied_shift(file, hunk))
  local new_lines, aerr = diff.apply_hunk(lines, hunk, hint)
  if not new_lines then
    stale_hunk(file, hunk, aerr and aerr.key or "diff.err.no_match")
    return mk_err(aerr and aerr.key or "diff.err.no_match", file.path)
  end

  local final_eol = has_eol and not hunk.no_eol_new
  local data = join_content(new_lines, crlf, final_eol)
  local st = vim.uv.fs_stat(full)
  local wok, werr = write_file(full, data, file, st and st.mode)
  if not wok then return nil, werr end
  file.hash = hash_of(data)
  hunk.state = "applied"
  return true
end

function M.reject(plan, fi, hi)
  local file = plan.files[fi]
  local hunk = file and file.hunks[hi]
  if not hunk or hunk.state ~= "pending" then
    return mk_err("diff.err.state", file and file.path)
  end
  hunk.state = "rejected"
  return true
end

function M.pending(plan)
  local out = {}
  for fi, file in ipairs(plan.files) do
    if file.status == "ok" then
      for hi, h in ipairs(file.hunks) do
        if h.state == "pending" then out[#out + 1] = { fi, hi } end
      end
    end
  end
  return out
end

function M.counts(plan)
  local c = { applied = 0, rejected = 0, stale = 0, pending = 0 }
  for _, file in ipairs(plan.files) do
    for _, h in ipairs(file.hunks) do
      c[h.state] = (c[h.state] or 0) + 1
    end
  end
  return c
end

function M.export_states(plan)
  local map = {}
  for fi, file in ipairs(plan.files) do
    for hi, h in ipairs(file.hunks) do
      if h.state == "applied" or h.state == "rejected" then map[fi .. ":" .. hi] = h.state end
    end
  end
  return map
end

function M.restore_states(plan, map)
  for key, state in pairs(map or {}) do
    if state == "applied" or state == "rejected" then
      local fi, hi = tostring(key):match("^(%d+):(%d+)$")
      local file = fi and plan.files[tonumber(fi)]
      local hunk = file and file.hunks[tonumber(hi)]
      if hunk and hunk.state == "pending" then hunk.state = state end
    end
  end
end

return M
