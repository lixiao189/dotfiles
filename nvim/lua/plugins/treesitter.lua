local ensure_installed = {
  "bash",
  "c",
  "cmake",
  "cpp",
  "css",
  "diff",
  "go",
  "html",
  "javascript",
  "jsdoc",
  "json",
  "lua",
  "luadoc",
  "markdown",
  "markdown_inline",
  "objc",
  "printf",
  "python",
  "query",
  "regex",
  "rust",
  "swift",
  "toml",
  "tsx",
  "typescript",
  "vim",
  "vimdoc",
  "xml",
  "yaml",
  "zsh",
}

return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false, -- the main branch does not support lazy loading
  build = ":TSUpdate",
  config = function()
    local ts = require("nvim-treesitter")
    ts.install(ensure_installed)

    local available = {}
    for _, lang in ipairs(ts.get_available()) do
      available[lang] = true
    end

    ---@param buf integer
    ---@param lang string
    ---@return boolean handled False when the parser needs to be installed.
    local function attach(buf, lang)
      local has_lsp_fold, has_lsp_hl = false, false
      for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
        if client:supports_method("textDocument/foldingRange", buf) then
          has_lsp_fold = true
        end
        if
          client:supports_method("textDocument/semanticTokens/full", buf)
          or client:supports_method("textDocument/semanticTokens/range", buf)
        then
          has_lsp_hl = true
        end
      end

      local ft = vim.bo[buf].filetype
      local line_count = vim.api.nvim_buf_line_count(buf)
      if ft == "bigfile" or line_count > 5000 or vim.api.nvim_buf_get_offset(buf, line_count) > 512 * 1024 then
        -- Neovim's Lua and Markdown ftplugins already start the highlighter.
        vim.treesitter.stop(buf)
        if not has_lsp_hl and ft ~= "" and ft ~= "bigfile" and vim.bo[buf].syntax == "" then
          vim.bo[buf].syntax = ft
        end
        if not has_lsp_fold then
          for _, win in ipairs(vim.fn.win_findbuf(buf)) do
            vim.wo[win][0].foldmethod = "indent"
          end
        end
        return true
      end

      if not vim.treesitter.language.add(lang) then
        return false
      end
      if not has_lsp_hl then
        vim.treesitter.start(buf, lang)
      end
      if not has_lsp_fold then
        for _, win in ipairs(vim.fn.win_findbuf(buf)) do
          vim.wo[win][0].foldmethod = "expr"
          vim.wo[win][0].foldexpr = vim.treesitter.foldexpr
        end
      end
      if vim.treesitter.query.get(lang, "indents") then
        vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      end
      return true
    end

    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("config_treesitter", { clear = true }),
      callback = function(ev)
        -- VimTeX owns syntax and indentation.
        if ev.match == "tex" then
          return
        end
        local lang = vim.treesitter.language.get_lang(ev.match)
        if not lang or vim.bo[ev.buf].buftype ~= "" or attach(ev.buf, lang) then
          return
        end
        if available[lang] then
          ts.install(lang):await(function()
            vim.schedule(function()
              if vim.api.nvim_buf_is_loaded(ev.buf) and vim.bo[ev.buf].filetype == ev.match then
                attach(ev.buf, lang)
              end
            end)
          end)
        end
      end,
    })
  end,
}
