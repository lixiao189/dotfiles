---@type vim.lsp.Config
return {
  settings = {
    texlab = {
      build = { onSave = false }, -- VimTeX manages continuous compilation.
    },
  },
}
