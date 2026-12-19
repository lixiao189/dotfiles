-- Minimal native statusline: no plugin, no spinner animation, throttled LSP progress.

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

local THROTTLE_MS = 500
local MAX_LSP_WIDTH = 32
---@type table<integer, table<integer|string, { title: string, percentage: number? }>>
local lsp_active = {}
local cached_lsp_text = ""
local throttle_timer ---@type uv.uv_timer_t?

local function stop_throttle_timer()
  if not throttle_timer then
    return
  end
  throttle_timer:stop()
  throttle_timer:close()
  throttle_timer = nil
end

local function truncate(text, max)
  if vim.fn.strdisplaywidth(text) <= max then
    return text
  end
  local n = math.min(vim.fn.strchars(text), max)
  while n > 0 and vim.fn.strdisplaywidth(vim.fn.strcharpart(text, 0, n)) > max - 3 do
    n = n - 1
  end
  return vim.fn.strcharpart(text, 0, n) .. "..."
end

local function format_lsp_progress()
  local items = {}
  for client_id, tokens in pairs(lsp_active) do
    if not vim.lsp.get_client_by_id(client_id) or not next(tokens) then
      lsp_active[client_id] = nil
    else
      for _, item in pairs(tokens) do
        items[#items + 1] = item
      end
    end
  end
  if #items == 0 then
    return ""
  end

  table.sort(items, function(a, b)
    if a.title ~= b.title then
      return a.title < b.title
    end
    return (a.percentage or -1) < (b.percentage or -1)
  end)

  local parts, seen = {}, {}
  for _, item in ipairs(items) do
    local label
    if item.title ~= "" and type(item.percentage) == "number" then
      label = ("%s %d%%"):format(item.title, item.percentage)
    elseif item.title ~= "" then
      label = item.title
    elseif type(item.percentage) == "number" then
      label = ("%d%%"):format(item.percentage)
    else
      label = "LSP..."
    end
    if not seen[label] then
      seen[label] = true
      parts[#parts + 1] = label
    end
  end

  local text = truncate(table.concat(parts, ", "), MAX_LSP_WIDTH) .. "  "
  return (text:gsub("%%", "%%%%"))
end

local function flush_lsp_progress()
  local next_text = format_lsp_progress()
  if next_text == cached_lsp_text then
    return
  end
  cached_lsp_text = next_text
  if vim.fn.mode() ~= "c" then
    vim.cmd.redrawstatus()
  end
end

local function schedule_lsp_redraw(immediate)
  if immediate then
    stop_throttle_timer()
    flush_lsp_progress()
    return
  end
  if throttle_timer then
    return
  end
  throttle_timer = assert(vim.uv.new_timer())
  throttle_timer:start(
    THROTTLE_MS,
    0,
    vim.schedule_wrap(function()
      stop_throttle_timer()
      flush_lsp_progress()
    end)
  )
end

local function on_lsp_progress(ev)
  local value = vim.tbl_get(ev, "data", "params", "value")
  if type(value) ~= "table" or not value.kind then
    return
  end
  local client_id = ev.data.client_id
  local token = ev.data.params.token
  local was_idle = next(lsp_active) == nil

  if value.kind == "end" then
    local tokens = lsp_active[client_id]
    if tokens then
      tokens[token] = nil
      if not next(tokens) then
        lsp_active[client_id] = nil
      end
    end
    schedule_lsp_redraw(next(lsp_active) == nil)
    return
  end

  local tokens = lsp_active[client_id] or {}
  lsp_active[client_id] = tokens
  local prev = tokens[token]
  local title = prev and prev.title or ""
  if type(value.title) == "string" and value.title ~= "" then
    title = vim.trim(value.title:gsub("%s+", " "))
  end
  local percentage = prev and prev.percentage or nil
  if type(value.percentage) == "number" then
    percentage = math.floor(value.percentage)
  end
  tokens[token] = { title = title, percentage = percentage }

  schedule_lsp_redraw(was_idle)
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
  return (" %s  %%f%%m%%r%s%%<%%=%s%s%%l:%%c  %%p%%%% "):format(mode, git_branch(), cached_lsp_text, diagnostics())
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
  callback = on_lsp_progress,
})
vim.api.nvim_create_autocmd("LspDetach", {
  group = group,
  callback = function()
    vim.schedule(flush_lsp_progress)
  end,
})
vim.api.nvim_create_autocmd("VimLeavePre", {
  group = group,
  callback = stop_throttle_timer,
})
