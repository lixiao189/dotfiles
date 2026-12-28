-- Native autocompletion options and debounced LSP completion triggering.

local opt = vim.opt

opt.autocomplete = true
-- Delay buffer words past the 10ms LSP debounce so they don't preempt the LSP menu.
opt.autocompletedelay = 50
opt.complete = { ".^5", "w^5", "b^5", "u^5" }
opt.completeopt = { "menuone", "noinsert" }
opt.pumborder = "rounded" -- completion popup gets its own border ('winborder' does not apply)
opt.pumheight = 10
opt.pummaxwidth = 60

-- Debounce requests by 10ms manually: autotrigger hardcodes a 25ms first-open delay.
local completion_delay_ms = 10
local completion_timer = assert(vim.uv.new_timer())
local completion_generation = 0
---@type table<integer, table<string, boolean>>
local completion_triggers = {}
local last_pos ---@type { buf: integer, row: integer, col: integer }?
local inserted_char = false
local suppressed_done = false

local function cancel_completion()
  completion_generation = completion_generation + 1 -- Invalidate callbacks already queued on the main loop.
  completion_timer:stop()
end

---@param buf integer
---@param ctx lsp.CompletionContext
local function schedule_completion(buf, ctx)
  cancel_completion()
  local id = completion_generation
  completion_timer:start(
    completion_delay_ms,
    0,
    vim.schedule_wrap(function()
      if
        id ~= completion_generation
        or not vim.api.nvim_buf_is_valid(buf)
        or vim.api.nvim_get_current_buf() ~= buf
        or not vim.startswith(vim.api.nvim_get_mode().mode, "i")
      then
        return
      end
      vim.lsp.completion.get({ ctx = ctx })
    end)
  )
end

local group = vim.api.nvim_create_augroup("config_completion", { clear = true })

-- The PUM can keep filtering the same response as the user types.
-- Its edit range still refers to the line at request time.
local completion_context = {}
vim.api.nvim_create_autocmd("LspRequest", {
  group = group,
  callback = function(ev)
    local request = ev.data.request
    if request.method ~= "textDocument/completion" or request.type ~= "pending" then
      return
    end
    if ev.buf ~= vim.api.nvim_get_current_buf() or vim.api.nvim_get_mode().mode:sub(1, 1) ~= "i" then
      return
    end
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local contexts = completion_context[ev.buf] or {}
    contexts[ev.data.client_id] = { row = row, col = col, line = vim.api.nvim_get_current_line() }
    completion_context[ev.buf] = contexts
  end,
})

