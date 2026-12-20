describe("wiring diff", function()
  it(":Shiba diff có trong hoàn thành và tải lười", function()
    for name in pairs(package.loaded) do
      if name:match("^shiba") then package.loaded[name] = nil end
    end
    vim.g.loaded_shiba = nil
    vim.cmd("runtime plugin/shiba.lua")
    truthy(vim.api.nvim_get_commands({})["Shiba"])
    eq({ "diff" }, vim.fn.getcompletion("Shiba di", "cmdline"))
    eq(nil, package.loaded["shiba.ui.diffview"])
    eq(nil, package.loaded["shiba"])
  end)
end)
