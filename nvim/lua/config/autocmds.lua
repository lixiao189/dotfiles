local function augroup(name)
  return vim.api.nvim_create_augroup("config_" .. name, { clear = true })
end
local autocmd = vim.api.nvim_create_autocmd

-- Detect very large or minified files early so LSP, Treesitter, and syntax stay off.
vim.filetype.add({
  pattern = {
    [".*"] = {
      function(path, buf)
        if not path or not buf or vim.bo[buf].filetype == "bigfile" then
          return
        end
        if path ~= vim.fs.normalize(vim.api.nvim_buf_get_name(buf)) then
          return
        end
        local size = vim.fn.getfsize(path)
        if size <= 0 then
          return
        end
        if size > 5 * 1024 * 1024 then
          return "bigfile"
        end
        local lines = vim.api.nvim_buf_line_count(buf)
        if lines > 0 and (size - lines) / lines > 2000 then
          return "bigfile"
        end
      end,
      { priority = math.huge },
    },
  },
})

autocmd("FileType", {
  group = augroup("bigfile"),
  pattern = "bigfile",
  callback = function(ev)
    vim.b[ev.buf].minipairs_disable = true
    vim.treesitter.stop(ev.buf)
    vim.bo[ev.buf].syntax = ""
    vim.bo[ev.buf].swapfile = false
    vim.bo[ev.buf].undofile = false
    for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
      vim.wo[win][0].foldmethod = "indent"
      vim.wo[win][0].conceallevel = 0
    end
  end,
})

autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
  group = augroup("checktime"),
  callback = function()
    if vim.o.buftype ~= "nofile" then
      vim.cmd("checktime")
    end
  end,
})

-- Highlight yanked text.
autocmd("TextYankPost", {
  group = augroup("highlight_op"),
  callback = function()
    vim.hl.hl_op()
  end,
})

-- Sync yanks (y/yy/Y) to system clipboard without polluting it on deletes/cuts (d/dd/x/c).
if not vim.env.SSH_CONNECTION then
  autocmd("TextYankPost", {
    group = augroup("yank_to_clipboard"),
    callback = function()
      local ev = vim.v.event
      if ev.operator == "y" and ev.regname == "" then
        vim.fn.setreg("+", ev.regcontents, ev.regtype)
      end
    end,
  })
end

autocmd("VimResized", {
  group = augroup("resize_splits"),
  callback = function()
    local current_tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. current_tab)
  end,
})

autocmd("BufReadPost", {
  group = augroup("last_loc"),
  callback = function(ev)
    local exclude = { gitcommit = true }
    if exclude[vim.bo[ev.buf].filetype] or vim.b[ev.buf].last_loc_done then
      return
    end
    vim.b[ev.buf].last_loc_done = true
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = {
    "gitsigns-blame",
    "grug-far",
    "help",
    "nvim-undotree",
    "qf",
    "query",
  },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.schedule(function()
      vim.keymap.set("n", "q", function()
        vim.cmd("close")
        pcall(vim.api.nvim_buf_delete, ev.buf, { force = true })
      end, { buffer = ev.buf, silent = true, desc = "Quit buffer" })
    end)
  end,
})

autocmd("FileType", {
  group = augroup("man_unlisted"),
  pattern = "man",
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
  end,
})

-- Frontend, config, Lua, Markdown and C/C++ stay at 2 spaces (C matches the LLVM/Google default);
-- everything else inherits the global 4.
autocmd("FileType", {
  group = augroup("indent_width_2"),
  pattern = {
    "astro",
    "c",
    "cpp",
    "css",
    "cuda",
    "html",
    "javascript",
    "javascriptreact",
    "json",
    "json5",
    "jsonc",
    "less",
    "lua",
    "markdown",
    "objc",
    "objcpp",
    "sass",
    "scss",
    "svelte",
    "tex",
    "toml",
    "typescript",
    "typescriptreact",
    "vue",
    "yaml",
  },
  callback = function()
    vim.bo.expandtab = true
    vim.bo.shiftwidth = 2
    vim.bo.softtabstop = 2
    vim.bo.tabstop = 2
  end,
})

-- Most ftplugins add "c"/"r"/"o" back to 'formatoptions', so strip them per buffer.
autocmd("FileType", {
  group = augroup("formatoptions"),
  callback = function()
    vim.opt_local.formatoptions:remove({ "c", "r", "o" })
  end,
})

autocmd("FileType", {
  group = augroup("json_conceal"),
  pattern = { "json", "jsonc", "json5" },
  callback = function()
    vim.opt_local.conceallevel = 0
  end,
})

autocmd("BufWritePre", {
  group = augroup("auto_create_dir"),
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then
      return
    end
    local file = vim.uv.fs_realpath(ev.match) or ev.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})
