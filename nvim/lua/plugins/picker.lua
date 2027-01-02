local util = require("config.util")

---@param name string
---@param opts? table|fun():table
local function pick(name, opts)
  return function()
    require("telescope.builtin")[name](type(opts) == "function" and opts() or vim.deepcopy(opts or {}))
  end
end

local function root()
  return { cwd = util.root() }
end

local todo_keywords = { "TODO", "FIX", "FIXME", "BUG", "HACK", "WARN", "PERF", "NOTE" }

---@param keywords string[]
---@return fun():table
local function todo(keywords)
  return function()
    return { search = [[\b(]] .. table.concat(keywords, "|") .. [[):]], use_regex = true, cwd = util.root() }
  end
end

local function visual_grep(scope)
  return function()
    local opts = scope and scope() or {}
    local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
    vim.cmd.normal({ vim.keycode("<Esc>"), bang = true })
    opts.search = table.concat(lines, "\n")
    opts.additional_args = { "--multiline" }
    require("telescope.builtin").grep_string(opts)
  end
end

local extra = require("config.picker_extra")

local function files_with(option)
  return function(buf)
    local state = require("telescope.actions.state")
    local opts = { cwd = state.get_current_picker(buf).cwd, default_text = state.get_current_line(), [option] = true }
    require("telescope.actions").close(buf)
    require("telescope.builtin").find_files(opts)
  end
end

local function selection_window()
  if vim.bo.buftype == "" then
    return 0
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_config(win).relative == "" and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "" then
      return win
    end
  end
  return 0
end

