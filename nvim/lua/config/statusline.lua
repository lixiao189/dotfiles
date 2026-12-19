-- Minimal native statusline with a global LSP busy indicator.

local modes = {
  n = "N",
  no = "O",
  v = "V",
  V = "VL",
  ["\22"] = "VB",
  s = "S",
  S = "SL",
  ["\19"] = "SB",
  i = "I",
  R = "R",
  c = "C",
  r = "P",
  ["!"] = "SH",
  t = "T",
}

local indicator = ""

local function lsp_busy()
  -- Neovim tracks unfinished work by token, independently for each client.
  for _, client in ipairs(vim.lsp.get_clients({ _uninitialized = true })) do
    if not client:is_stopped() and (not client.initialized or next(client.progress.pending)) then
      return true
    end
  end
  return false
end

local function update_indicator()
  local text = lsp_busy() and "●  " or ""
  if indicator == text then
    return
  end
  indicator = text
  if vim.fn.mode() ~= "c" then
    vim.cmd.redrawstatus()
  end
end

local function git_branch()
  local head = vim.b.gitsigns_status_dict and vim.b.gitsigns_status_dict.head
  return (head and head ~= "") and (" (" .. head .. ")") or ""
end

local function diagnostics()
  local count = vim.diagnostic.count(0)
  local parts = {}
  local err = count[vim.diagnostic.severity.ERROR] or 0
  local warn = count[vim.diagnostic.severity.WARN] or 0
  if err > 0 then
    parts[#parts + 1] = "E:" .. err
  end
  if warn > 0 then
    parts[#parts + 1] = "W:" .. warn
  end
  return #parts > 0 and (table.concat(parts, " ") .. "  ") or ""
end

function _G.ConfigStatusline()
  local m = vim.fn.mode()
  local mode = modes[m] or modes[m:sub(1, 1)] or "N"
  return (" %s  %%f%%m%%r%s%%<%%=%s%s%%l:%%c  %%p%%%% "):format(mode, git_branch(), indicator, diagnostics())
end

vim.o.statusline = "%!v:lua.ConfigStatusline()"

local function set_highlights()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local comment = vim.api.nvim_get_hl(0, { name = "Comment", link = false })
  vim.api.nvim_set_hl(0, "StatusLine", { fg = normal.fg, bg = "NONE" })
  vim.api.nvim_set_hl(0, "StatusLineNC", { fg = comment.fg, bg = "NONE" })
end

set_highlights()

local group = vim.api.nvim_create_augroup("config_statusline", { clear = true })
vim.api.nvim_create_autocmd("ColorScheme", {
  group = group,
  callback = set_highlights,
})
vim.api.nvim_create_autocmd("DiagnosticChanged", {
  group = group,
  callback = function()
    vim.cmd.redrawstatus()
  end,
})
vim.api.nvim_create_autocmd("LspProgress", {
  group = group,
  pattern = { "begin", "end" },
  callback = update_indicator,
})
vim.api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, {
  group = group,
  callback = update_indicator,
})
-- Check after filetype handlers have started clients, before LspAttach fires.
vim.api.nvim_create_autocmd({ "BufEnter", "FileType" }, {
  group = group,
  callback = vim.schedule_wrap(update_indicator),
})
update_indicator()
