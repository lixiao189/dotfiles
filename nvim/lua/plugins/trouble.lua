local queries = {
  { "<leader>cu", "lsp_references", "Find Usages", "textDocument/references" },
  { "<leader>ci", "lsp_incoming_calls", "Incoming Calls", "textDocument/prepareCallHierarchy" },
  { "<leader>cO", "lsp_outgoing_calls", "Outgoing Calls", "textDocument/prepareCallHierarchy" },
}

local function supports(method)
  if #vim.lsp.get_clients({ bufnr = 0, method = method }) > 0 then
    return true
  end
  vim.notify("No attached language server supports " .. method, vim.log.levels.WARN)
  return false
end

local function toggle_symbols()
  local trouble = require("trouble")
  if trouble.is_open("symbols") or supports("textDocument/documentSymbol") then
    trouble.toggle("symbols")
  end
end

local keys = {
  { "<leader>cs", toggle_symbols, desc = "Code Symbols" },
  { "<leader>cS", "<cmd>Trouble lsp toggle<cr>", desc = "LSP references/definitions/... (Trouble)" },
}
local panel_keys = {}

-- Some servers return the same call site for multiple call hierarchy items.
local function unique_locations(items)
  local seen = {}
  return vim.tbl_filter(function(item)
    local key = table.concat({ item.filename, item.pos[1], item.pos[2] }, ":")
    if seen[key] then
      return false
    end
    seen[key] = true
    return true
  end, items)
end

for _, query in ipairs(queries) do
  local lhs, mode, desc, method = unpack(query)
  local function open()
    if not supports(method) then
      return
    end
    local trouble = require("trouble")
    -- Replace the previous result set, leaving the outline open.
    for _, previous in ipairs(queries) do
      trouble.close(previous[2])
    end
    trouble.open({
      mode = mode,
      win = { position = "bottom", size = 12 },
      focus = true,
      auto_refresh = false,
      auto_jump = false,
      restore = false,
      title = "{hl:Title}" .. desc .. " · " .. vim.fn.expand("<cword>") .. "{hl} {count}",
      format = "{pos} {text:ts}",
      filter = unique_locations,
    })
  end

  keys[#keys + 1] = { lhs, open, desc = desc }
  panel_keys[lhs] = {
    desc = desc,
    action = function(view, ctx)
      -- Run the request at the symbol's source position, never in the panel buffer.
      if ctx.item and view:jump(ctx.item) then
        open()
      else
        vim.notify("Select a symbol or location first", vim.log.levels.INFO)
      end
    end,
  }
end

return {
  "folke/trouble.nvim",
  cmd = "Trouble",
  keys = keys,
  opts = {
    keys = panel_keys,
    filters = {
      member = function(item)
        -- Pyright reports class fields as variables or constants.
        return item.kind == "EnumMember"
          or (
            item.parent
            and (item.parent.kind == "Class" or item.parent.kind == "Struct")
            and (item.kind == "Variable" or item.kind == "Constant")
          )
      end,
    },
    icons = { indent = { fold_open = "▾ ", fold_closed = "▸ " } },
    modes = {
      symbols = {
        focus = true,
        win = { position = "right", size = 35 },
        auto_preview = false,
        format = "{symbol.name} {kind:Comment}",
        filter = { any = { member = true } },
      },
      lsp_references = { params = { include_declaration = false, include_current = true } },
    },
  },
}
