local M = {}

-- setup(opts) -> cfg | nil, err. Không ném lỗi thô; lỗi kiểu trả {code,key,detail}.
function M.setup(opts)
  local config = require("shiba.config")
  local cfg, err = config.merge(opts)
  if not cfg then
    require("shiba.notify").error(err)
    return nil, err
  end
  config.set(cfg)
  if cfg.locale then require("shiba.i18n").set_locale(cfg.locale) end
  require("shiba.keymaps").setup(cfg)
  return cfg
end

return M
