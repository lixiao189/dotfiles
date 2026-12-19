return {
  "zbirenbaum/copilot.lua",
  cmd = "Copilot",
  -- VeryLazy warms the plugin up after startup so the first InsertEnter does not
  -- pay the lazy-load + server-setup cost while the user is already typing.
  event = { "InsertEnter", "VeryLazy" },
  opts = {
    -- Ghost text only: blink.cmp owns the popup menu, so no panel and no menu source.
    panel = { enabled = false },
    suggestion = {
      enabled = true,
      auto_trigger = true,
      hide_during_completion = true,
      -- 75ms coalesces requests during normal typing; 30ms fired one per keystroke.
      debounce = 75,
      keymap = {
        -- <Tab> lives in blink.cmp's keymap so it can fall back to menu accept/indent.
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

    -- blink.cmp draws its own menu, so copilot cannot notice it via `pumvisible()`.
    vim.api.nvim_create_autocmd("User", {
      group = group,
      pattern = "BlinkCmpMenuOpen",
      callback = function()
        vim.b.copilot_suggestion_hidden = true
      end,
    })
    vim.api.nvim_create_autocmd("User", {
      group = group,
      pattern = "BlinkCmpMenuClose",
      callback = function()
        vim.b.copilot_suggestion_hidden = false
      end,
    })
  end,
}
