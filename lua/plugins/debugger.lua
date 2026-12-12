---@param config dap.Configuration
---@return dap.Configuration
local function get_args(config)
  local args = type(config.args) == "function" and (config.args() or {})
    or config.args
    or {}
  local args_str = type(args) == "table" and table.concat(args, " ") or args

  config = vim.deepcopy(config)
  local adapter_type = config.type

  config.args = coroutine.create(function(dap_run_co)
    vim.ui.input({
      prompt = "Run with args: ",
      default = args_str,
    }, function(input)
      if input == nil then
        coroutine.resume(dap_run_co, require("dap").ABORT)
        return
      end

      input = vim.fn.expand(input)

      local value = adapter_type == "java" and input
        or require("dap.utils").splitstr(input)
      coroutine.resume(dap_run_co, value)
    end)
  end)

  return config
end

local function edit_breakpoint()
  -- Search for an existing breakpoint on this line in this buffer
  ---@return dap.SourceBreakpoint bp that was either found, or an empty placeholder
  local function find_bp()
    local buf = vim.api.nvim_get_current_buf()
    local line = vim.api.nvim_win_get_cursor(0)[1]
    local buf_breakpoints = require("dap.breakpoints").get(buf)[buf] or {}

    local existing = vim.iter(buf_breakpoints):find(
      ---@param bp dap.bp
      function(bp) return bp.line == line end
    )

    local bp = existing
      or {
        condition = "",
        logMessage = "",
        hitCondition = "",
        line = line,
      }
    return bp
  end

  -- Elicit customization via a UI prompt
  ---@param bp dap.SourceBreakpoint a breakpoint
  local function customize_bp(bp)
    local props = {
      ["Condition"] = {
        value = bp.condition,
        setter = function(v) bp.condition = v end,
      },
      ["Repeats"] = {
        value = bp.hitCondition,
        setter = function(v) bp.hitCondition = v end,
      },
      ["Log Message"] = {
        value = bp.logMessage,
        setter = function(v) bp.logMessage = v end,
      },
    }
    local menu_options = {}
    for k, v in pairs(props) do
      table.insert(menu_options, ("%s: %s"):format(k, v.value))
    end
    vim.ui.select(menu_options, {
      prompt = "Edit Breakpoint",
    }, function(choice)
      if choice == nil then return end
      local prompt = (tostring(choice)):gsub(":.*", "")
      props[prompt].setter(vim.fn.input {
        prompt = prompt,
        default = props[prompt].value,
      })

      -- Set breakpoint for current line, with customizations (see h:dap.set_breakpoint())
      require("dap").set_breakpoint(
        bp.condition,
        bp.hitCondition,
        bp.logMessage
      )
    end)
  end

  customize_bp(find_bp())
end

---@param session dap.Session
---@param request dap.Request
local function run_handshake(session, request)
  local dap_utils = require "dap.utils"

  ---@param details string
  local function fail(details)
    local message = "error while signing handshake"
    if details ~= "" or details == nil then
      message = message .. ": " .. details
    end
    dap_utils.notify(message, vim.log.levels.ERROR)
    session:response(request, { success = false, message = message })
  end

  ---@async
  local function check_signature()
    ---@type boolean, vim.SystemCompleted|string
    local ok, result = vim.async.pawait( ---@diagnostic disable-line: assign-type-mismatch
      3,
      vim.system,
      { "vsdbgsignature", request.arguments.value },
      { text = true, timeout = 10000 }
    )

    if not ok then return fail(tostring(result)) end

    if result.code ~= 0 then
      local stderr = vim.trim(result.stderr or "")
      return fail(
        stderr ~= "" and stderr or ("exit code %d"):format(result.code)
      )
    end

    session:response(request, {
      success = true,
      body = {
        signature = vim.trim(result.stdout or ""),
      },
    })
  end

  vim.async.run(check_signature)
end

