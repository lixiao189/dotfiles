vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.g.autoformat = false -- format on save (toggle with <leader>uf / <leader>uF)

-- Native message/cmdline UI: no "Press ENTER", highlighted cmdline, `g<` pager.
require("vim._core.ui2").enable({})

local opt = vim.opt

opt.autowrite = true
-- Keep deletes/cuts in the unnamed register; yanks sync to `+` via TextYankPost.
opt.clipboard = ""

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
elseif vim.env.SSH_CONNECTION then
  -- Over SSH, push yanks to the local terminal clipboard via OSC 52;
  -- keep paste local to avoid terminal read-permission prompts.
  local osc52 = require("vim.ui.clipboard.osc52")
  local function paste()
    return { vim.fn.getreg('"', 1, true), vim.fn.getregtype('"') }
  end
  vim.g.clipboard = {
    name = "osc52",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end
opt.conceallevel = 0
opt.confirm = true
opt.cursorline = false
opt.expandtab = true
opt.fillchars = { foldopen = "\u{f078}", foldclose = "\u{f054}", fold = " ", foldsep = " ", diff = "╱", eob = " " }
opt.foldlevel = 99
opt.foldmethod = "indent"
opt.foldtext = ""
opt.grepprg = "rg --vimgrep"
opt.ignorecase = false
opt.jumpoptions = "view"
opt.laststatus = 3
opt.linebreak = true
opt.mouse = "a"
opt.number = true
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
