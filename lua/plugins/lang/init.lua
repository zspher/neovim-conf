vim.treesitter.language.register("bash", "zsh")
vim.treesitter.language.register("qmljs", "qss")
vim.treesitter.language.register("xml", "msbuild")

vim.filetype.add {
  extension = {
    axaml = "xml",
    obt = "qss",
    ovt = "qss",
    props = "msbuild",
    targets = "msbuild",
    slnx = "msbuild",

    mdx = "markdown.mdx",
  },
  filename = {
    ["Directory.Build.props"] = "msbuild",
    ["Directory.Build.targets"] = "msbuild",
    ["Directory.Packages.props"] = "msbuild",
  },
  pattern = {
    [".*/hypr/.+%.conf"] = "hyprlang",
    [".*/%..*proj"] = "msbuild",
  },
}

---@type LazySpec[]
return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "comment" } },
  },
  {
    "neovim/nvim-lspconfig",
    optional = true,
    opts = {
      ---@type table<string, vim.lsp.Config>
      servers = {
        qmlls = {},
      },
    },
  },
}
