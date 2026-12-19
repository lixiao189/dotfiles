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

local uv = vim.uv

-- Match VS Code's status bar progress behavior (ProgressService.withWindowProgress):
--   * appear only if work lasts at least SHOW_DELAY (150ms);
--   * once shown, stay visible for at least MIN_VISIBLE (150ms) after work ends.
-- That keeps the dot close to the actual state while suppressing the flurry of
-- short-lived progress tokens servers emit.
local SHOW_DELAY = 150
local MIN_VISIBLE = 150
-- Coalesce statusline redraws (mainly diagnostic storms) into at most one
-- redraw per interval; 50ms is imperceptible.
local REDRAW_INTERVAL = 50

-- Reserve a fixed-width slot so showing/hiding the dot never shifts the rest of
-- the statusline (VS Code gets this for free with a fixed-width spinning icon).
local BUSY_TEXT = "●  "
local IDLE_TEXT = "   "

local visible = false
local indicator = IDLE_TEXT
local busy_since
local last_busy
local timer_armed_at

local timer = assert(uv.new_timer())
local redraw_timer = assert(uv.new_timer())
local redraw_scheduled = false

local function lsp_busy()
  -- Neovim tracks unfinished work by token, independently for each client.
  for _, client in ipairs(vim.lsp.get_clients({ _uninitialized = true })) do
    if not client:is_stopped() and (not client.initialized or next(client.progress.pending)) then
      return true
    end
  end
  return false
end

local function request_redraw()
  if redraw_scheduled then
    return
  end
  redraw_scheduled = true
  redraw_timer:start(REDRAW_INTERVAL, 0, function()
    redraw_scheduled = false
    vim.schedule(function()
      if vim.fn.mode() ~= "c" then
        vim.cmd.redrawstatus()
      end
    end)
  end)
end

local function update_indicator()
  local now = uv.now()
  local busy = lsp_busy()

  if busy then
    busy_since = busy_since or now
    last_busy = now
  else
    busy_since = nil
  end

  local show
  if busy then
    -- Once shown, stay solid as long as any work is pending.
    show = visible or (now - busy_since) >= SHOW_DELAY
  else
    -- Bridge short idle gaps between bursts, measured from the last activity.
    show = visible and last_busy ~= nil and (now - last_busy) < MIN_VISIBLE
  end

  if show ~= visible then
    visible = show
    indicator = show and BUSY_TEXT or IDLE_TEXT
    request_redraw()
  end

  -- Wake up again only when the state can change without another event.
  local next_at
  if show and not busy then
    next_at = last_busy + MIN_VISIBLE
  elseif not show and busy then
    next_at = busy_since + SHOW_DELAY
  end

  if next_at then
    if timer_armed_at ~= next_at then
      timer_armed_at = next_at
      timer:stop()
      timer:start(math.max(0, next_at - uv.now()), 0, function()
        timer_armed_at = nil
        vim.schedule(update_indicator)
      end)
    end
  elseif timer_armed_at then
    timer_armed_at = nil
    timer:stop()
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
  callback = request_redraw,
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
vim.api.nvim_create_autocmd("VimLeavePre", {
  group = group,
  callback = function()
    timer:stop()
    redraw_timer:stop()
    timer:close()
    redraw_timer:close()
  end,
})