---@type LazySpec[]
return {
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      "igorlfs/nvim-dap-view",
      -- virtual text for the debugger
      "stevearc/overseer.nvim",
    },
    keys = {
      {
        "<leader>dc",
        function() require("dap").run_to_cursor() end,
        desc = "Run to Cursor",
      },
      {
        "<leader>dg",
        function() require("dap").goto_() end,
        desc = "Go to Line (No Execute)",
      },
      {
        "<leader>dj",
        function() require("dap").down() end,
        desc = "Down",
      },
      { "<leader>dk", function() require("dap").up() end, desc = "Up" },
      {
        "<leader>dl",
        function() require("dap").run_last() end,
        desc = "Run Last",
      },
      {
        "<leader>dr",
        function() require("dap").repl.toggle() end,
        desc = "Toggle REPL",
      },
      {
        "<leader>dw",
        function() require("dap.ui.widgets").hover() end,
        desc = "Widgets",
      },
      {
        "<leader>da",
        function() require("dap").continue { before = get_args } end,
        desc = "Run with Args",
      },
      {
        "<F9>",
        function() require("dap").toggle_breakpoint() end,
        desc = "Debugger: Toggle Breakpoint",
      },
      {
        "<F21>", -- Shift+F9
        edit_breakpoint,
        desc = "Set Condition Breakpoint",
      },
      {
        "<F33>", -- Control+F9
        function() require("dap").clear_breakpoints() end,
        desc = "Debugger: Clear All Breakpoints",
      },
      {
        "<F5>",
        function() require("dap").continue() end,
        desc = "Debugger: Start",
      },
      {
        "<F17>", -- Shift+F5
        function() require("dap").terminate() end,
        desc = "Debugger: Stop",
      },
      {
        "<F29>", -- Control+F5
        function() require("dap").run_last() end,
        desc = "Debugger: Run Last",
      },
      {
        "<F6>",
        function() require("dap").pause() end,
        desc = "Debugger: Pause",
      },
      {
        "<F18>", -- Shift+F6
        function() require("dap").restart_frame() end,
        desc = "Debugger: Restart Frame",
      },
      {
        "<F7>",
        function() require("dap").reverse_continue() end,
        desc = "Debugger: Reverse",
      },
      {
        "<F10>",
        function() require("dap").step_over() end,
        desc = "Debugger: Step Over",
      },
      {
        "<F11>",
        function() require("dap").step_into() end,
        desc = "Debugger: Step Into",
      },
      {
        "<F23>", -- Shift+F11
        function() require("dap").step_out() end,
        desc = "Debugger: Step Out",
      },
    },

    config = function()
      local dap = require "dap"
      dap.adapters["netcoredbg"] = {
        type = "executable",
        command = "netcoredbg",
        args = { "--interpreter=vscode" },
      }
      dap.adapters["codelldb"] = {
        type = "executable",
        command = "codelldb",
      }
      dap.adapters["rr-codelldb"] = require("utils.rr").adapter
      dap.adapters.coreclr = {
        id = "coreclr",
        type = "executable",
        command = "vsdbg-ui",
        args = {
          "--interpreter=vscode",
        },
        reverse_request_handlers = {
          handshake = run_handshake,
        },
      }
      -- js-debug
      for _, adapterType in ipairs { "node", "chrome", "msedge" } do
        local pwaType = "pwa-" .. adapterType

        local node_adapter = {
          type = "server",
          host = "localhost",
          port = "${port}",
          executable = {
            command = "js-debug",
            args = { "${port}" },
          },
          -- Define adapters without the "pwa-" prefix for VSCode compatibility
          enrich_config = function(conf, on_config)
            local config = vim.deepcopy(conf)
            if not vim.startswith(conf.type, "pwa-") then
              config.type = "pwa-" .. config.type
            end
            on_config(config)
          end,
        }

        dap.adapters[pwaType] = node_adapter
        dap.adapters[adapterType] = node_adapter
      end

      dap.adapters.dart = {
        type = "executable",
        command = "dart",
        args = { "debug_adapter" },
      }
      dap.adapters.flutter = {
        type = "executable",
        command = "flutter",
        args = { "debug_adapter" },
      }

      vim.api.nvim_set_hl(
        0,
        "DapStoppedLine",
        { default = true, link = "Visual" }
      )

      local dap_icons = {
        Stopped = { "󰁕 ", "DiagnosticWarn", "DapStoppedLine" },
        Breakpoint = { " " },
        BreakpointCondition = { " " },
        BreakpointRejected = { " ", "DiagnosticError" },
        LogPoint = { ".>" },
      }

      for name, sign in pairs(dap_icons) do
        vim.fn.sign_define("Dap" .. name, {
          text = sign[1],
          texthl = sign[2] or "DiagnosticInfo",
          linehl = sign[3],
          numhl = sign[3],
        })
      end

      -- BUG: DAP breakpoints are sign-backed and normally lost when a buffer unloads.
      -- Restore them on a hidden buffer so later sessions still receive them.
      local breakpoints = require "dap.breakpoints"
      vim.api.nvim_create_autocmd("BufUnload", {
        group = vim.api.nvim_create_augroup(
          "DapPreserveBreakpoints",
          { clear = true }
        ),
        callback = function(args)
          local filename = vim.api.nvim_buf_get_name(args.buf)
          local buf_breakpoints = breakpoints.get(args.buf)[args.buf]
          if filename == "" or not buf_breakpoints or #buf_breakpoints == 0 then
            return
          end

          vim.schedule(function()
            local buf = vim.api.nvim_buf_is_valid(args.buf) and args.buf
              or vim.fn.bufadd(filename)
            if not buf or buf <= 0 or not vim.api.nvim_buf_is_valid(buf) then
              return
            end
            if not vim.api.nvim_buf_is_loaded(buf) then vim.fn.bufload(buf) end

            for _, bp in ipairs(buf_breakpoints) do
              if
                bp.line >= 1
                and bp.line <= vim.api.nvim_buf_line_count(buf)
              then
                breakpoints.set({
                  condition = bp.condition,
                  log_message = bp.logMessage,
                  hit_condition = bp.hitCondition,
                }, buf, bp.line)
              end
            end
          end)
        end,
      })

      -- overseer integration
      require("overseer").enable_dap(true)
    end,
  },

  -- fancy UI for the debugger
  {
    "igorlfs/nvim-dap-view",
    keys = {
      {
        "<leader>du",
        function() require("dap-view").toggle() end,
        desc = "Dap UI",
      },
      {
        "<leader>de",
        function() require("dap-view").add_expr() end,
        desc = "Watch",
        mode = { "n", "x" },
      },
      {
        "<leader>ds",
        function() require("dap-view").show_view "sessions" end,
        desc = "Show Session",
      },
      {
        "<leader>dW",
        function() require("dap-view").show_view "watches" end,
        desc = "Show Watch",
      },
      {
        "<leader>db",
        function() require("dap-view").show_view "breakpoints" end,
        desc = "Show Breakpoints",
      },
    },
    opts = {
      auto_toggle = "open_term",
      windows = {
        terminal = {
          size = 0.4,
          position = "right",
        },
      },
      virtual_text = {
        enabled = true,
        prefix = function() return " =" end,
      },
      winbar = {
        sections = {
          "watches",
          "scopes",
          "exceptions",
          "sessions",
          "breakpoints",
          "threads",
          "repl",
        },
        controls = {
          enabled = true,
          buttons = {
            "play",
            "step_into",
            "step_over",
            "step_out",
            "step_back",
            "reverse_continue",
            "run_last",
            "terminate",
            "disconnect",
          },
          custom_buttons = {
            reverse_continue = {
              render = function()
                local statusline = require "dap-view.util.statusline"

                local session = require("dap").session()

                if session == nil then
                  return statusline.hl("", "ControlNC")
                end

                local supported = session.capabilities.supportsStepBack
                return statusline.hl(
                  "",
                  supported and "ControlPlay" or "ControlNC"
                )
              end,
              action = function()
                if require("dap").session().capabilities.supportsStepBack then
                  require("dap").reverse_continue()
                end
              end,
            },
          },
        },
      },
    },
    config = function(_, opts)
      local dap = require "dap"
      local dapview = require "dap-view"

      dapview.setup(opts)

      dap.listeners.after.event_initialized["dapui_config"] = function()
        dapview.open()
      end
    end,
  },
}
