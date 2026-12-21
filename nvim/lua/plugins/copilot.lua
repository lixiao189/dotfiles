return {
  "zbirenbaum/copilot.lua",
  cmd = "Copilot",
  -- VeryLazy warms the plugin up after startup so the first InsertEnter does not
  -- pay the lazy-load + server-setup cost while the user is already typing.
  event = { "InsertEnter", "VeryLazy" },
  opts = {
    -- Ghost text only: native completion owns the popup menu, so no panel and no menu source.
    panel = { enabled = false },
    suggestion = {
      enabled = true,
      auto_trigger = false,
      hide_during_completion = true,
      debounce = 75,
      keymap = {
        -- <Tab> lives in config.keymaps so it can fall back to menu accept/indent.
        accept = false,
        accept_word = false,
        accept_line = false,
        next = "<M-]>",
        prev = "<M-[>",
        dismiss = "<C-]>",
      },
    },
    logger = {
      file_log_level = vim.log.levels.OFF,
    },
  },
  config = function(_, opts)
    require("copilot").setup(opts)

    local group = vim.api.nvim_create_augroup("config_copilot_suggestion", { clear = true })

    local function set_highlights()
      vim.api.nvim_set_hl(0, "CopilotSuggestion", { link = "Comment" })
      vim.api.nvim_set_hl(0, "CopilotAnnotation", { link = "Function" })
    end
    set_highlights()
    vim.api.nvim_create_autocmd("ColorScheme", {
      group = group,
      callback = set_highlights,
    })

    -- hide_during_completion relies on pumvisible(), which the native menu sets.
  end,
}
