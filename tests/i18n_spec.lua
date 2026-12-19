local i18n = require("shiba.i18n")

local function with_tables(vi, en, fn)
  local ov, oe = package.loaded["shiba.i18n.vi"], package.loaded["shiba.i18n.en"]
  package.loaded["shiba.i18n.vi"], package.loaded["shiba.i18n.en"] = vi, en
  local ok, err = pcall(fn)
  package.loaded["shiba.i18n.vi"], package.loaded["shiba.i18n.en"] = ov, oe
  if not ok then error(err, 0) end
end

describe("i18n", function()
  it("chọn locale", function()
    eq("vi", i18n.set_locale("vi"))
    eq("chờ duyệt", i18n.t("status.awaiting_approval"))
    eq("vi", i18n.set_locale("vi_VN.UTF-8"))
    eq("en", i18n.set_locale("en"))
    eq("awaiting approval", i18n.t("status.awaiting_approval"))
    eq("en", i18n.set_locale("fr"))
  end)

  it("mặc định theo vim.v.lang", function()
    package.loaded["shiba.i18n"] = nil
    local fresh = require("shiba.i18n")
    local expected = (vim.v.lang or ""):sub(1, 2) == "vi" and "vi" or "en"
    eq(expected, fresh.get_locale())
  end)

  it("fallback hai tầng", function()
    with_tables({ a = "vi-a" }, { a = "en-a", b = "en-b" }, function()
      i18n.set_locale("vi")
      eq("vi-a", i18n.t("a"))
      eq("en-b", i18n.t("b"))
      eq("c.missing", i18n.t("c.missing"))
    end)
  end)

  it("format đối số", function()
    i18n.set_locale("vi")
    eq("Không tìm thấy Provider: claude", i18n.t("error.provider.missing", "claude"))
    i18n.set_locale("en")
    eq("Provider not found: claude", i18n.t("error.provider.missing", "claude"))
  end)

  it("khoá không tồn tại không ném lỗi", function()
    eq("no.such.key", i18n.t("no.such.key"))
    eq("no.such.key", i18n.t("no.such.key", 1, 2))
  end)

  it("đối số sai định dạng không ném lỗi", function()
    with_tables({ f = "%d mục" }, {}, function()
      i18n.set_locale("vi")
      eq("%d mục", i18n.t("f", "abc"))
    end)
  end)

  it("vi có đủ khoá nền và thuật ngữ Glossary", function()
    i18n.set_locale("vi")
    local vi = require("shiba.i18n.vi")
    for _, k in ipairs({ "step.mockup", "step.prd", "step.design", "step.tasks", "step.harness",
      "step.acceptance", "status.pending", "status.working", "status.awaiting_approval",
      "status.approved", "status.stale", "error.proc.spawn", "error.state.schema",
      "error.studio.down", "error.provider.missing", "prompt.yn" }) do
      truthy(vi[k], k)
    end
    eq("lệch", i18n.t("status.stale"))
    eq("nghiệm thu", i18n.t("step.acceptance"))
    eq("[y/N]", i18n.t("prompt.yn"))
  end)
end)
