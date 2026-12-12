local M = {}

---Scopes whose variables are useful as expression completions.
---@param scope dap.Scope
---@return boolean
local function is_variable_scope(scope)
  local hint = scope.presentationHint
  if hint == "registers" then return false end

  local name = (scope.name or ""):lower()
  if name:find("register", 1, true) then return false end

  return hint == "locals"
    or hint == "arguments"
    or name:find("local", 1, true) ~= nil
    or name:find("static", 1, true) ~= nil
    or name:find("global", 1, true) ~= nil
end

---@param session dap.Session
---@param frame dap.StackFrame
local function fetch_missing_variables(session, frame)
  local pending = 0

  for _, scope in ipairs(frame.scopes or {}) do
    if
      is_variable_scope(scope)
      and scope.variables == nil
      and not scope.expensive
    then
      pending = pending + 1

      session:request("variables", {
        variablesReference = scope.variablesReference,
      }, function(_, response)
        scope.variables = response and response.variables or {}
        pending = pending - 1
      end)
    end
  end

  if pending > 0 then vim.wait(100, function() return pending == 0 end) end
end

---@param arg_lead string
---@return string[]
local function scope_candidates(arg_lead)
  local session = require("dap").session()
  local frame = session and session.current_frame

  if not session or not frame then return {} end

  local keyword = arg_lead:match "[%w_]*$" or ""
  local prefix = arg_lead:sub(1, #arg_lead - #keyword)

  -- Member completions come from the adapter, not from top-level scope names.
  if prefix:match "%.$" then return {} end

  fetch_missing_variables(session, frame)

  local candidates = {}
  for _, scope in ipairs(frame.scopes or {}) do
    if is_variable_scope(scope) then
      for _, variable in ipairs(scope.variables or {}) do
        if vim.startswith(variable.name, keyword) then
          candidates[#candidates + 1] = prefix .. variable.name
        end
      end
    end
  end

  table.sort(candidates)
  return candidates
end

---Complete expressions using adapter completions and variables from the current frame.
---@param arg_lead string
---@param cmdline string
---@param cursor_pos integer
---@return string[]
function M.complete(arg_lead, cmdline, cursor_pos)
  local candidates = require("dap-view").complete(arg_lead, cmdline, cursor_pos)

  local seen = {}
  for _, candidate in ipairs(candidates) do
    seen[candidate] = true
  end

  for _, candidate in ipairs(scope_candidates(arg_lead)) do
    if not seen[candidate] then
      candidates[#candidates + 1] = candidate
      seen[candidate] = true
    end
  end

  return candidates
end

---@class dap_completion.Source : blink.cmp.Source
local source = {}

function source.new() return setmetatable({}, { __index = source }) end

function source:enabled() return require("dap").session() ~= nil end

function source:get_trigger_characters() return { "." } end

---@param ctx blink.cmp.Context
---@param callback fun(response: blink.cmp.CompletionResponse)
function source:get_completions(ctx, callback)
  local row, col = ctx.pos.row, ctx.pos.col
  local before = ctx.line:sub(1, col)
  local token_start = (before:find "%S*$" or 1) - 1
  local arg_lead = before:sub(token_start + 1)
  local words = M.complete(arg_lead, before, col)

  local items = {}
  for _, word in ipairs(words) do
    items[#items + 1] = {
      label = word,
      filterText = word,
      kind = require("blink.cmp.types").CompletionItemKind.Variable,
      textEdit = {
        newText = word,
        range = {
          start = { line = row, character = token_start },
          ["end"] = { line = row, character = col },
        },
      },
    }
  end

  callback {
    items = items,
    is_incomplete_forward = false,
    is_incomplete_backward = false,
  }
end

return setmetatable(M, { __index = source })
