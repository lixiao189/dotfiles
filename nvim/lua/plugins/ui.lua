return {
  {
    "lunacookies/vim-colors-xcode",
    lazy = false,
    priority = 1000,
    config = function()
      local function apply_macos_tweaks()
        for _, group in ipairs({
          "WinSeparator",
          "FloatBorder",
          "PmenuBorder",
          "TelescopeBorder",
          "TelescopePromptBorder",
          "TelescopeResultsBorder",
          "TelescopePreviewBorder",
          "TelescopePromptCounter",
        }) do
          vim.api.nvim_set_hl(0, group, { link = "LineNr" })
        end
        for _, group in ipairs({
          "TelescopeTitle",
          "TelescopePromptTitle",
          "TelescopeResultsTitle",
          "TelescopePreviewTitle",
        }) do
          vim.api.nvim_set_hl(0, group, { link = "Comment" })
        end
        -- Replace xcode's solid blue MatchParen fill so the cursor stays visible on brackets.
        if vim.o.background == "light" then
          vim.api.nvim_set_hl(0, "MatchParen", { fg = "#0f68a0", bg = "#e5e5ea", bold = true, underline = true })
        else
          vim.api.nvim_set_hl(0, "MatchParen", { fg = "#ffa14f", bg = "#414453", bold = true, underline = true })
        end
      end
      local augroup = vim.api.nvim_create_augroup("config_xcode_tweaks", { clear = true })
      vim.api.nvim_create_autocmd("ColorScheme", {
        group = augroup,
        pattern = "xcode*",
        callback = apply_macos_tweaks,
      })
      vim.api.nvim_create_autocmd("OptionSet", {
        group = augroup,
        pattern = "background",
        callback = function()
          if vim.g.colors_name and vim.g.colors_name:find("^xcode") then
            apply_macos_tweaks()
          end
        end,
      })
      vim.cmd.colorscheme("xcode")
    end,
  },
  {
    "xiyaowong/transparent.nvim",
    lazy = false,
    priority = 900,
    opts = {
      extra_groups = {
        "WinBar",
        "WinBarNC",
        "NormalFloat",
        "FloatBorder",
        "FloatTitle",
        "FloatFooter",
        "Pmenu",
        "PmenuBorder",
        "PmenuSbar",
        "WinSeparator",
        "TelescopeNormal",
        "TelescopeBorder",
        "TelescopePromptBorder",
        "TelescopeResultsBorder",
        "TelescopePreviewBorder",
        "TelescopeTitle",
        "TelescopePromptTitle",
        "TelescopeResultsTitle",
        "TelescopePreviewTitle",
        "TelescopePromptNormal",
        "TelescopeResultsNormal",
        "TelescopePreviewNormal",
      },
      exclude_groups = { "CursorLine" },
    },
    config = function(_, opts)
      local transparent = require("transparent")
      transparent.setup(opts)
      transparent.clear_prefix("NvimTree")
      transparent.clear_prefix("WhichKey")
      if not vim.g.transparent_enabled then
        transparent.toggle(true)
      end
    end,
  },
}
