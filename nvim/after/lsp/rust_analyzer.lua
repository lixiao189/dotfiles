-- rust-analyzer comes from rustup (`rustup component add rust-analyzer`), mason is only the fallback.
---@type vim.lsp.Config
return {
  settings = {
    ["rust-analyzer"] = {
      cargo = {
        allFeatures = true,
        loadOutDirsFromCheck = true,
        buildScripts = { enable = true },
      },
      check = { command = "clippy" },
      procMacro = { enable = true },
      files = {
        exclude = { ".direnv", ".git", ".jj", "target" },
        watcher = vim.fn.has("mac") == 1 and "client" or "server",
      },
    },
  },
}
