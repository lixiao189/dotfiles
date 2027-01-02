-- Telescope's buffers picker always filters out unlisted buffers.
local function all_buffers()
  local buffers = vim.fn.getbufinfo()
  table.sort(buffers, function(a, b)
    return a.lastused > b.lastused
  end)
  local conf = require("telescope.config").values
  require("telescope.pickers")
    .new({}, {
      prompt_title = "All Buffers",
      finder = require("telescope.finders").new_table({
        results = buffers,
        entry_maker = function(buf)
          local name = buf.name == "" and "[No Name]" or vim.fn.fnamemodify(buf.name, ":~:.")
          return {
            value = buf.bufnr,
            bufnr = buf.bufnr,
            filename = buf.name,
            lnum = buf.lnum,
            ordinal = name,
            display = ("%4d %s %s"):format(buf.bufnr, buf.listed == 1 and " " or "u", name),
          }
        end,
      }),
      sorter = conf.generic_sorter({}),
      previewer = conf.file_previewer({}),
      attach_mappings = function(_, map)
        local delete_buffer = require("telescope.actions").delete_buffer
        map({ "i", "n" }, "<C-x>", delete_buffer)
        map("n", "dd", delete_buffer)
        return true
      end,
    })
    :find()
end

local function git_results(title, args, parse, previewer)
  local cwd = vim.fs.root(0, ".git") or vim.fn.getcwd()
  vim.system(
    vim.list_extend({ "git", "-c", "core.quotePath=false" }, args),
    { cwd = cwd, text = true },
    vim.schedule_wrap(function(result)
      if result.code ~= 0 then
        return vim.notify(result.stderr, vim.log.levels.WARN)
      end
      local entries = parse(vim.split(result.stdout, "\n", { trimempty = true }), cwd)
      if #entries == 0 then
        return vim.notify(title .. ": no results")
      end
      local conf = require("telescope.config").values
      require("telescope.pickers")
        .new({ cwd = cwd }, {
          prompt_title = title,
          finder = require("telescope.finders").new_table({
            results = entries,
            entry_maker = function(entry)
              return entry
            end,
          }),
          sorter = conf.generic_sorter({}),
          previewer = previewer or conf.grep_previewer({}),
        })
        :find()
    end)
  )
end

local function git_hunks()
  local previewer = require("telescope.previewers").new_buffer_previewer({
    define_preview = function(self, entry)
      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, entry.diff)
      require("telescope.previewers.utils").highlighter(self.state.bufnr, "diff")
    end,
  })
  git_results(
    "Git Hunks",
    { "diff", "--no-color", "--no-ext-diff", "--src-prefix=a/", "--dst-prefix=b/", "-U3" },
    function(lines, cwd)
      local entries, file, hunk = {}, nil, nil
      for _, line in ipairs(lines) do
        if line:match("^diff %-%-git ") then
          file, hunk = nil, nil
        end
        if not hunk then
          file = line:match("^%+%+%+ b/(.-)%s*$") or file or line:match("^%-%-%- a/(.-)%s*$")
        end
        local row = line:match("^@@ .- %+(%d+)")
        if file and row then
          local label = file .. ":" .. row .. "  " .. line
          hunk = {
            value = label,
            display = label,
            ordinal = label,
            filename = cwd .. "/" .. file,
            lnum = math.max(1, tonumber(row)),
            col = 1,
            diff = {},
          }
          table.insert(entries, hunk)
        elseif hunk and not hunk.changed then
          if line:sub(1, 1) == " " then
            hunk.lnum = hunk.lnum + 1
          else
            hunk.changed = true
          end
        end
        if hunk then
          table.insert(hunk.diff, line)
        end
      end
      return entries
    end,
    previewer
  )
end

local function git_blame()
  local file = vim.api.nvim_buf_get_name(0)
  git_results("Git Blame", { "blame", "--date=short", "--", file }, function(lines)
    return vim
      .iter(ipairs(lines))
      :map(function(i, line)
        return { value = line, display = line, ordinal = line, filename = file, lnum = i, col = 1 }
      end)
      :totable()
  end)
end

local function git_origin()
  local cwd = vim.fs.root(0, ".git") or vim.fn.getcwd()
  require("telescope.builtin").find_files({
    cwd = cwd,
    prompt_title = "Git Diff (origin)",
    find_command = { "git", "-c", "core.quotePath=false", "diff", "--name-only", "origin", "--" },
    preview = { hide_on_startup = false },
    previewer = require("telescope.previewers").new_termopen_previewer({
      get_command = function(entry)
        return { "git", "-C", cwd, "diff", "--color=always", "origin", "--", entry.value }
      end,
    }),
  })
end

return { all_buffers = all_buffers, git_hunks = git_hunks, git_origin = git_origin, git_blame = git_blame }
