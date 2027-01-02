return {
  "lervag/vimtex",
  lazy = false, -- Skim starts a headless instance for :VimtexInverseSearch.
  init = function()
    vim.g.tex_flavor = "latex"
    vim.g.vimtex_compiler_latexmk_engines = { _ = "-xelatex" }
    if vim.fn.has("mac") == 1 then
      vim.g.vimtex_view_method = "skim"
    elseif vim.fn.executable("zathura") == 1 then
      vim.g.vimtex_view_method = "zathura"
    end
    vim.g.vimtex_complete_enabled = 0
    vim.g.vimtex_mappings_disable = { n = { "K" } } -- Keep LSP hover.
  end,
}
