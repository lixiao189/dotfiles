if not vim.g.loaded_cfilter then
  pcall(vim.cmd.packadd, "cfilter")
end

local buf = vim.api.nvim_get_current_buf()

local function is_loclist()
  local info = vim.fn.getwininfo(vim.api.nvim_get_current_win())[1]
  return info ~= nil and info.loclist == 1
end

local function get_list()
  if is_loclist() then
    return vim.fn.getloclist(0, { items = 0, title = 0 }), true
  end
  return vim.fn.getqflist({ items = 0, title = 0 }), false
end

local function set_list(items, title, loc, cursor_line)
  if loc then
    vim.fn.setloclist(0, {}, "r", { items = items, title = title })
  else
    vim.fn.setqflist({}, "r", { items = items, title = title })
  end
  if #items > 0 then
    vim.api.nvim_win_set_cursor(0, { math.max(1, math.min(cursor_line, #items)), 0 })
  end
end

---@param first integer
---@param last integer
local function remove_range(first, last)
  local info, loc = get_list()
  local items = info.items
  if #items == 0 then
    return
  end
  first = math.max(1, math.min(first, #items))
  last = math.max(first, math.min(last, #items))
  for i = last, first, -1 do
    table.remove(items, i)
  end
  set_list(items, info.title, loc, first)
end

---@param delta integer
local function move_item(delta)
  local info, loc = get_list()
  local items = info.items
  local cur = vim.api.nvim_win_get_cursor(0)[1]
  local target = cur + delta
  if target < 1 or target > #items then
    return
  end
  items[cur], items[target] = items[target], items[cur]
  set_list(items, info.title, loc, target)
end

vim.keymap.set("n", "dd", function()
  local cur = vim.api.nvim_win_get_cursor(0)[1]
  remove_range(cur, cur + vim.v.count1 - 1)
end, { buffer = buf, silent = true, desc = "Remove Quickfix Item" })

vim.keymap.set("x", "d", function()
  local a = vim.fn.line("v")
  local b = vim.fn.line(".")
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
  remove_range(math.min(a, b), math.max(a, b))
end, { buffer = buf, silent = true, desc = "Remove Selected Quickfix Items" })

vim.keymap.set("n", "J", function()
  move_item(1)
end, { buffer = buf, silent = true, desc = "Move Quickfix Item Down" })

vim.keymap.set("n", "K", function()
  move_item(-1)
end, { buffer = buf, silent = true, desc = "Move Quickfix Item Up" })
