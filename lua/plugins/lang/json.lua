---@type LazySpec[]
return {
  -- lsp
  {
    "neovim/nvim-lspconfig",
    optional = true,
    opts = {
      ---@type table<string, vim.lsp.Config>
      servers = {
        jsonls = {
          before_init = function(_, config)
            local settings = config.settings --[[@as table]]
            settings.json.schemas = vim.list_extend(
              settings.json.schemas or {},
              require("schemastore").json.schemas()
            )
          end,
          ---@type lspconfig.settings.jsonls
          settings = {
            json = {
              format = { enable = true },
              validate = { enable = true },
              schemas = {},
            },
          },
        },
      },
    },
  },
  -- formatter

  -- linter

  -- syntax highlight
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = { "json" },
    },
  },

  -- test suite

  -- dap

  -- extra
  {
    "b0o/SchemaStore.nvim",
    version = false, -- last release is way too old
  },
}
