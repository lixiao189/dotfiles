-- Native autocompletion options and debounced LSP completion triggering.

local opt = vim.opt

opt.autocomplete = true
-- Give automatic keyword completion a short delay.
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
---@type table<string, boolean>
local keyword_chars = {}
do
  local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
  for i = 1, #chars do
    keyword_chars[chars:sub(i, i)] = true
  end
end
local last_pos ---@type { buf: integer, row: integer, col: integer }?
local inserted_char = false
local suppressed_done = false

local function cancel_completion()
  completion_generation = completion_generation + 1 -- Invalidate callbacks already queued on the main loop.
  completion_timer:stop()
end

-- Native completion merges previous menu entries before the new LSP results.
-- Keep the original keyword order even though table.sort is unstable.
local word_order = {}
local selected_word
local dismissed = false

-- Let native keyword collection finish before even a fast server replies.
-- autocompletedelay is global, so scope the change to the insert session.
local saved_delay
local function start_keyword_completion()
  if not saved_delay then
    saved_delay = vim.o.autocompletedelay
    vim.o.autocompletedelay = 0
  end
end
local function compare_completion(a, b)
  local left = vim.tbl_get(a, "user_data", "nvim", "lsp", "completion_item")
  local right = vim.tbl_get(b, "user_data", "nvim", "lsp", "completion_item")
  if left and right then
    local x = left.sortText ~= "" and left.sortText or left.label
    local y = right.sortText ~= "" and right.sortText or right.label
    if x ~= y then
      return x < y
    end
    return left.label < right.label
  end
  if left or right then
    return left ~= nil
  end
  return (word_order[a.word] or math.huge) < (word_order[b.word] or math.huge)
end

local function request_completion(ctx)
  local menu = vim.fn.complete_info({ "mode", "selected", "auto" })
  if menu.mode == "keyword" and menu.selected >= 0 then
    return
  end
  -- get() skips requests while a complete keyword menu is visible. Temporarily
  -- clear only automatic, unselected words, then restore them during the request.
  if menu.mode == "keyword" and menu.auto == 1 and vim.fn.pumvisible() == 1 then
    local matches = vim.fn.complete_info({ "matches" }).matches
    local prefix = vim.api.nvim_get_current_line():sub(1, vim.api.nvim_win_get_cursor(0)[2])
    local start = vim.fn.match(prefix, [[\k*$]]) + 1
    vim.fn.complete(start, {})
    vim.lsp.completion.get({ ctx = ctx })
    local opts = vim.opt_local.completeopt:get()
    vim.opt_local.completeopt:append("noselect")
    vim.fn.complete(start, matches)
    vim.opt_local.completeopt = opts
  else
    vim.lsp.completion.get({ ctx = ctx })
  end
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
      request_completion(ctx)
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

vim.api.nvim_create_autocmd("CompleteDonePre", {
  group = group,
  callback = function(ev)
    if completion_triggers[ev.buf] then
      local item = vim.fn.complete_info({ "completed" }).completed
      selected_word = item and word_order[item.word] and item.word or nil
    end
  end,
})

-- A slow server can refresh the menu after the user navigates or cancels.
-- CompleteChanged runs under textlock, so adjust only the same menu on the next tick.
vim.api.nvim_create_autocmd("CompleteChanged", {
  group = group,
  callback = function(ev)
    if not completion_triggers[ev.buf] then
      return
    end
    local info = vim.fn.complete_info({ "mode", "selected", "completed" })
    if info.mode == "keyword" then
      word_order = {}
      for i, item in ipairs(vim.fn.complete_info({ "matches" }).matches) do
        word_order[item.word] = i
      end
    elseif info.mode ~= "eval" then
      return
    end
    local word = selected_word
    selected_word = nil
    if dismissed or (word and info.selected == 0 and info.completed and info.completed.word ~= word) then
      local generation = completion_generation
      vim.schedule(function()
        if
          generation ~= completion_generation
          or ev.buf ~= vim.api.nvim_get_current_buf()
          or vim.fn.pumvisible() == 0
        then
          return
        end
        if dismissed then
          vim.fn.complete(vim.api.nvim_win_get_cursor(0)[2] + 1, {})
        elseif word and vim.fn.complete_info({ "selected" }).selected == 0 then
          for i, item in ipairs(vim.fn.complete_info({ "matches" }).matches) do
            if item.word == word then
              vim.api.nvim_select_popupmenu_item(i - 1, false, false, {})
              break
            end
          end
        end
      end)
    end
  end,
})

-- Telescope sets buftype after BufEnter, before FileType.
vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = "TelescopePrompt",
  callback = function(ev)
    vim.bo[ev.buf].autocomplete = false
  end,
})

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
    -- Keep only the server's own triggerCharacters; identifier chars trigger via Invoked.
    local provider = client.server_capabilities.completionProvider
    local buf_triggers = completion_triggers[buf] or {}
    for _, char in ipairs(provider.triggerCharacters or {}) do
      buf_triggers[char] = true
    end
    completion_triggers[buf] = buf_triggers
    if buf == vim.api.nvim_get_current_buf() and vim.api.nvim_get_mode().mode:sub(1, 1) == "i" then
      start_keyword_completion()
    end
    local opts = { autotrigger = false, cmp = compare_completion }
    if client.name == "texlab" and vim.bo[buf].filetype == "tex" then
      opts.convert = require("config.latex").convert
    end
    vim.lsp.completion.enable(true, client.id, buf, opts)
  end,
})

vim.api.nvim_create_autocmd("InsertEnter", {
  group = group,
  callback = function(ev)
    if completion_triggers[ev.buf] then
      start_keyword_completion()
    end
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
      if vim.bo[ev.buf].filetype == "tex" then
        local data = vim.tbl_get(vim.v.completed_item, "user_data", "nvim", "lsp")
        local client = data and vim.lsp.get_client_by_id(data.client_id)
        if client and client.name == "texlab" then
          require("config.latex").complete_environment(data.completion_item)
        end
      end
    end
    -- Refreshing an incomplete menu discards the old PUM after the new request.
    -- Keep that request's snapshot for the replacement menu.
    if reason == "cancel" or reason == "accept" then
      cancel_completion()
      completion_context[ev.buf] = nil
      selected_word = nil
      dismissed = true
      suppressed_done = true
    end
  end,
})

vim.api.nvim_create_autocmd("InsertCharPre", {
  group = group,
  callback = function(ev)
    selected_word = nil
    dismissed = false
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
    elseif keyword_chars[vim.v.char] then
      schedule_completion(ev.buf, { triggerKind = trigger_kind.Invoked })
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
    if triggers[char] or keyword_chars[char] then
      dismissed = false
      schedule_completion(ev.buf, { triggerKind = vim.lsp.protocol.CompletionTriggerKind.Invoked })
    end
  end,
})

vim.api.nvim_create_autocmd("InsertLeave", {
  group = group,
  callback = function(ev)
    if saved_delay then
      vim.o.autocompletedelay = saved_delay
      saved_delay = nil
    end
    completion_context[ev.buf] = nil
    cancel_completion()
    selected_word = nil
    dismissed = false
    word_order = {}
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
