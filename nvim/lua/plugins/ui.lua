return {
  {
    "lunacookies/vim-colors-xcode",
    lazy = false,
    priority = 1000,
    config = function()
      local function apply_macos_tweaks()
        for _, group in ipairs({ "WinSeparator", "FloatBorder", "PmenuBorder", "NeoTreeWinSeparator" }) do
          vim.api.nvim_set_hl(0, group, { link = "LineNr" })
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
        "NormalFloat",
        "FloatBorder",
        "FloatTitle",
        "FloatFooter",
        "Pmenu",
        "PmenuBorder",
        "PmenuSbar",
        "WinSeparator",
        "FzfLuaNormal",
        "FzfLuaBorder",
        "FzfLuaTitle",
        "FzfLuaPreviewNormal",
        "FzfLuaPreviewBorder",
        "FzfLuaPreviewTitle",
        "FzfLuaFzfNormal",
        "FzfLuaFzfBorder",
        "FzfLuaFzfGutter",
        "FzfLuaFzfHeader",
        "FzfLuaFzfInfo",
        "FzfLuaFzfPrompt",
        "FzfLuaFzfQuery",
        "FzfLuaFzfPointer",
        "FzfLuaFzfMarker",
        "FzfLuaFzfSpinner",
        "FzfLuaFzfScrollbar",
        "FzfLuaFzfSeparator",
      },
      exclude_groups = { "CursorLine" },
    },
    config = function(_, opts)
      local transparent = require("transparent")
      transparent.setup(opts)
      transparent.clear_prefix("NeoTree")
      transparent.clear_prefix("MiniTabline")
      transparent.clear_prefix("WhichKey")
      if not vim.g.transparent_enabled then
        transparent.toggle(true)
      end
    end,
  },
  {
    "nvim-mini/mini.icons",
    opts = {},
    init = function()
      ---@diagnostic disable-next-line: duplicate-set-field
      package.preload["nvim-web-devicons"] = function()
        require("mini.icons").mock_nvim_web_devicons()
        return package.loaded["nvim-web-devicons"]
      end
    end,
  },
  { "nvim-mini/mini.tabline", lazy = false, opts = {} },
  {
    "rcarriga/nvim-notify",
    lazy = false,
    keys = {
      {
        "<leader>n",
        function()
          require("notify").show_history()
        end,
        desc = "Notification History",
      },
      {
        "<leader>un",
        function()
          require("notify").dismiss({ pending = true, silent = true })
        end,
        desc = "Dismiss All Notifications",
      },
    },
    opts = { stages = "fade_in_slide_out", timeout = 2500, max_width = 60, background_colour = "#000000" },
    config = function(_, opts)
      local notify = require("notify")
      notify.setup(opts)
      vim.notify = notify
    end,
  },
  {
    "nvimdev/dashboard-nvim",
    event = "VimEnter",
    cmd = "Dashboard",
    opts = function()
      local opts = {
        theme = "doom",
        hide = { statusline = true, tabline = true, winbar = true },
        config = {
          vertical_center = true,
          header = {
            "",
            "┏┓╻┏━╸┏━┓╻ ╻╻┏┳┓",
            "┃┗┫┣╸ ┃ ┃┃┏┛┃┃┃┃",
            "╹ ╹┗━╸┗━┛┗┛ ╹╹ ╹",
            "",
            "",
          },
          center = {
            {
              icon = "  ",
              desc = "Find File",
              key = "f",
              action = function()
                require("fzf-lua").files({ cwd = require("config.util").root() })
              end,
            },
            {
              icon = "  ",
              desc = "Find Text",
              key = "g",
              action = function()
                require("fzf-lua").live_grep({ cwd = require("config.util").root() })
              end,
            },
            {
              icon = "  ",
              desc = "Recent Files",
              key = "r",
              action = function()
                require("fzf-lua").oldfiles()
              end,
            },
            {
              icon = "  ",
              desc = "Explorer",
              key = "e",
              action = function()
                require("neo-tree.command").execute({ toggle = true, dir = require("config.util").root() })
              end,
            },
            { icon = "  ", desc = "New File", key = "n", action = ":ene | startinsert" },
            {
              icon = "  ",
              desc = "Config",
              key = "c",
              action = function()
                require("fzf-lua").files({ cwd = vim.fn.stdpath("config") })
              end,
            },
            { icon = "󰒲  ", desc = "Update Plugins", key = "u", action = ":Lazy update" },
            { icon = "  ", desc = "Quit", key = "q", action = ":qa" },
          },
          footer = function()
            local stats = require("lazy").stats()
            return { "", ("v%d.%d  ·  %d plugins"):format(vim.version().major, vim.version().minor, stats.count) }
          end,
        },
      }
      for _, item in ipairs(opts.config.center) do
        item.desc = ("%-22s"):format(item.desc)
        item.key_format = " %s"
      end
      return opts
    end,
  },
}
