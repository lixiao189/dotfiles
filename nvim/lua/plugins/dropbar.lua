return {
  "Bekaboo/dropbar.nvim",
  lazy = false,
  config = function()
    require("dropbar").setup({
      bar = { update_debounce = 150 },
      menu = { keymaps = { i = "/" } },
      icons = {
        enable = false,
        ui = {
          bar = { separator = " › ", extends = "…" },
          menu = { separator = " ", indicator = "› " },
        },
      },
    })
    local api = require("dropbar.api")
    vim.keymap.set("n", "<leader>;", api.pick, { desc = "Pick symbols in winbar" })
    vim.keymap.set("n", "[;", api.goto_context_start, { desc = "Go to start of current context" })
    vim.keymap.set("n", "];", api.select_next_context, { desc = "Select next context" })
  end,
}
