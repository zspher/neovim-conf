-- NOTE: ui stuff, statusline, highlights

---@type LazySpec[]
return {
  {
    "nvim-treesitter/nvim-treesitter-context",
    event = { "BufReadPre", "BufNewFile", "BufWritePre" },
    opts = function()
      local tsc = require "treesitter-context"
      require("snacks")
        .toggle({
          name = "Treesitter Context",
          get = tsc.enabled,
          set = function(state)
            if state then
              tsc.enable()
            else
              tsc.disable()
            end
          end,
        })
        :map "<leader>ut"
      return { mode = "cursor", max_lines = 3 }
    end,
  },

  -- statusline
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    init = function()
      vim.g.lualine_laststatus = vim.o.laststatus
      if vim.fn.argc(-1) > 0 then
        -- set an empty statusline till lualine loads
        vim.o.statusline = " "
      else
        -- hide the statusline on the starter page
        vim.o.laststatus = 0
      end
    end,
    opts = function()
      -- PERF: we don't need this lualine require madness 🤷
      local lualine_require = require "lualine_require"
      lualine_require.require = require

      vim.o.laststatus = vim.g.lualine_laststatus

      -- HACK: see lualine.nvim issue #1201, Illegal character from fzf could
      -- cause lualine to hang. To prevent this, we disable lualine from
      -- retrieving the content of the currently selected item in fzf, avoiding
      -- potential invalid characters.
      require("lualine.extensions.fzf").sections.lualine_y = {}

      local trouble = require "trouble.api"
      ---@diagnostic disable-next-line: undefined-field
      local symbols = trouble.statusline {
        mode = "symbols",
        groups = {},
        title = false,
        filter = { range = true },
        format = "{kind_icon}{symbol.name:Normal} ",
        hl_group = "lualine_c_normal",
      }
      local filename = {
        "filename",
        path = 1,
        symbols = {
          modified = "",
          readonly = "",
          unnamed = "",
          newfile = "",
        },
        color = "lualine_c_normal",
        cond = function() return not (vim.bo.bt == "nofile") end,
      }
      local duplicate_buffers = {}
      local function update_duplicate_buffers()
        local seen = {} ---@type table<string, integer?>
        duplicate_buffers = {}

        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
          local bo = vim.bo[buf]
          if bo.buflisted and bo.buftype == "" then
            local path = vim.api.nvim_buf_get_name(buf)
            if path ~= "" then
              local name = vim.fn.fnamemodify(path, ":t")
              local previous = seen[name]
              if previous then
                duplicate_buffers[previous] = true
                duplicate_buffers[buf] = true
              else
                seen[name] = buf
              end
            end
          end
        end
      end
      local opts = {
        options = {
          theme = "auto",
          globalstatus = vim.o.laststatus == 3,
          disabled_filetypes = {
            statusline = {
              "dashboard",
              "alpha",
              "ministarter",
              "snacks_dashboard",
            },
            winbar = {
              "alpha",
              "dap_disassembly",
              "dap-repl",
              "dapui",
              "dap-view",
              "dap-view-term",
              "dashboard",
              "dbout",
              "dbui",
              "help",
              "ministarter",
              "noice",
              "OverseerList",
              "OverseerOutput",
              "qf",
              "sidekick_terminal",
              "snacks_dashboard",
              "trouble",
            },
          },

          section_separators = "",
          component_separators = { left = "", right = "|" },
        },
        sections = {
          lualine_a = { "mode" },
          lualine_b = { "branch" },

          lualine_c = {
            {
              "filetype",
              padding = { left = 1, right = 0 },
            },
            "diagnostics",
            {
              function()
                local data = vim
                  .system(
                    { "magick", "identify", vim.api.nvim_buf_get_name(0) },
                    { text = true }
                  )
                  :wait().stdout

                if data then
                  local width, height = data:match "%s(%d+)x(%d+)%s"
                  return "h: " .. height .. " w: " .. width
                end
              end,
              cond = function() return vim.bo.ft == "image" end,
            },
          },
          lualine_x = {
            require("snacks").profiler.status(),
            {
              ---@diagnostic disable-next-line: undefined-field
              require("noice").api.status.command.get,
              ---@diagnostic disable-next-line: undefined-field
              cond = require("noice").api.status.command.has,
              color = function()
                return { fg = require("snacks").util.color "Statement" }
              end,
            },
            {
              ---@diagnostic disable-next-line: undefined-field
              require("noice").api.status.mode.get,
              ---@diagnostic disable-next-line: undefined-field
              cond = require("noice").api.status.mode.has,
              color = function()
                return { fg = require("snacks").util.color "Constant" }
              end,
            },
            {
              function() return "  " .. require("dap").status() end,
              cond = function()
                return package.loaded["dap"] and require("dap").status() ~= ""
              end,
              color = function()
                return { fg = require("snacks").util.color "Debug" }
              end,
            },
            -- {
            --   require("lazy.status").updates,
            --   cond = require("lazy.status").has_updates,
            --   color = function() return { fg = require("snacks").util.color "Special" } end,
            -- },
          },
          lualine_y = {
            {
              "progress",
              separator = " ",
              padding = { left = 1, right = 0 },
            },
            { "location", padding = { left = 0, right = 1 } },
          },
          lualine_z = {
            function() return " " .. os.date "%R" end,
          },
        },
        extensions = { "trouble", "lazy" },
        winbar = {
          lualine_c = {
            filename,
            {
              symbols and symbols.get,
              cond = function()
                return symbols and symbols.has() and vim.bo.buftype ~= "nofile"
              end,
              separator = { left = "" },
              fmt = function(str) -- return string except for last "›"
                return str:gsub("(.*)([^]*)$", "%1")
              end,
            },
          },
        },
        inactive_winbar = {
          lualine_c = {
            filename,
          },
        },
        tabline = {
          lualine_a = {
            {
              "buffers",
              filetype_names = {
                snacks_picker_input = "Picker",
                snacks_dashboard = "Dashboard",
                canola = "Explorer",
              },
              -- PERF: build the lookup once per redraw, not once per rendered buffer.
              cond = function()
                update_duplicate_buffers()
                return true
              end,
              fmt = function(name, self)
                if
                  self.options.filetype_names[self.filetype]
                  or not duplicate_buffers[self.bufnr]
                  or not self.options.show_filename_only
                then
                  return name .. " |"
                end

                local parent = vim.fn.fnamemodify(self.file, ":h:t")
                return (parent == "" and name or parent .. "/" .. name) .. " |"
              end,
            },
          },
          lualine_z = {
            { "tabs" },
          },
        },
      }
      return opts
    end,
  },

  -- Highly experimental plugin that completely replaces the UI for messages, cmdline and the popupmenu.
  {
    "folke/noice.nvim",
    event = "VeryLazy",
    opts = {
      lsp = {
        override = {
          ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
          ["vim.lsp.util.stylize_markdown"] = true,
          ["cmp.entry.get_documentation"] = true,
        },
      },
      routes = {
        {
          filter = {
            event = "notify",
            find = "No information available",
          },
          opts = { skip = true },
        },
        {
          filter = {
            event = "msg_show",
            any = {
              { find = "%d+L, %d+B" },
              { find = "; after #%d+" },
              { find = "; before #%d+" },
            },
          },
          view = "mini",
        },
        {
          filter = {
            event = "notify",
            any = {
              { find = "[iI]nitialize" },
              { find = "[sS]tart" },
            },
            warning = false,
            error = false,
          },
          view = "mini",
        },
      },
      presets = {
        bottom_search = true,
        command_palette = true,
        long_message_to_split = true,
      },
    },
    keys = {
      { "<leader>sn", "", desc = "+noice" },
      {
        "<S-Enter>",
        function() require("noice").redirect(vim.fn.getcmdline()) end,
        mode = "c",
        desc = "Redirect Cmdline",
      },
      {
        "<leader>snl",
        function() require("noice").cmd "last" end,
        desc = "Noice Last Message",
      },
      {
        "<leader>snh",
        function() require("noice").cmd "pick" end,
        desc = "Noice History",
      },
      {
        "<leader>sna",
        function() require("noice").cmd "all" end,
        desc = "Noice All",
      },
      {
        "<leader>snd",
        function() require("noice").cmd "dismiss" end,
        desc = "Dismiss All",
      },
      {
        "<c-f>",
        function()
          if not require("noice.lsp").scroll(4) then return "<c-f>" end
        end,
        silent = true,
        expr = true,
        desc = "Scroll Forward",
        mode = { "i", "n", "s" },
      },
      {
        "<c-b>",
        function()
          if not require("noice.lsp").scroll(-4) then return "<c-b>" end
        end,
        silent = true,
        expr = true,
        desc = "Scroll Backward",
        mode = { "i", "n", "s" },
      },
    },
    config = function(_, opts)
      -- HACK: noice shows messages from before it was enabled,
      -- but this is not ideal when Lazy is installing plugins,
      -- so clear the messages in this case.
      if vim.o.filetype == "lazy" then vim.cmd [[messages clear]] end

      require("noice").setup(opts)
    end,
  },

  -- icons
  {
    "nvim-mini/mini.icons",
    lazy = true,
    opts = {
      file = {
        [".keep"] = { glyph = "󰊢", hl = "MiniIconsGrey" },
        ["devcontainer.json"] = { glyph = "", hl = "MiniIconsAzure" },
      },
    },
    init = function()
      package.preload["nvim-web-devicons"] = function()
        require("mini.icons").mock_nvim_web_devicons()
        return package.loaded["nvim-web-devicons"]
      end
    end,
  },

  -- ui components
  { "MunifTanjim/nui.nvim", lazy = true },
}