return {
  {
    "nvim-telescope/telescope.nvim",
    cmd = "Telescope",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "debugloop/telescope-undo.nvim",
    },
    keys = {
      -- files
      { "<leader><space>", pick("find_files", root), desc = "Find Files (Root Dir)" },
      { "<leader>,", pick("buffers"), desc = "Buffers" },
      { "<leader>/", pick("live_grep", root), desc = "Grep (Root Dir)" },
      { "<leader>:", pick("command_history"), desc = "Command History" },
      { "<leader>fb", pick("buffers", { ignore_current_buffer = true }), desc = "Buffers" },
      {
        "<leader>fB",
        extra.all_buffers,
        desc = "Buffers (all)",
      },
      { "<leader>fc", pick("find_files", { cwd = vim.fn.stdpath("config") }), desc = "Find Config File" },
      { "<leader>ff", pick("find_files", root), desc = "Find Files (Root Dir)" },
      { "<leader>fF", pick("find_files"), desc = "Find Files (cwd)" },
      { "<leader>fg", pick("git_files"), desc = "Find Files (git-files)" },
      { "<leader>fr", pick("oldfiles"), desc = "Recent" },
      { "<leader>fR", pick("oldfiles", { cwd_only = true }), desc = "Recent (cwd)" },
      -- search
      { "<leader>s/", pick("search_history"), desc = "Search History" },
      { '<leader>s"', pick("registers"), desc = "Registers" },
      { "<leader>sa", pick("autocommands"), desc = "Autocmds" },
      { "<leader>sb", pick("current_buffer_fuzzy_find"), desc = "Buffer Lines" },
      { "<leader>sc", pick("command_history"), desc = "Command History" },
      { "<leader>sC", pick("commands"), desc = "Commands" },
      { "<leader>sd", pick("diagnostics"), desc = "Diagnostics" },
      { "<leader>sD", pick("diagnostics", { bufnr = 0 }), desc = "Buffer Diagnostics" },
      { "<leader>sg", pick("live_grep", root), desc = "Grep (Root Dir)" },
      { "<leader>sG", pick("live_grep"), desc = "Grep (cwd)" },
      { "<leader>sh", pick("help_tags"), desc = "Help Pages" },
      { "<leader>sH", pick("highlights"), desc = "Highlights" },
      { "<leader>sj", pick("jumplist"), desc = "Jumps" },
      { "<leader>sk", pick("keymaps"), desc = "Keymaps" },
      { "<leader>sl", pick("loclist"), desc = "Location List" },
      { "<leader>sm", pick("marks"), desc = "Marks" },
      { "<leader>sM", pick("man_pages"), desc = "Man Pages" },
      {
        "<leader>sp",
        pick("find_files", { cwd = vim.fn.stdpath("data") .. "/lazy" }),
        desc = "Search Plugin Files",
      },
      { "<leader>so", pick("vim_options"), desc = "Options" },
      { "<leader>sq", pick("quickfix"), desc = "Quickfix List" },
      { "<leader>sR", pick("resume"), desc = "Resume" },
      { "<leader>st", pick("grep_string", todo(todo_keywords)), desc = "Todo" },
      { "<leader>sT", pick("grep_string", todo({ "TODO", "FIX", "FIXME" })), desc = "Todo/Fix/Fixme" },
      { "<leader>su", "<cmd>Telescope undo<cr>", desc = "Undotree" },
      {
        "<leader>sw",
        pick("grep_string", function()
          return { cwd = util.root(), word_match = "-w" }
        end),
        mode = "n",
        desc = "Word (Root Dir)",
      },
      { "<leader>sw", visual_grep(root), mode = "x", desc = "Visual selection (Root Dir)" },
      { "<leader>sW", pick("grep_string", { word_match = "-w" }), mode = "n", desc = "Word (cwd)" },
      { "<leader>sW", visual_grep(), mode = "x", desc = "Visual selection (cwd)" },
      -- git pickers
      { "<leader>gd", extra.git_hunks, desc = "Git Diff (hunks)" },
      { "<leader>gD", extra.git_origin, desc = "Git Diff (origin)" },
      { "<leader>gc", pick("git_commits"), desc = "Commits" },
      { "<leader>gl", pick("git_commits", root), desc = "Git Log" },
      { "<leader>gL", pick("git_commits"), desc = "Git Log (cwd)" },
      { "<leader>gb", extra.git_blame, desc = "Git Blame" },
      { "<leader>gf", pick("git_bcommits"), desc = "Git Current File History" },
      { "<leader>gs", pick("git_status"), desc = "Git Status" },
      { "<leader>gS", pick("git_stash"), desc = "Git Stash" },
      -- ui
      { "<leader>uC", pick("colorscheme", { enable_preview = true }), desc = "Colorschemes" },
    },
    config = function()
      local telescope = require("telescope")
      local actions = require("telescope.actions")
      local layout = require("telescope.actions.layout")
      local mappings = {
        ["<M-t>"] = function(buf)
          require("trouble.sources.telescope").open(buf)
        end,
        ["<M-i>"] = files_with("no_ignore"),
        ["<M-h>"] = files_with("hidden"),
        ["<C-Down>"] = actions.cycle_history_next,
        ["<C-Up>"] = actions.cycle_history_prev,
        ["<C-/>"] = layout.toggle_preview,
        ["<C-_>"] = layout.toggle_preview,
        ["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
        ["<M-a>"] = function(buf)
          local picker = require("telescope.actions.state").get_current_picker(buf)
          if #picker:get_multi_selection() == 0 then
            actions.toggle_selection(buf)
          end
          actions.add_selected_to_qflist(buf)
        end,
        ["<C-u>"] = actions.results_scrolling_up,
        ["<C-d>"] = actions.results_scrolling_down,
        ["<C-f>"] = actions.preview_scrolling_down,
        ["<C-b>"] = actions.preview_scrolling_up,
        ["<C-s>"] = actions.select_horizontal,
        ["<C-v>"] = actions.select_vertical,
        ["<C-t>"] = actions.select_tab,
      }
      local no_icons = { disable_devicons = true }
      -- Avoid double borders when Neovim's global `winborder` is enabled (Telescope draws its own borders).
      local saved_winborder
      local winborder_group = vim.api.nvim_create_augroup("config_telescope_winborder", { clear = true })
      vim.api.nvim_create_autocmd("User", {
        group = winborder_group,
        pattern = "TelescopeFindPre",
        callback = function()
          if not saved_winborder and vim.o.winborder ~= "" and vim.o.winborder ~= "none" then
            saved_winborder = vim.o.winborder
          end
          vim.o.winborder = "none"
        end,
      })
      vim.api.nvim_create_autocmd("FileType", {
        group = winborder_group,
        pattern = "TelescopePrompt",
        callback = function(ev)
          vim.api.nvim_create_autocmd({ "BufWinLeave", "BufWipeout" }, {
            group = winborder_group,
            buffer = ev.buf,
            once = true,
            callback = function()
              if saved_winborder then
                vim.o.winborder = saved_winborder
                saved_winborder = nil
              end
            end,
          })
        end,
      })
      telescope.setup({
        defaults = {
          get_selection_window = selection_window,
          border = true,
          borderchars = { "─", "│", "─", "│", "╭", "╮", "╯", "╰" },
          results_title = false,
          dynamic_preview_title = true,
          prompt_prefix = "> ",
          selection_caret = "  ",
          multi_icon = "*",
          sorting_strategy = "ascending",
          layout_strategy = "horizontal",
          layout_config = {
            prompt_position = "top",
            width = 0.88,
            height = 0.82,
            preview_width = 0.55,
            preview_cutoff = 80,
          },
          preview = {
            treesitter = false,
            filesize_limit = util.bigfile.size / (1024 * 1024),
            highlight_limit = util.bigfile.size / (1024 * 1024),
          },
          mappings = {
            i = vim.tbl_extend("force", mappings, { ["<Esc>"] = actions.close }),
            n = vim.tbl_extend("force", mappings, { q = actions.close }),
          },
        },
        pickers = {
          find_files = vim.tbl_extend("force", no_icons, {
            hidden = true,
            find_command = function()
              if vim.fn.executable("rg") == 1 then
                return { "rg", "--files", "--color", "never", "-g", "!.git", "-g", "!.jj" }
              end
              local fd = vim.fn.executable("fd") == 1 and "fd" or "fdfind"
              return { fd, "--type", "f", "--type", "l", "--exclude", ".git", "--exclude", ".jj" }
            end,
          }),
          git_files = no_icons,
          oldfiles = no_icons,
          buffers = vim.tbl_extend("force", no_icons, {
            sort_lastused = true,
            sort_mru = true,
            mappings = {
              i = { ["<C-x>"] = actions.delete_buffer },
              n = { ["<C-x>"] = actions.delete_buffer, dd = actions.delete_buffer },
            },
          }),
          live_grep = no_icons,
          grep_string = no_icons,
          git_status = {
            git_icons = {
              added = "A",
              changed = "M",
              copied = "C",
              deleted = "D",
              renamed = "R",
              unmerged = "U",
              untracked = "?",
            },
          },
        },
        extensions = { undo = { use_delta = vim.fn.executable("delta") == 1 } },
      })
      telescope.load_extension("undo")
    end,
  },
}
