-- Lớp biên I/O file: ghi nguyên tử và đọc. Lỗi trả (nil, {code, key, detail}).
local M = {}

local function err(code, detail)
  return nil, { code = code, key = "error.fsio." .. code:lower(), detail = detail }
end

local function mkdirp(dir)
  local ok = pcall(vim.fn.mkdir, dir, "p")
  return ok and vim.fn.isdirectory(dir) == 1
end

function M.read(path)
  local fd, e = vim.uv.fs_open(path, "r", 438)
  if not fd then
    return err((e or ""):match("^(%u+)") or "EIO", e)
  end
  local stat, serr = vim.uv.fs_fstat(fd)
  if not stat then
    vim.uv.fs_close(fd)
    return err("EIO", serr)
  end
  local data, rerr = vim.uv.fs_read(fd, stat.size, 0)
  vim.uv.fs_close(fd)
  if not data then return err("EIO", rerr) end
  return data
end

function M.write_atomic(path, data)
  if type(path) ~= "string" or type(data) ~= "string" then
    return err("EINVAL", "path and data must be strings")
  end
  local dir = vim.fs.dirname(path)
  if dir and dir ~= "" and not mkdirp(dir) then return err("EIO", "cannot create " .. dir) end
  local tmp = path .. ".tmp"
  local fd, e = vim.uv.fs_open(tmp, "w", 420)
  if not fd then return err("EIO", e) end
  local n, werr = vim.uv.fs_write(fd, data, 0)
  if not n then
    vim.uv.fs_close(fd)
    vim.uv.fs_unlink(tmp)
    return err("EIO", werr)
  end
  vim.uv.fs_fsync(fd)
  vim.uv.fs_close(fd)
  local ok, rerr = vim.uv.fs_rename(tmp, path)
  if not ok then
    vim.uv.fs_unlink(tmp)
    return err("EIO", rerr)
  end
  return true
end

return M
