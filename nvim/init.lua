if vim.fn.has("nvim-0.13") == 0 then
  vim.api.nvim_echo({ { "This config requires Neovim >= 0.13", "ErrorMsg" } }, true, {})
  return
end

require("config.options")
require("config.lazy")
require("config.statusline")
require("config.completion")
require("config.keymaps")
require("config.autocmds")
