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
    ---@param exclude_client_id? integer
    ---@return boolean has_lsp_fold, boolean has_lsp_hl
    local function lsp_caps(buf, exclude_client_id)
      local has_lsp_fold, has_lsp_hl = false, false
      for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
        if client.id ~= exclude_client_id then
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
      end
      return has_lsp_fold, has_lsp_hl
    end

    ---@param buf integer
    local function set_indent_fold(buf)
      for _, win in ipairs(vim.fn.win_findbuf(buf)) do
        vim.wo[win][0].foldmethod = "indent"
      end
    end

    ---@param buf integer
    ---@param lang string
    ---@param exclude_client_id? integer
    ---@return boolean handled False when the parser needs to be installed.
    local function attach(buf, lang, exclude_client_id)
      local ft = vim.bo[buf].filetype
      if ft == "bigfile" then
        vim.treesitter.stop(buf)
        set_indent_fold(buf)
        return true
      end

      local has_lsp_fold, has_lsp_hl = lsp_caps(buf, exclude_client_id)

      if ft ~= "" and vim.bo[buf].syntax == "" then
        vim.bo[buf].syntax = ft
      end

      if not vim.treesitter.language.add(lang) then
        if not has_lsp_fold then
          set_indent_fold(buf)
        end
        return false
      end
      if has_lsp_hl then
        vim.treesitter.stop(buf)
      else
        vim.treesitter.start(buf, lang)
        -- vim.treesitter.start() clears 'syntax'; restore it so native syntax stays active.
        if ft ~= "" and vim.bo[buf].syntax == "" then
          vim.bo[buf].syntax = ft
        end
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

    local augroup = vim.api.nvim_create_augroup("config_treesitter", { clear = true })

    vim.api.nvim_create_autocmd("FileType", {
      group = augroup,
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

    vim.api.nvim_create_autocmd("LspDetach", {
      group = augroup,
      callback = function(ev)
        local buf = ev.buf
        if not vim.api.nvim_buf_is_loaded(buf) or vim.bo[buf].buftype ~= "" then
          return
        end
        local ft = vim.bo[buf].filetype
        if ft == "bigfile" then
          set_indent_fold(buf)
          return
        end
        local lang = ft ~= "" and ft ~= "tex" and vim.treesitter.language.get_lang(ft) or nil
        if not lang then
          local has_lsp_fold = lsp_caps(buf, ev.data.client_id)
          if not has_lsp_fold then
            set_indent_fold(buf)
          end
          return
        end
        attach(buf, lang, ev.data.client_id)
      end,
    })
  end,
}
