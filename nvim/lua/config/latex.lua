local M = {}
local lists = { itemize = true, enumerate = true, description = true }
local api = vim.api

local function literal()
  return vim.fn["vimtex#syntax#in_comment"]() == 1
    or vim.fn["vimtex#syntax#in"]("texZoneVerb\\|texVerbZone\\|texMintedZone\\|texLstZone") == 1
end

-- Count nested environments of the same name, including starred forms.
local function has_end(row, name)
  local depth = 0
  for i = row + 1, vim.fn.line("$") do
    local line = vim.fn.getline(i):gsub("%%.*", "")
    for cmd, env in line:gmatch("\\(%a+){([^}]+)}") do
      if env == name then
        if cmd == "begin" then
          depth = depth + 1
        elseif cmd == "end" then
          if depth == 0 then
            return true
          end
          depth = depth - 1
        end
      end
    end
  end
  return false
end

function M.enter()
  local row, col = unpack(api.nvim_win_get_cursor(0))
  local line = api.nvim_get_current_line()
  if col ~= #line or not vim.b.vimtex then
    return false
  end
  local indent, name, rest = line:match("^(%s*)\\begin{([%w*:@_-]+)}(.*)$")
  local prefix, body = line:match("^(%s*)\\item(.*)$")
  if not name and not prefix then
    return false
  end
  if literal() then
    return false
  end

  local lines
  if name then
    -- Syntax highlighting can lag behind edits in literal environments.
    local verb = [[{\%(verbatim\*\?\|Verbatim\|lstlisting\|minted\|comment\)}]]
    if vim.fn.searchpair([[\\begin]] .. verb, "", [[\\end]] .. verb, "bnW", "", 0, 40) > 0 then
      return false
    end
    if rest:gsub("%b[]", ""):gsub("%b{}", ""):find("%S") then
      return false
    end
    local inner = indent .. string.rep(" ", vim.fn.shiftwidth())
    lines = { inner .. (lists[name] and "\\item " or "") }
    if not has_end(row, name) then
      table.insert(lines, indent .. "\\end{" .. name .. "}")
    end
  else
    local env = vim.fn["vimtex#env#get_inner"]()
    if not lists[env.name] or body:match("^%a") then
      return false
    end
    if body:match("^%s*$") then
      api.nvim_set_current_line(prefix)
      api.nvim_win_set_cursor(0, { row, #prefix })
      return true
    end
    lines = { prefix .. "\\item " }
  end
  api.nvim_buf_set_lines(0, row, row, false, lines)
  api.nvim_win_set_cursor(0, { row + 1, #lines[1] })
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
