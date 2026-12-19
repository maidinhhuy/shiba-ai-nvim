-- Mọi phím đi qua đây. Toàn cục: chỉ <prefix><hậu tố>. Phím đơn: chỉ buffer-local.
local M = {}

local registered = {}
local actions = {}

-- Hành động do feature sau đăng ký: fn() chạy khi bấm phím.
function M.register_action(name, fn) actions[name] = fn end

function M.clear()
  for _, lhs in ipairs(registered) do pcall(vim.keymap.del, "n", lhs) end
  registered = {}
end

function M.setup(cfg)
  M.clear()
  for action, suffix in pairs(cfg.keys) do
    local lhs = cfg.leader_prefix .. suffix
    vim.keymap.set("n", lhs, function()
      local fn = actions[action]
      if fn then fn() end
    end, { desc = "shiba: " .. action, silent = true })
    registered[#registered + 1] = lhs
  end
end

-- maps = { [lhs] = fn | { fn, desc = "…" } }. Chỉ cho buffer nomodifiable.
function M.buffer_local(buf, maps)
  if not vim.api.nvim_buf_is_valid(buf) then
    return nil, { code = "keymap.buf", key = "error.keymap.buffer", detail = tostring(buf) }
  end
  if vim.bo[buf].modifiable then
    return nil, { code = "keymap.modifiable", key = "error.keymap.modifiable", detail = tostring(buf) }
  end
  for lhs, spec in pairs(maps) do
    local fn, desc = spec, nil
    if type(spec) == "table" then fn, desc = spec[1], spec.desc end
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true, silent = true, desc = desc })
  end
  return true
end

return M
