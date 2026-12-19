local disabled_filetypes = { bigfile = true }

return {
  "saghen/blink.cmp",
  branch = "main", -- Upstream v2 development branch.
  event = { "VeryLazy", "InsertEnter" },
  dependencies = {
    "saghen/blink.lib",
    "nvim-mini/mini.icons",
    "nvim-mini/mini.pairs",
  },
  build = function()
    assert(require("blink.cmp").build():pwait())
  end,
  opts = function()
    -- Resolve mini.icons once instead of calling it per item on every menu redraw.
    local kind_icons = {}
    local mini_icons = require("mini.icons")
    for _, kind in ipairs({
      "Text",
      "Method",
      "Function",
      "Constructor",
      "Field",
      "Variable",
      "Property",
      "Class",
      "Interface",
      "Struct",
      "Module",
      "Unit",
      "Value",
      "Enum",
      "EnumMember",
      "Keyword",
      "Constant",
      "Snippet",
      "Color",
      "File",
      "Reference",
      "Folder",
      "Event",
      "Operator",
      "TypeParameter",
    }) do
      kind_icons[kind] = (mini_icons.get("lsp", kind))
    end

    return {
      enabled = function()
        return vim.bo.buftype ~= "prompt" and not disabled_filetypes[vim.bo.filetype]
      end,
      appearance = { kind_icons = kind_icons },
      fuzzy = { implementation = "rust", sorts = { "exact", "score", "sort_text" } },
      cmdline = { enabled = false },
      term = { enabled = false },
      keymap = {
        preset = "default",
        ["<C-k>"] = false, -- LspAttach maps this to vim.lsp.buf.signature_help.
        ["<C-n>"] = { "select_next", "fallback" },
        ["<C-p>"] = { "select_prev", "fallback" },
        ["<CR>"] = { "accept", "fallback" }, -- Fall through to mini.pairs.
        -- VS Code order: accept the Copilot ghost text, else the menu item, else indent.
        ["<Tab>"] = {
          function()
            -- Placeholders win over ghost text, otherwise snippets become unusable.
            if vim.snippet.active({ direction = 1 }) then
              return false
            end
            local suggestion = package.loaded["copilot.suggestion"]
            if suggestion and suggestion.is_visible() then
              suggestion.accept()
              return true
            end
            return false
          end,
          "accept",
          "snippet_forward",
          "fallback",
        },
      },
      sources = {
        default = { "lsp", "path", "buffer" },
        per_filetype = { lua = { "lazydev", inherit_defaults = true } },
        providers = {
          lazydev = {
            name = "LazyDev",
            module = "lazydev.integrations.blink",
            score_offset = 100,
            fallbacks = { "buffer" },
          },
          path = { opts = { trailing_slash = false } },
          buffer = {
            opts = {
              get_bufnrs = function()
                return { vim.api.nvim_get_current_buf() }
              end,
            },
          },
        },
      },
      completion = {
        -- The default of 200 renders/scans far too many rows per keystroke.
        list = { max_items = 50, selection = { preselect = true, auto_insert = false } },
        accept = { auto_brackets = { enabled = false } },
        menu = {
          border = "rounded",
          winhighlight = "Normal:Pmenu,FloatBorder:PmenuBorder,CursorLine:PmenuSel,Search:None",
          -- Built-in label/label_description text and highlight functions (matched
          -- chars, label detail) with our width caps; no custom per-item Lua.
          draw = {
            components = {
              label = { width = { max = 40 } },
              label_description = { width = { max = 20 } },
            },
          },
        },
        documentation = {
          auto_show = false,
          window = {
            border = "rounded",
            winhighlight = "Normal:NormalFloat,FloatBorder:FloatBorder,Search:None",
          },
        },
      },
    }
  end,
}
