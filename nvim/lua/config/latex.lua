local M = {}
local lists = { itemize = true, enumerate = true, description = true }
local api = vim.api

local function literal()
  return vim.fn["vimtex#syntax#in_comment"]() == 1
    or vim.fn["vimtex#syntax#in"]("texZoneVerb\\|texVerbZone\\|texMintedZone\\|texLstZone") == 1
end

function M.complete_environment(item)
  local name = item.label
  if not vim.b.vimtex or not name:match("^[%w*:@_-]+$") or item.insertTextFormat == 2 then
    return
  end
  local row, col = unpack(api.nvim_win_get_cursor(0))
  local line = api.nvim_get_current_line()
  local suffix = line:sub(col + 1)
  if line:sub(1, col):match("^%s*\\begin{(.+)$") ~= name or (suffix ~= "" and suffix ~= "}") or literal() then
    return
  end

  -- CompleteDone runs before native completion has finished its own edits.
  local buf, tick = api.nvim_get_current_buf(), api.nvim_buf_get_changedtick(0)
  vim.schedule(function()
    if
      api.nvim_get_current_buf() ~= buf
      or api.nvim_buf_get_changedtick(0) ~= tick
      or api.nvim_get_mode().mode ~= "i"
      or not vim.deep_equal(api.nvim_win_get_cursor(0), { row, col })
    then
      return
    end
    if vim.snippet.active() then
      vim.snippet.stop()
    end
    if suffix == "" then
      api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { "}" })
    end
    api.nvim_win_set_cursor(0, { row, col + 1 })
    local open, close = unpack(vim.fn["vimtex#env#get_surrounding"]("normal"))
    if open.lnum == row and close.name == name then
      return
    end
    local body = string.rep(" ", vim.fn.shiftwidth()) .. (lists[name] and "\\\\item " or "")
    vim.snippet.expand("\n" .. body .. "$0\n\\\\end{" .. name .. "}")
  end)
end

function M.enter()
  local row, col = unpack(api.nvim_win_get_cursor(0))
  local line = api.nvim_get_current_line()
  local prefix, body = line:match("^(%s*)\\item(.*)$")
  if not prefix or col ~= #line or not vim.b.vimtex or body:match("^%a") or literal() then
    return false
  end
  if not lists[vim.fn["vimtex#env#get_inner"]().name] then
    return false
  end
  if body:match("^%s*$") then
    api.nvim_set_current_line(prefix)
    api.nvim_win_set_cursor(0, { row, #prefix })
  else
    local next_item = prefix .. "\\item "
    api.nvim_buf_set_lines(0, row, row, false, { next_item })
    api.nvim_win_set_cursor(0, { row + 1, #next_item })
  end
  return true
end

local arguments = {}
for cmd in
  ("textbf textit emph texttt section subsection subsubsection sqrt includegraphics label ref eqref cite begin"):gmatch(
    "%S+"
  )
do
  arguments[cmd] = "{$1}$0"
end
arguments.frac = "{$1}{$2}$0"
arguments.href = arguments.frac

-- Native LSP completion keeps the original item for snippet expansion on accept.
function M.convert(item)
  local args = arguments[item.label]
  local edit = item.textEdit
  if item.label == "begin" and edit and item.insertTextFormat == 2 and edit.newText:match("^begin{") then
    edit.newText = "begin{$1}$0"
    return {}
  end
  if not args or not edit or edit.newText ~= item.label or item.insertTextFormat == 2 then
    return {}
  end
  local col = api.nvim_win_get_cursor(0)[2]
  local line = api.nvim_get_current_line()
  if
    not line:sub(1, col):match("\\%a*$")
    or line:sub(col + 1):match("^%a")
    or line:sub(col + 1):match("^%s*[*%[{]")
    or literal()
  then
    return {}
  end
  item.insertTextFormat = vim.lsp.protocol.InsertTextFormat.Snippet
  edit.newText = edit.newText .. args
  return {}
end

return M
