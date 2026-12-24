---@type LazySpec[]
return {
  -- lsp
  {
    "neovim/nvim-lspconfig",
    optional = true,
    opts = {
      ---@type table<string, vim.lsp.Config>
      servers = {
        emmylua_ls = {
          ---@type lspconfig.settings.emmylua_ls
          settings = {
            emmylua = {
              completion = { callSnippet = true },
              doc = { privateName = { "_*" } },
            },
          },
        },
        -- lua_ls = {
        --   ---@type lspconfig.settings.lua_ls
        --   settings = {
        --     Lua = {
        --       workspace = {
        --         checkThirdParty = false,
        --       },
        --       codeLens = {
        --         enable = true,
        --       },
        --       completion = {
        --         callSnippet = "Replace",
        --       },
        --       doc = {
        --         privateName = { "^_" },
        --       },
        --       hint = {
        --         enable = true,
        --         setType = false,
        --         paramType = true,
        --         paramName = "All",
        --         semicolon = "Disable",
        --         arrayIndex = "Disable",
        --       },
        --     },
        --   },
        -- },
      },
    },
  },
  -- formatter
  {
    "stevearc/conform.nvim",
    optional = true,
    opts = {
      formatters_by_ft = {
        lua = { "stylua" },
      },
    },
  },
  -- linter

  -- syntax highlight
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = { "lua", "luadoc" },
    },
  },

  -- test suite

  -- dap

  -- extra
}
