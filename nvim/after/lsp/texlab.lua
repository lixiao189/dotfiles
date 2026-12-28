---@type vim.lsp.Config
return {
  -- Keep standalone projects scoped to the file's directory when no marker exists.
  root_dir = function(bufnr, on_dir)
    local root = vim.fs.root(bufnr, vim.lsp.config.texlab.root_markers)
    on_dir(root or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
  end,
  settings = {
    texlab = {
      build = { onSave = false }, -- VimTeX manages continuous compilation.
    },
  },
}
