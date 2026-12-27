local util = require("config.util")

local function toggle_root()
  require("nvim-tree.api").tree.toggle({ path = util.root(), find_file = true })
end

local function toggle_cwd()
  require("nvim-tree.api").tree.toggle({ path = vim.fn.getcwd(), find_file = true })
end

return {
  {
    "nvim-tree/nvim-tree.lua",
    -- Let nvim-tree handle the first BufEnter when starting with a directory.
    lazy = vim.fn.isdirectory(vim.fn.argv(0)) == 0,
    cmd = { "NvimTreeOpen", "NvimTreeToggle", "NvimTreeFocus", "NvimTreeFindFile", "NvimTreeFindFileToggle" },
    keys = {
      { "<leader>e", toggle_root, desc = "Explorer NvimTree (Root Dir)" },
      { "<leader>E", toggle_cwd, desc = "Explorer NvimTree (cwd)" },
      { "<leader>fe", toggle_root, desc = "Explorer NvimTree (Root Dir)" },
      { "<leader>fE", toggle_cwd, desc = "Explorer NvimTree (cwd)" },
    },
    opts = {
      view = { width = 30 },
      update_focused_file = { enable = true },
      filters = { dotfiles = false, git_ignored = false },
      renderer = {
        add_trailing = true,
        highlight_git = "name",
        icons = {
          show = { file = false, folder = false },
          glyphs = {
            git = {
              unstaged = "M",
              staged = "S",
              unmerged = "U",
              renamed = "R",
              untracked = "?",
              deleted = "D",
              ignored = "!",
            },
          },
        },
      },
      git = { enable = true },
    },
  },
}
