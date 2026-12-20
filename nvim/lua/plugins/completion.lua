local disabled_filetypes = { bigfile = true }
local quick_suggestions_delay = 50 -- Debounce keyword completions (ms).

local function can_suggest(row, col)
  local suggestion = package.loaded["copilot.suggestion"]
  if suggestion and suggestion.is_visible() then
    return false
  end
  local line = vim.api.nvim_get_current_line()
  local prefix = vim.fn.matchstr(line:sub(1, col), [[\k\+$]])
  local suffix = vim.fn.matchstr(line:sub(col + 1), [[^\k\+]])
  if prefix == "" or tonumber(prefix .. suffix) or (suffix ~= "" and vim.fn.strchars(prefix) > 1) then
    return false
  end

  local captures = vim.treesitter.get_captures(0, { row - 1, col - 1 })
  for _, capture in ipairs(captures) do
    if capture.capture:match("^comment") or capture.capture:match("^string") then
      return false
    end
  end
  return true
end

return {
  "saghen/blink.cmp",
  branch = "main", -- Upstream v2 development branch.
  event = { "VeryLazy", "InsertEnter" },
  dependencies = {
    "saghen/blink.lib",
    "nvim-mini/mini.pairs",
  },
  build = function()
    assert(require("blink.cmp").build():pwait())
  end,
  config = function(_, opts)
    local cmp = require("blink.cmp")
    cmp.setup(opts)

    -- Wait for a brief pause before requesting keyword completions. A menu
    -- display delay alone still lets Blink fetch and render on every key.
    local group = vim.api.nvim_create_augroup("config_blink_keyword", { clear = true })
    local timer = assert(vim.uv.new_timer())
    local generation = 0
    local function cancel()
      generation = generation + 1 -- Invalidate callbacks already queued on the main loop.
      timer:stop()
    end
    vim.api.nvim_create_autocmd("InsertLeave", { group = group, callback = cancel })
    vim.api.nvim_create_autocmd("InsertCharPre", {
      group = group,
      callback = function(ev)
        cancel()
        local char = vim.v.char
        if vim.fn.match(char, [[\k]]) < 0 or cmp.is_menu_visible() or not cmp.is_enabled() then
          return
        end
        local id = generation
        local row, col = unpack(vim.api.nvim_win_get_cursor(0))
        timer:start(
          quick_suggestions_delay,
          0,
          vim.schedule_wrap(function()
            if id ~= generation or vim.api.nvim_get_mode().mode ~= "i" or vim.api.nvim_get_current_buf() ~= ev.buf then
              return
            end
            local r, c = unpack(vim.api.nvim_win_get_cursor(0))
            if r == row and c == col + #char and cmp.is_enabled() and not cmp.is_active() and can_suggest(r, c) then
              cmp.show()
            end
          end)
        )
      end,
    })
  end,
  opts = function()
    return {
      enabled = function()
        return vim.bo.buftype ~= "prompt" and not disabled_filetypes[vim.bo.filetype]
      end,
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
        -- Blink still handles trigger characters and filters open menus immediately.
        trigger = { show_on_keyword = false },
        -- The default of 200 renders/scans far too many rows per keystroke.
        list = { max_items = 50, selection = { preselect = true, auto_insert = false } },
        accept = { auto_brackets = { enabled = false } },
        menu = {
          border = "rounded",
          winhighlight = "Normal:Pmenu,FloatBorder:PmenuBorder,CursorLine:PmenuSel,Search:None",
          -- Built-in label/label_description text and highlight functions (matched
          -- chars, label detail) with our width caps; no custom per-item Lua.
          draw = {
            columns = { { "label", "label_description", gap = 1 }, { "kind" } },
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
