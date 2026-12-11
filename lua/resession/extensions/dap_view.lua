local M = {}

local globals = require "dap-view.globals"
local setup = require "dap-view.setup"
local state = require "dap-view.state"

local function save_disabled_breakpoints(state)
  local breakpoints = {}

  for buf, buf_breakpoints in pairs(state.disabled_breakpoint_entries) do
    local filename = vim.api.nvim_buf_get_name(buf)

    for _, breakpoint in ipairs(buf_breakpoints) do
      table.insert(breakpoints, {
        filename = filename,
        line = breakpoint.line,
        condition = breakpoint.condition,
        logMessage = breakpoint.logMessage,
        hitCondition = breakpoint.hitCondition,
      })
    end
  end

  return breakpoints
end

local function restore_disabled_breakpoints(breakpoints)
  local bufs_by_name = {}

  state.disabled_breakpoint_entries = {}

  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local filename = vim.api.nvim_buf_get_name(buf)
    bufs_by_name[filename] = buf
  end

  -- Buffer numbers and extmark IDs are only valid for the current instance.
  for _, breakpoint in ipairs(breakpoints) do
    local buf = bufs_by_name[breakpoint.filename]
    if buf == nil then
      buf = vim.fn.bufadd(breakpoint.filename)
      bufs_by_name[breakpoint.filename] = buf
    end

    if buf and vim.api.nvim_buf_is_valid(buf) then
      local disabled_bp = vim.deepcopy(breakpoint, true)
      local id = vim.api.nvim_buf_set_extmark(
        buf,
        globals.NAMESPACE_BP,
        breakpoint.line - 1,
        0,
        {
          sign_text = setup.config.icons.breakpoint,
          sign_hl_group = "NvimDapViewVirtualText",
        }
      )

      disabled_bp.buf = buf
      disabled_bp.filename = nil
      disabled_bp.disabled_extmark_id = id

      state.disabled_breakpoint_entries[buf] = state.disabled_breakpoint_entries[buf]
        or {}
      table.insert(state.disabled_breakpoint_entries[buf], disabled_bp)
    end
  end
end

---Get the saved data for this extension
---@param opts resession.Extension.OnSaveOpts Information about the session being saved
---@return any
M.on_save = function(opts)
  if not package.loaded["dap-view"] then return nil end
  local state = require "dap-view.state"

  return {
    section = state.current_section,
    expr_count = state.expr_count,
    watches = state.watched_expressions,
    disabled_breakpoints = save_disabled_breakpoints(state),
    exceptions_options = state.exceptions_options,
    exception_filter = state.exception_filter_options_by_adapter,
  }
end

---Restore the extension state
---@param data any The value returned from on_save
M.on_post_load = function(data)
  if data then
    state.expr_count = data.expr_count or 0
    state.watched_expressions = data.watches or {}

    state.current_section = vim.isnil(data.section)
        and setup.config.winbar.default_section
      or data.section

    vim.schedule( -- HACK: load resession after dap-view restore
      function() restore_disabled_breakpoints(data.disabled_breakpoints or {}) end
    )
    state.exceptions_options = data.exceptions_options or {}
    state.exception_filter_options_by_adapter = data.exception_filter or {}
  end
end

return M
