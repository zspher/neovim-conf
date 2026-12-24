local M = {}

---Get the saved data for this extension
---@param _opts resession.Extension.OnSaveOpts Information about the session being saved
---@return any
M.on_save = function(_opts)
  if not package.loaded["dap"] then return nil end
  local breakpoints = require "dap.breakpoints"
  local all_breakpoints = {}
  for bufnr, bps in pairs(breakpoints.get()) do
    local bufname = vim.api.nvim_buf_get_name(bufnr)
    for _, bp in ipairs(bps) do
      bp.filename = bufname
      table.insert(all_breakpoints, bp)
    end
  end
  if #all_breakpoints == 0 then return nil end
  return {
    breakpoints = all_breakpoints,
  }
end

---Restore the extension state
---@param data any The value returned from on_save
M.on_post_load = function(data)
  if not data.breakpoints then return end
  vim.schedule(function()
    local breakpoint = require "dap.breakpoints"
    for _, bp in ipairs(data.breakpoints) do
      repeat
        local buf = vim.fn.bufadd(bp.filename)
        if not vim.api.nvim_buf_is_loaded(buf) then vim.fn.bufload(buf) end

        if bp.line < 1 or bp.line > vim.api.nvim_buf_line_count(buf) then
          break
        end

        local opts = {
          condition = bp.condition,
          log_message = bp.logMessage,
          hit_condition = bp.hitCondition,
        }
        breakpoint.set(opts, buf, bp.line)
      until true
    end
  end)
end

return M
