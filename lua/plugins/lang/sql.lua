local sqlfluff_dialects = {
  sql = "ansi",
  mysql = "mysql",
  plsql = "oracle",
  sqloracle = "oracle",
  sqlserver = "tsql",
}

local function sqlfluff_dialect(bufnr)
  return sqlfluff_dialects[vim.b[bufnr].sql_type_override]
    or sqlfluff_dialects[vim.bo[bufnr].filetype]
    or "ansi"
end

-- Match Conform's built-in SQLFluff configuration discovery.
local sqlfluff_config_files = {
  ".sqlfluff",
  "pep8.ini",
  "pyproject.toml",
  "setup.cfg",
  "tox.ini",
}

local function sqlfluff_root(bufnr)
  local filename = vim.api.nvim_buf_get_name(bufnr)
  local dirname = filename ~= "" and vim.fs.dirname(filename) or vim.uv.cwd()
  local config = vim.fs.find(sqlfluff_config_files, {
    path = dirname,
    upward = true,
    limit = 1,
  })[1]

  return config and vim.fs.dirname(config) or nil
end

---@type LazySpec[]
return {

  -- lsp
  {
    "neovim/nvim-lspconfig",
    optional = true,
    opts = {
      ---@type table<string, vim.lsp.Config>
      servers = {},
    },
  },
  -- formatter
  {
    "stevearc/conform.nvim",
    optional = true,
    opts = {
      formatters = {
        sqlfluff = {
          args = function(cfg, ctx)
            -- Let a project SQLFluff configuration select the dialect.
            if cfg.cwd(cfg, ctx) then return { "fix", "-" } end

            return { "fix", "--dialect", sqlfluff_dialect(ctx.buf), "-" }
          end,
          require_cwd = false,
        },
      },
      formatters_by_ft = {
        sql = { "sqlfluff" },
        mysql = { "sqlfluff" },
        plsql = { "sqlfluff" },
      },
    },
  },
  -- linter
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = {
      linters = {
        sqlfluff = function()
          local linter = vim.deepcopy(require "lint.linters.sqlfluff")
          local root = sqlfluff_root(0)

          if root then
            -- Match Conform: let the project's SQLFluff configuration
            -- select the dialect from the project root.
            linter.cwd = root
          else
            -- Insert the fallback before the stdin argument.
            table.insert(linter.args, 3, "--dialect=" .. sqlfluff_dialect(0))
          end

          return linter
        end,
      },
      linters_by_ft = {
        sql = { "sqlfluff" },
        mysql = { "sqlfluff" },
        plsql = { "sqlfluff" },
      },
    },
  },

  -- syntax highlight
  {
    "nvim-treesitter/nvim-treesitter",
    optional = true,
    opts = { ensure_installed = { "sql" } },
  },

  -- test suite

  -- dap

  -- extra
  {
    "saghen/blink.cmp",
    optional = true,
    opts = {
      sources = {
        per_filetype = {
          sql = { inherit_defaults = true, "dadbod" },
        },
        providers = {
          dadbod = {
            name = "Dadbod",
            module = "vim_dadbod_completion.blink",
          },
        },
      },
    },
    dependencies = {
      "kristijanhusak/vim-dadbod-completion",
    },
  },
  {
    "tpope/vim-dadbod",
    cmd = "DB",
  },
  {
    "kristijanhusak/vim-dadbod-completion",
    dependencies = "vim-dadbod",
    ft = { "sql", "plsql", "mysql" },
  },
  {
    "kristijanhusak/vim-dadbod-ui",
    cmd = { "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer" },
    dependencies = "vim-dadbod",
    keys = {
      { "<leader>D", "<cmd>DBUIToggle<CR>", desc = "Toggle DBUI" },
      {
        "<leader>fD",
        function()
          local file = vim.g.db_ui_save_location .. "/connections.json"
          local buf = vim.fn.bufadd(file)
          vim.fn.bufload(buf)

          local function is_normal_win(win)
            local win_buf = vim.api.nvim_win_get_buf(win)
            return vim.api.nvim_win_get_config(win).relative == ""
              and vim.bo[win_buf].buftype ~= "nofile"
          end

          local win = vim.api.nvim_get_current_win()
          if vim.bo.buftype == "nofile" then
            win =
              vim.iter(vim.api.nvim_tabpage_list_wins(0)):find(is_normal_win)
          end

          if win then
            vim.api.nvim_win_set_buf(win, buf)
            vim.api.nvim_set_current_win(win)
          else
            vim.api.nvim_open_win(buf, true, { split = "right" })
          end
        end,
        desc = "Edit Database Connections",
      },
    },
    init = function()
      local data_path = vim.fn.stdpath "data"

      vim.g.db_ui_save_location = data_path .. "/dadbod_ui"
      vim.g.db_ui_show_database_icon = true
      vim.g.db_ui_tmp_query_location = data_path .. "/dadbod_ui/tmp"
      vim.g.db_ui_use_nerd_fonts = true
      vim.g.db_ui_use_nvim_notify = true

      -- NOTE: The default behavior of auto-execution of queries on save is disabled
      -- this is useful when you have a big query that you don't want to run every time
      -- you save the file running those queries can crash neovim to run use the
      -- default keymap: <leader>S
      vim.g.db_ui_execute_on_save = false
      vim.g.dbext_default_ORA_bin = "sqlcl"
    end,
  },
}
