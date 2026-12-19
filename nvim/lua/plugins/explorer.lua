local util = require("config.util")

---@param dir? string
local function nerdtree(dir)
  return function()
    if dir then
      vim.cmd("NERDTreeToggle " .. vim.fn.fnameescape(dir))
    else
      vim.cmd("NERDTreeToggle")
    end
  end
end

return {
  {
    "preservim/nerdtree",
    cmd = { "NERDTree", "NERDTreeToggle", "NERDTreeFocus", "NERDTreeFind" },
    dependencies = { "Xuyuanp/nerdtree-git-plugin" },
    keys = {
      { "<leader>e", nerdtree(util.root()), desc = "Explorer NERDTree (Root Dir)" },
      { "<leader>E", nerdtree(), desc = "Explorer NERDTree (cwd)" },
      { "<leader>fe", nerdtree(util.root()), desc = "Explorer NERDTree (Root Dir)" },
      { "<leader>fE", nerdtree(), desc = "Explorer NERDTree (cwd)" },
    },
    init = function()
      -- NERDTree reads these globals when the plugin is sourced, so set them in `init`.
      vim.g.NERDTreeShowHidden = 1
      vim.g.NERDTreeMinimalUI = 1
      vim.g.NERDTreeDirSlash = 1
      vim.g.NERDTreeWinSize = 30
      vim.g.NERDTreeGitStatusUseNerdFonts = 1
      vim.g.NERDTreeGitStatusUpdateOnWrite = 1

      -- Open the tree on `nvim <dir>` instead of a netrw-less empty buffer.
      vim.api.nvim_create_autocmd("BufEnter", {
        group = vim.api.nvim_create_augroup("config_nerdtree_start_directory", { clear = true }),
        desc = "Start NERDTree with directory",
        once = true,
        callback = function()
          local stats = vim.uv.fs_stat(vim.fn.argv(0))
          if stats and stats.type == "directory" then
            vim.cmd("NERDTreeToggle " .. vim.fn.fnameescape(vim.fn.argv(0)))
          end
        end,
      })
    end,
  },
}
