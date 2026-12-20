local buffers = require("shiba.chat.buffers")

local function lines(buf) return vim.api.nvim_buf_get_lines(buf, 0, -1, false) end
local function global_maps() return #vim.api.nvim_get_keymap("n") end

local function fresh(handlers)
  vim.cmd("silent! only")
  return buffers.open("F000", handlers or {})
end

local function feed(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "x", false)
end

describe("chat.buffers", function()
  it("open tạo hai buffer đúng tên, log nomodifiable, input sửa được, không phím toàn cục", function()
    vim.cmd("silent! only")
    local before = global_maps()
    local v = buffers.open("F000", {})
    eq(before, global_maps())
    truthy(vim.api.nvim_buf_get_name(v.log_buf):find("shiba://chat/F000", 1, true))
    truthy(vim.api.nvim_buf_get_name(v.input_buf):find("shiba://chat/F000/input", 1, true))
    eq(false, vim.bo[v.log_buf].modifiable)
    eq("shibachat", vim.bo[v.log_buf].filetype)
    eq(true, vim.bo[v.input_buf].modifiable)
    truthy(buffers.is_open(v))
    local found = false
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(v.log_buf, "n")) do
      if m.lhs == "<CR>" then found = true; truthy(m.buffer ~= 0) end
    end
    truthy(found)
    buffers.close(v)
  end)

  it("open lần hai dùng lại cùng buffer; close đóng cửa sổ", function()
    local v1 = fresh()
    local v2 = buffers.open("F000", {})
    eq(v1.log_buf, v2.log_buf)
    eq(v1.input_buf, v2.input_buf)
    buffers.close(v2)
    falsy(buffers.is_open(v2))
  end)

  it("append_text nối stream như một lần", function()
    local a = fresh()
    buffers.append_text(a, "Xin ")
    buffers.append_text(a, "chào\nthế")
    buffers.append_text(a, " giới\n")
    local la = lines(a.log_buf)
    buffers.close(a)
    local b = fresh()
    buffers.append_text(b, "Xin chào\nthế giới\n")
    eq(la, lines(b.log_buf))
    eq(false, vim.bo[b.log_buf].modifiable)
    buffers.close(b)
  end)

  it("append_item: <CR> gọi on_item đúng item, dòng thường thì không", function()
    local got = {}
    local v = fresh({ on_item = function(i) got[#got + 1] = i end })
    buffers.append_text(v, "thường\n")
    buffers.append_item(v, { id = 7 }, "Đề xuất")
    local row
    for i, l in ipairs(lines(v.log_buf)) do
      if l == "Đề xuất" then row = i end
    end
    vim.api.nvim_set_current_win(v.log_win)
    vim.api.nvim_win_set_cursor(v.log_win, { 1, 0 })
    feed("<CR>")
    eq({}, got)
    vim.api.nvim_win_set_cursor(v.log_win, { row, 0 })
    feed("<CR>")
    eq({ { id = 7 } }, got)
    buffers.close(v)
  end)

  it("không cướp con trỏ; theo dõi dòng cuối", function()
    local v = fresh()
    local many = {}
    for i = 1, 25 do many[i] = "dòng " .. i end
    buffers.append_text(v, table.concat(many, "\n") .. "\n")
    vim.api.nvim_win_set_cursor(v.log_win, { 1, 0 })
    buffers.append_text(v, "thêm\n")
    eq(1, vim.api.nvim_win_get_cursor(v.log_win)[1])
    local n = vim.api.nvim_buf_line_count(v.log_buf)
    vim.api.nvim_win_set_cursor(v.log_win, { n, 0 })
    buffers.append_text(v, "nữa\nvà nữa\n")
    eq(vim.api.nvim_buf_line_count(v.log_buf), vim.api.nvim_win_get_cursor(v.log_win)[1])
    eq(false, vim.bo[v.log_buf].modifiable)
    buffers.close(v)
  end)

  it("]u / [u nhảy giữa header lượt", function()
    local v = fresh()
    buffers.append_turn_header(v, "user", 1)
    buffers.append_text(v, "a\nb\n")
    buffers.append_turn_header(v, "ai", 1)
    buffers.append_text(v, "c\nd\n")
    buffers.append_turn_header(v, "user", 2)
    vim.api.nvim_set_current_win(v.log_win)
    vim.api.nvim_win_set_cursor(v.log_win, { 1, 0 })
    local h = v.headers
    eq(3, #h)
    vim.cmd("normal ]u")
    eq(h[2], vim.api.nvim_win_get_cursor(v.log_win)[1])
    vim.cmd("normal ]u")
    eq(h[3], vim.api.nvim_win_get_cursor(v.log_win)[1])
    vim.cmd("normal [u")
    eq(h[2], vim.api.nvim_win_get_cursor(v.log_win)[1])
    buffers.close(v)
  end)

  it("input: <CR> Normal gửi, <CR> Insert xuống dòng, <C-c> dừng, clear_input", function()
    local sent, stops = {}, 0
    local v = fresh({
      on_send = function(s) sent[#sent + 1] = s end,
      on_stop = function() stops = stops + 1 end,
    })
    vim.api.nvim_buf_set_lines(v.input_buf, 0, -1, false, { "một", "hai" })
    vim.api.nvim_set_current_win(v.input_win)
    feed("<CR>")
    eq({ "một\nhai" }, sent)
    feed("<C-c>")
    eq(1, stops)
    feed("Gobà<CR>ba<Esc>")
    eq({ "một\nhai" }, sent)
    eq({ "một", "hai", "bà", "ba" }, lines(v.input_buf))
    buffers.clear_input(v)
    eq("", buffers.get_input(v))
    vim.api.nvim_set_current_win(v.log_win)
    feed("<C-c>")
    eq(2, stops)
    buffers.close(v)
  end)

  it("winbar hiện hint và trạng thái đang chạy", function()
    local i18n = require("shiba.i18n")
    local v = fresh()
    local wb = vim.wo[v.log_win].winbar
    truthy(wb:find(i18n.t("chat.hint.log"):gsub("%%", "%%%%"), 1, true))
    falsy(wb:find(i18n.t("chat.status.running"), 1, true))
    buffers.view_busy(v, true)
    truthy(vim.wo[v.log_win].winbar:find(i18n.t("chat.status.running"), 1, true))
    buffers.view_busy(v, false)
    falsy(vim.wo[v.log_win].winbar:find(i18n.t("chat.status.running"), 1, true))
    truthy(vim.wo[v.input_win].winbar:find(i18n.t("chat.hint.input"), 1, true))
    buffers.close(v)
  end)

  it("log không bao giờ modifiable kể cả khi lỗi bên trong", function()
    local v = fresh()
    buffers.append_item(v, 1, nil)
    eq(false, vim.bo[v.log_buf].modifiable)
    buffers.close(v)
  end)

  it("ui.hl định nghĩa các group", function()
    require("shiba.ui.hl").setup()
    eq("Title", vim.api.nvim_get_hl(0, { name = "ShibaRole" }).link)
    eq("Comment", vim.api.nvim_get_hl(0, { name = "ShibaDim" }).link)
  end)
end)