-- Native completion replaces up to the cursor, even when the edit extends past it.
local function fix_completion_range(buf)
  local completed = vim.v.completed_item
  local data = vim.tbl_get(completed, "user_data", "nvim", "lsp")
  local ctx = data and vim.tbl_get(completion_context, buf, data.client_id)
  if not ctx then
    return
  end
  local item = data.completion_item
  local edit = item and item.textEdit
  local range = edit and edit.range
  if
    not range
    or item.insertTextFormat == vim.lsp.protocol.InsertTextFormat.Snippet
    or completed.word ~= edit.newText
  then
    return
  end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local client = vim.lsp.get_client_by_id(data.client_id)
  if not client or row ~= ctx.row or range.start.line ~= row - 1 or range["end"].line ~= row - 1 then
    return
  end
  local encoding = client.offset_encoding
  local finish = vim.str_byteindex(ctx.line, encoding, range["end"].character, false)
  if finish <= ctx.col or vim.str_utfindex(ctx.line, encoding, finish) ~= range["end"].character then
    return
  end
  local start = col - #completed.word
  if start < 0 or start > ctx.col or vim.str_utfindex(ctx.line, encoding, start) ~= range.start.character then
    return
  end
  -- Items have no request ID. Require the entire expected PUM result before deleting anything.
  local suffix = ctx.line:sub(ctx.col + 1, finish)
  local expected = ctx.line:sub(1, start) .. completed.word .. ctx.line:sub(ctx.col + 1)
  if vim.endswith(completed.word, suffix) and vim.api.nvim_get_current_line() == expected then
    vim.api.nvim_buf_set_text(buf, row - 1, col, row - 1, col + #suffix, { "" })
  end
end

-- No completion in prompt/terminal buffers.
vim.api.nvim_create_autocmd("BufEnter", {
  group = group,
  callback = function(ev)
    local bt = vim.bo[ev.buf].buftype
    if bt == "prompt" or bt == "terminal" then
      vim.bo[ev.buf].autocomplete = false
    end
  end,
})

vim.api.nvim_create_autocmd("LspAttach", {
  group = group,
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    local buf = ev.buf
    if not client:supports_method("textDocument/completion", buf) or vim.bo[buf].filetype == "bigfile" then
      return
    end
    -- Also trigger on keyword chars, so the menu opens while typing identifiers.
    local provider = client.server_capabilities.completionProvider
    local triggers = provider.triggerCharacters or {}
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
    for i = 1, #chars do
      local char = chars:sub(i, i)
      if not vim.tbl_contains(triggers, char) then
        triggers[#triggers + 1] = char
      end
    end
    provider.triggerCharacters = triggers
    local buf_triggers = completion_triggers[buf] or {}
    for _, char in ipairs(triggers) do
      buf_triggers[char] = true
    end
    completion_triggers[buf] = buf_triggers
    local opts = { autotrigger = false }
    if client.name == "texlab" and vim.bo[buf].filetype == "tex" then
      opts.convert = require("config.latex").convert
    end
    vim.lsp.completion.enable(true, client.id, buf, opts)
  end,
})

vim.api.nvim_create_autocmd("InsertEnter", {
  group = group,
  callback = function(ev)
    inserted_char = false
    suppressed_done = false
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    last_pos = { buf = ev.buf, row = row, col = col }
  end,
})

vim.api.nvim_create_autocmd("CompleteDone", {
  group = group,
  callback = function(ev)
    local reason = vim.v.event.reason
    if reason == "accept" then
      fix_completion_range(ev.buf)
    end
    -- Refreshing an incomplete menu discards the old PUM after the new request.
    -- Keep that request's snapshot for the replacement menu.
    if reason == "cancel" or reason == "accept" then
      completion_context[ev.buf] = nil
      suppressed_done = true
    end
  end,
})

vim.api.nvim_create_autocmd("InsertCharPre", {
  group = group,
  callback = function(ev)
    inserted_char = true
    suppressed_done = false
    cancel_completion()
    local triggers = completion_triggers[ev.buf]
    if not triggers then
      return
    end
    local trigger_kind = vim.lsp.protocol.CompletionTriggerKind
    if vim.fn.pumvisible() ~= 0 then
      schedule_completion(ev.buf, { triggerKind = trigger_kind.TriggerForIncompleteCompletions })
    elseif triggers[vim.v.char] then
      schedule_completion(ev.buf, { triggerKind = trigger_kind.TriggerCharacter, triggerCharacter = vim.v.char })
    end
  end,
})

vim.api.nvim_create_autocmd("TextChangedP", {
  group = group,
  callback = function(ev)
    inserted_char = false
    suppressed_done = false
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    last_pos = { buf = ev.buf, row = row, col = col }
  end,
})

vim.api.nvim_create_autocmd("TextChangedI", {
  group = group,
  callback = function(ev)
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local was_inserted = inserted_char
    local was_suppressed = suppressed_done
    local prev = last_pos
    inserted_char = false
    suppressed_done = false
    last_pos = { buf = ev.buf, row = row, col = col }
    if was_inserted or was_suppressed or vim.fn.pumvisible() ~= 0 then
      return
    end
    local triggers = completion_triggers[ev.buf]
    if not triggers then
      return
    end
    if not prev or prev.buf ~= ev.buf or prev.row ~= row or col >= prev.col then
      return
    end
    cancel_completion()
    if col == 0 then
      return
    end
    local char = vim.api.nvim_get_current_line():sub(col, col)
    if triggers[char] then
      schedule_completion(ev.buf, { triggerKind = vim.lsp.protocol.CompletionTriggerKind.Invoked })
    end
  end,
})

vim.api.nvim_create_autocmd("InsertLeave", {
  group = group,
  callback = function(ev)
    completion_context[ev.buf] = nil
    cancel_completion()
    last_pos = nil
    inserted_char = false
    suppressed_done = false
  end,
})

vim.api.nvim_create_autocmd("BufUnload", {
  group = group,
  callback = function(ev)
    completion_triggers[ev.buf] = nil
    completion_context[ev.buf] = nil
  end,
})

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = group,
  callback = function()
    completion_timer:stop()
    completion_timer:close()
  end,
})
