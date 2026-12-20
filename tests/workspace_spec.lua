local ws = require("shiba.ui.workspace")
local features = require("shiba.store.features")
local state = require("shiba.store.state")
local feature = require("shiba.core.feature")
local i18n = require("shiba.i18n")

i18n.set_locale("vi")
local function root() local r = vim.fn.tempname(); vim.fn.mkdir(r, "p"); return r end
local function text(view) return table.concat(vim.api.nvim_buf_get_lines(view.buf, 0, -1, false), "\n") end
local function save(r, id, st) assert(state.save(r .. "/.shiba", id, st)) end

describe("workspace", function()
  it("chưa có Feature", function()
    local view = ws.open(root(), {})
    truthy(text(view):find(i18n.t("feature.none"), 1, true))
    ws.close(view)
  end)

  it("có Feature: dòng Feature, 6 Bước, chờ duyệt, stale, ascii", function()
    local r = root()
    local info = assert(features.create(r, "Hello World"))
    local view = ws.open(r, {})
    truthy(text(view):find("F001 · hello-world — Hello World", 1, true))
    for _, s in ipairs(feature.STEPS) do
      truthy(text(view):find(i18n.t("step." .. s), 1, true))
    end
    truthy(text(view):find("● đang làm", 1, true))
    local st = assert(state.load(r .. "/.shiba", info.id))
    st.steps.mockup.status = "approved"; st.steps.prd.status = "working"
    save(r, info.id, st)
    vim.fn.writefile({ "x" }, r .. "/" .. info.dir .. "/prd.md")
    ws.refresh(view)
    truthy(text(view):find("◐ chờ duyệt", 1, true))
    st.steps.design.status = "stale"; st.steps.design.stale_reason = "reopened"
    st.steps.tasks.status = "stale"; st.steps.tasks.stale_reason = "drift"
    save(r, info.id, st)
    ws.refresh(view)
    truthy(text(view):find(i18n.t("ws.reason.reopened"), 1, true))
    truthy(text(view):find(i18n.t("ws.reason.drift"), 1, true))
    local config = require("shiba.config")
    config.set(vim.tbl_extend("force", config.get(), { ascii = true }))
    ws.refresh(view)
    truthy(text(view):find("[?] chờ duyệt", 1, true))
    config.reset()
    ws.close(view)
  end)

  it("buffer, phím buffer-local, handler, open lại, winbar, q đóng", function()
    local before = #vim.api.nvim_get_keymap("n")
    local r = root()
    local got, h = {}, {}
    for _, k in ipairs({ "on_approve", "on_reopen", "on_chat", "on_new", "on_switch" }) do
      h[k] = function() got[#got + 1] = k end
    end
    local view = ws.open(r, h)
    local b = view.buf
    eq("shibaws", vim.bo[b].filetype)
    eq("nofile", vim.bo[b].buftype)
    eq(false, vim.bo[b].modifiable)
    eq(before, #vim.api.nvim_get_keymap("n"))
    local lhs = {}
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(b, "n")) do lhs[m.lhs] = true end
    for _, k in ipairs({ "a", "u", "c", "n", "s", "q" }) do truthy(lhs[k]) end
    truthy(vim.wo[view.win].winbar:find("duyệt", 1, true))
    vim.api.nvim_set_current_win(view.win)
    for _, k in ipairs({ "a", "u", "c", "n", "s" }) do
      vim.api.nvim_feedkeys(k, "x", false)
    end
    eq({ "on_approve", "on_reopen", "on_chat", "on_new", "on_switch" }, got)
    local view2 = ws.open(r, h)
    eq(b, view2.buf)
    eq(false, vim.bo[b].modifiable)
    vim.api.nvim_set_current_win(view2.win)
    local w = view2.win
    vim.api.nvim_feedkeys("q", "x", false)
    eq(false, vim.api.nvim_win_is_valid(w))
  end)
end)
