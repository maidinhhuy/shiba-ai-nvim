-- :checkhealth shiba. Mỗi phụ thuộc một hàm kiểm riêng, trả {level, msg, advice}.
-- level: "ok" | "warn" | "error". check() chỉ in. Ngoại lệ được phép: vim.wait trên luồng UI.
local i18n = require("shiba.i18n")
local proc = require("shiba.proc")

local M = {}
local t = i18n.t
local TIMEOUT = 5000

local function res(level, msg, advice)
  return { level = level, msg = msg, advice = advice }
end

-- Chạy lệnh qua p.run, đợi kết quả. Trả {code, lines} hoặc nil nếu không chạy được.
local function exec(p, cmd, cwd)
  local lines, done = {}, nil
  local h = p.run(cmd, {
    cwd = cwd,
    timeout = TIMEOUT,
    on_stdout = function(l) lines[#lines + 1] = l end,
  }, function(r) done = r end)
  if not h then return nil end
  vim.wait(TIMEOUT + 1000, function() return done ~= nil end, 10)
  if not done then return nil end
  return { code = done.code, lines = lines }
end

function M.check_nvim()
  local v = vim.version()
  local s = string.format("%d.%d.%d", v.major, v.minor, v.patch)
  if vim.fn.has("nvim-0.10") == 1 then return res("ok", t("health.nvim.ok", s)) end
  return res("error", t("health.nvim.old", s), t("health.nvim.advice"))
end

function M.check_claude(p)
  local r = exec(p or proc, { "claude", "--version" })
  if r and r.code == 0 then
    local ver = r.lines[1]
    return res("ok", t("health.provider.ok", "claude") .. (ver and ver ~= "" and (" (" .. ver .. ")") or ""))
  end
  return res("error", t("health.provider.missing", "claude"), t("health.claude.advice"))
end

function M.check_studio(p)
  local r = exec(p or proc, { "mockup-studio", "help" })
  if r and r.code == 0 then return res("ok", t("health.studio.ok")) end
  return res("error", t("health.studio.missing"), t("health.studio.advice"))
end

function M.check_git(p)
  local r = exec(p or proc, { "git", "--version" })
  if r and r.code == 0 then return res("ok", t("health.git.ok", r.lines[1] or "git")) end
  return res("error", t("health.git.missing"), t("health.git.advice"))
end

function M.check_docs(p, root)
  local r = exec(p or proc, { "git", "ls-files", "docs" }, root)
  if r and r.code == 0 and #r.lines > 0 then return res("ok", t("health.docs.ok")) end
  return res("warn", t("health.docs.untracked"), t("health.docs.advice"))
end

function M.check_shiba_dir(root)
  root = root or vim.uv.cwd()
  local dir = root .. "/.shiba"
  local target = vim.uv.fs_stat(dir) and dir or root
  if vim.uv.fs_access(target, "W") then return res("ok", t("health.shiba.ok")) end
  return res("error", t("health.shiba.unwritable", dir), t("health.shiba.advice"))
end

function M.collect(p, root)
  p = p or proc
  return {
    M.check_nvim(),
    M.check_claude(p),
    M.check_studio(p),
    M.check_git(p),
    M.check_docs(p, root),
    M.check_shiba_dir(root),
  }
end

function M.check()
  vim.health.start("shiba")
  for _, r in ipairs(M.collect()) do
    if r.level == "ok" then
      vim.health.ok(r.msg)
    else
      vim.health[r.level](r.msg, r.advice)
    end
  end
end

return M
