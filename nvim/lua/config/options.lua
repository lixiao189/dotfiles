vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.g.autoformat = false -- format on save (toggle with <leader>uf / <leader>uF)

-- Native message/cmdline UI: no "Press ENTER", highlighted cmdline, `g<` pager.
require("vim._core.ui2").enable({})

local opt = vim.opt

opt.autowrite = true
-- Sync with system clipboard, except over SSH where OSC 52 is used on demand
opt.clipboard = vim.env.SSH_CONNECTION and "" or "unnamedplus"

-- Async pbcopy: the stock provider blocks ~7ms on every yank/delete.
if vim.fn.has("mac") == 1 then
  ---@type { text: string, lines: string[], regtype: string }?
  local last
  local pending, running = false, false
  local function flush()
    if running or not pending or not last then
      return
    end
    running, pending = true, false
    vim.system({ "pbcopy" }, { stdin = last.text }, function()
      running = false
      vim.schedule(flush)
    end)
  end
  local function copy(lines, regtype)
    last = { text = table.concat(lines, "\n"), lines = lines, regtype = regtype }
    pending = true
    flush()
  end
  local function paste()
    if last and (pending or running) then
      return { last.lines, last.regtype }
    end
    local text = vim.system({ "pbpaste" }):wait().stdout or ""
    if last and text == last.text then
      return { last.lines, last.regtype }
    end
    return vim.split(text, "\n", { plain = true })
  end
  vim.g.clipboard = {
    name = "pbcopy-async",
    copy = { ["+"] = copy, ["*"] = copy },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end
opt.autocomplete = true
-- Delay buffer words past the 10ms LSP debounce so they don't preempt the LSP menu.
opt.autocompletedelay = 50
opt.complete = { ".^5", "w^5", "b^5", "u^5" }
opt.completeopt = { "menuone", "noinsert", "popup", "fuzzy" }
opt.conceallevel = 0
opt.confirm = true
opt.cursorline = false
opt.expandtab = true
opt.fillchars = { foldopen = "\u{f078}", foldclose = "\u{f054}", fold = " ", foldsep = " ", diff = "╱", eob = " " }
opt.foldlevel = 99
opt.foldmethod = "indent"
opt.foldtext = ""
opt.grepprg = "rg --vimgrep"
opt.ignorecase = true
opt.jumpoptions = "view"
opt.laststatus = 3
opt.linebreak = true
opt.mouse = "a"
opt.number = true
opt.pumborder = "rounded" -- completion popup gets its own border ('winborder' does not apply)
opt.pumheight = 10
opt.pummaxwidth = 60
opt.relativenumber = false
opt.ruler = false
opt.scrolloff = 4
opt.sessionoptions = { "buffers", "curdir", "tabpages", "winsize", "help", "globals", "skiprtp", "folds" }
opt.shiftround = true
opt.shiftwidth = 4
opt.shortmess:append({ W = true, I = true, c = true })
opt.showmode = false
opt.sidescrolloff = 8
opt.signcolumn = "yes"
opt.smartcase = true
opt.smartindent = true
opt.softtabstop = 4
opt.smoothscroll = false
opt.splitbelow = true
opt.splitkeep = "screen"
opt.splitright = true
opt.tabstop = 4
opt.timeoutlen = 300
opt.ttimeoutlen = 10
opt.undofile = true
opt.undolevels = 10000
opt.updatetime = 300
opt.virtualedit = "block"
opt.wildmode = "longest:full,full"
opt.winborder = "rounded"
opt.winminwidth = 5
opt.wrap = false

vim.lsp.log.set_level("off")
