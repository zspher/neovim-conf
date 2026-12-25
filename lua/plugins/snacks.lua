---@diagnostic disable: missing-fields
-- Terminal Mappings
local function term_nav(dir)
  ---@param self snacks.terminal
  return function(self)
    return self:is_floating() and "<c-" .. dir .. ">"
      or vim.schedule(function() vim.cmd.wincmd(dir) end)
  end
end

---@module 'snacks'
---@type LazySpec[]
return {
  {
    "snacks.nvim",
    opts = {
      indent = { enabled = true },
      dashboard = { enabled = false },
      input = {
        enabled = true,
        win = { b = { completion = true } },
      },
      notifier = { enabled = true },
      scope = { enabled = true },
      scroll = { enabled = true },
      statuscolumn = { enabled = false }, -- we set this in options.lua
      toggle = { enabled = true },
      words = { enabled = true },
      bigfile = { enabled = true },
      quickfile = { enabled = true },
    },
    keys = {},
  },

  {
    "folke/snacks.nvim",
    ---@module 'snacks'
    ---@type snacks.Config
    opts = {
      ---@type table<string, snacks.win.Config>
      styles = {},
      indent = {
        scope = {
          hl = "SnacksIndent1",
        },
      },
      image = {
        math = { enabled = false },
        doc = {
          inline = false,
        },
        markdown = { enabled = true },
        max_width = 20,
        max_height = 10,
      },
      terminal = {
        win = {
          keys = {
            nav_h = {
              "<C-h>",
              term_nav "h",
              desc = "Go to Left Window",
              expr = true,
              mode = "t",
            },
            nav_j = {
              "<C-j>",
              term_nav "j",
              desc = "Go to Lower Window",
              expr = true,
              mode = "t",
            },
            nav_k = {
              "<C-k>",
              term_nav "k",
              desc = "Go to Upper Window",
              expr = true,
              mode = "t",
            },
            nav_l = {
              "<C-l>",
              term_nav "l",
              desc = "Go to Right Window",
              expr = true,
              mode = "t",
            },
          },
        },
      },
    },
    -- stylua: ignore
    keys = {
      { "<leader>un", function() require("snacks").notifier.hide() end, desc = "Dismiss All Notifications" },
      { "<leader>.", function() require("snacks").scratch() end, desc = "Toggle Scratch Buffer" },
      { "<leader>S", function() require("snacks").scratch.select() end, desc = "Select Scratch Buffer" },
      { "<leader>dps", function() require("snacks").profiler.scratch() end, desc = "Profiler Scratch Buffer" },
      { "<leader>ft", function() require("snacks").terminal() end, desc = "Terminal (cwd)" },
      { "<c-/>", function() require("snacks").terminal() end, desc = "Terminal (cwd)", mode = { "n", "t" } },
    },
  },

  -- snacks toggles
  {
    "snacks.nvim",
    opts = function()
      require("snacks").toggle
        .option("spell", { name = "Spelling" })
        :map "<leader>us"
      require("snacks").toggle.option("wrap", { name = "Wrap" }):map "<leader>uw"
      require("snacks").toggle
        .option("relativenumber", { name = "Relative Number" })
        :map "<leader>uL"
      require("snacks").toggle.diagnostics():map "<leader>ud"
      require("snacks").toggle.line_number():map "<leader>ul"
      require("snacks").toggle
        .option("conceallevel", {
          off = 0,
          on = vim.o.conceallevel > 0 and vim.o.conceallevel or 2,
          name = "Conceal Level",
        })
        :map "<leader>uc"
      require("snacks").toggle.treesitter():map "<leader>uT"
      require("snacks").toggle.dim():map "<leader>uD"
      require("snacks").toggle.indent():map "<leader>ug"
      require("snacks").toggle.scroll():map "<leader>uS"
      require("snacks").toggle.profiler():map "<leader>dpp"
      require("snacks").toggle.profiler_highlights():map "<leader>dph"
      require("snacks").toggle.zen():map "<leader>uz"

      require("snacks")
        .toggle({
          name = "autoformat",
          get = function() return not vim.g.disable_autoformat end,
          set = function(state) vim.g.disable_autoformat = not state end,
        })
        :map "<leader>uF"

      require("snacks")
        .toggle({
          name = "buffer autoformat",
          get = function()
            return not vim.b[vim.api.nvim_get_current_buf()].disable_autoformat
          end,
          set = function(state)
            local buf = vim.api.nvim_get_current_buf()
            vim.b[buf].disable_autoformat = not state
          end,
        })
        :map "<leader>uf"
    end,
  },

  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        previewers = {
          diff = {
            builtin = false,
          },
          git = {
            builtin = false,
          },
        },
        win = {
          preview = { wo = { winbar = "" } },
          input = {
            keys = {
              ["<F1>"] = { "toggle_help_input", mode = { "n", "i" } },
            },
          },
        },
      },
    },

    keys = {
      -- stylua: ignore start

      -- NOTE: buffer
      { "<leader>bd", function() require("snacks").bufdelete() end, desc = "Delete Buffer" },
      { "<leader>bo", function()
        local tab_buflist = vim.fn.tabpagebuflist()
        require("snacks").bufdelete( {filter = function(buf) return not vim.list_contains(tab_buflist, buf) end})
      end, desc = "Delete Buffers other than the current layout" },
      { "<leader>bO", function() require("snacks").bufdelete.other() end, desc = "Delete Other Buffers" },
      { "<leader>bi", function() require("snacks").bufdelete.invisible() end, desc = "Delete Invisible Buffers" },

      -- NOTE: picker
      { "<leader>,", function() require("snacks").picker.buffers() end, desc = "Buffers" },
      { "<leader>:", function() require("snacks").picker.command_history() end, desc = "Command History" },
      { "<leader><space>",function() require("snacks").picker.files() end, desc = "Find Files" },
      { "<leader>n", function() require("snacks").picker.notifications() end, desc = "Notification History" },

      -- NOTE: find
      { "<leader>fb", function() require("snacks").picker.buffers() end, desc = "Buffers" },
      { "<leader>fB", function() require("snacks").picker.buffers({ hidden = true, nofile = true }) end, desc = "Buffers (all)" },
      { "<leader>ff", function() require("snacks").picker.files() end, desc = "Find Files" },
      { "<leader>fg", function() require("snacks").picker.git_files() end, desc = "Find Files (git-files)" },
      { "<leader>fr", function() require("snacks").picker.recent() end, desc = "Recent" },
      { "<leader>fR", function() require("snacks").picker.recent({ filter = { cwd = true }}) end, desc = "Recent (cwd)" },
      { "<leader>fp", function() require("snacks").picker.projects() end, desc = "Projects" },

      -- NOTE: git
      { "<leader>gB", function() require("snacks").gitbrowse() end, desc = "Git Browse (open)", mode = { "n", "x" } },
      ---@diagnostic disable-next-line: param-type-mismatch
      { "<leader>gY", function() require("snacks").gitbrowse({open = function(url) vim.fn.setreg("+", url) end, notify = false}) end, desc = "Git Browse (copy)", mode = {"n", "x" } },
      { "<leader>gg", function() require("snacks").lazygit() end, desc = "Lazygit (Root Dir)" },

      { "<leader>gf", function() require("snacks").picker.git_log_file() end, desc = "Git Log (buffer)" },
      { "<leader>gl", function() require("snacks").picker.git_log() end, desc = "Git Log" },
      { "<leader>gd", function() require("snacks").picker.git_diff() end, desc = "Git Status (hunks)" },
      { "<leader>gs", function() require("snacks").picker.git_status() end, desc = "Git Status" },
      { "<leader>gS", function() require("snacks").picker.git_stash() end, desc = "Git Stash" },
      { "<leader>gi", function() require("snacks").picker.gh_issue() end, desc = "GitHub Issues (open)" },
      { "<leader>gI", function() require("snacks").picker.gh_issue({ state = "all" }) end, desc = "GitHub Issues (all)" },
      { "<leader>gp", function() require("snacks").picker.gh_pr() end, desc = "GitHub Pull Requests (open)" },
      { "<leader>gP", function() require("snacks").picker.gh_pr({ state = "all" }) end, desc = "GitHub Pull Requests (all)" },

      -- NOTE: grep
      { "<leader>sb", function() require("snacks").picker.lines() end, desc = "Buffer Lines" },
      { "<leader>sB", function() require("snacks").picker.grep_buffers() end, desc = "Grep Open Buffers" },
      { "<leader>sg", function() require("snacks").picker.grep() end, desc = "Grep" },
      { "<leader>sp", function() require("snacks").picker.lazy() end, desc = "Search for Plugin Spec" },
      { "<leader>sw", function() require("snacks").picker.grep_word() end,  desc = "Visual selection or word", mode = { "n", "x" } },

      -- NOTE: search
      { '<leader>s"', function() require("snacks").picker.registers() end, desc = "Registers" },
      { '<leader>s/', function() require("snacks").picker.search_history() end, desc = "Search History" },
      { "<leader>sa", function() require("snacks").picker.autocmds() end, desc = "Autocmds" },
      { "<leader>sc", function() require("snacks").picker.command_history() end, desc = "Command History" },
      { "<leader>sC", function() require("snacks").picker.commands() end, desc = "Commands" },
      { "<leader>sd", function() require("snacks").picker.diagnostics() end, desc = "Diagnostics" },
      { "<leader>sD", function() require("snacks").picker.diagnostics_buffer() end, desc = "Buffer Diagnostics" },
      { "<leader>sh", function() require("snacks").picker.help() end, desc = "Help Pages" },
      { "<leader>sH", function() require("snacks").picker.highlights() end, desc = "Highlights" },
      { "<leader>si", function() require("snacks").picker.icons() end, desc = "Icons" },
      { "<leader>sj", function() require("snacks").picker.jumps() end, desc = "Jumps" },
      { "<leader>sk", function() require("snacks").picker.keymaps() end, desc = "Keymaps" },
      { "<leader>sl", function() require("snacks").picker.loclist() end, desc = "Location List" },
      { "<leader>sM", function() require("snacks").picker.man() end, desc = "Man Pages" },
      { "<leader>sm", function() require("snacks").picker.marks() end, desc = "Marks" },
      { "<leader>sR", function() require("snacks").picker.resume() end, desc = "Resume" },
      { "<leader>sq", function() require("snacks").picker.qflist() end, desc = "Quickfix List" },
      { "<leader>su", function() require("snacks").picker.undo() end, desc = "Undotree" },
      -- ui
      { "<leader>uC", function() require("snacks").picker.colorschemes() end, desc = "Colorschemes" },
    },
  },
}
