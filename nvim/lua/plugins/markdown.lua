return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = { marksman = {} },
      tools = { "markdown-toc" },
    },
  },
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = { markdown = { "prettier", "markdown-toc" } },
      formatters = {
        ["markdown-toc"] = {
          condition = function(_, ctx)
            return vim.iter(vim.api.nvim_buf_get_lines(ctx.buf, 0, -1, false)):any(function(line)
              return line:find("<!%-%- toc %-%->") ~= nil
            end)
          end,
        },
      },
    },
  },
  {
    "iamcco/markdown-preview.nvim",
    ft = "markdown",
    -- From npm, not the prebuilt binary: its GitHub release download often times out.
    build = "cd app && npx --yes yarn install",
    init = function()
      vim.g.mkdp_auto_close = 0
    end,
    keys = {
      { "<leader>cp", ft = "markdown", "<cmd>MarkdownPreviewToggle<cr>", desc = "Markdown Preview" },
    },
  },
}
