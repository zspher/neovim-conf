---@type LazySpec[]
return {
  {
    "folke/lazydev.nvim",
    opts = {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
        "LazyVim",
        "lazy.nvim",
      },
    },
  },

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
              workspace = { ignoreGlobs = { "**/lazy/minit.lua" } },
            },
          },
        },
      },
    },
  },
}
