return {
  "zbirenbaum/copilot.lua",
  cmd = "Copilot",
  event = "InsertEnter",
  opts = {
    -- Ghost text only: blink.cmp owns the popup menu, so no panel and no menu source.
    panel = { enabled = false },
    suggestion = {
      enabled = true,
      auto_trigger = true,
      hide_during_completion = true,
      debounce = 30,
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

    local ok, palette = pcall(function()
      return require("catppuccin.palettes").get_palette()
    end)
    if ok then
      vim.api.nvim_set_hl(0, "CopilotSuggestion", { fg = palette.overlay0, italic = false })
      vim.api.nvim_set_hl(0, "CopilotAnnotation", { fg = palette.blue })
    end

    -- blink.cmp draws its own menu, so copilot cannot notice it via `pumvisible()`.
    local group = vim.api.nvim_create_augroup("config_copilot_suggestion", { clear = true })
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
