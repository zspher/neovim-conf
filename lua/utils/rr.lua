local dap = require "dap"
local utils = require "dap.utils"

local M = {
  host = "127.0.0.1",
}

---@alias utils.rr.Finish fun(result: string|dap.Abort, stop: boolean?, port: integer?)

---@type utils.rr.Finish?
local active_rr_finish
---@type integer?
local rr_term_buf
---@type integer?
local rr_term_chan

local function rr_terminal()
  if rr_term_buf and vim.api.nvim_buf_is_valid(rr_term_buf) then
    return rr_term_chan
  end
  rr_term_buf = vim.api.nvim_create_buf(false, true)
  rr_term_chan = vim.api.nvim_open_term(rr_term_buf, {})
  vim.api.nvim_buf_set_name(rr_term_buf, "[rr]")
  vim.bo[rr_term_buf].bufhidden = "hide"
  return rr_term_chan
end

local function rr_term_write(data)
  if not data or data == "" then return end
  if
    vim.in_fast_event() --[[@as boolean]]
  then
    vim.schedule(function() rr_term_write(data) end)
    return
  end
  local chan = rr_terminal()
  if chan then pcall(vim.api.nvim_chan_send, chan, data) end
end

---@return integer|nil, string|nil
local function get_free_port()
  local tcp = assert(vim.uv.new_tcp())
  local ok, err = tcp:bind(M.host, 0)
  if not ok then
    tcp:close()
    return nil, err
  end
  local port = assert(tcp:getsockname()).port
  tcp:close()
  return port
end

local function rr_failure(stage, result, output)
  local details = vim.trim(output or "")
  return ("rr %s failed (exit %d, signal %d)%s"):format(
    stage,
    result.code,
    result.signal,
    details == "" and "" or "\n" .. details
  )
end

---@param command string[]
---@return string
local function shell_join(command)
  return table.concat(vim.tbl_map(vim.fn.shellescape, command), " ")
end

---@class utils.rr.RecordOpts
---@field program string
---@field args? string[]
---@field cwd? string
---@field env? table<string, string|number>

---Record and replay an executable, calling `callback` once replay is ready.
---@param opts utils.rr.RecordOpts
---@param callback fun(result: string|dap.Abort, port: integer?)
function M.record_and_replay(opts, callback)
  opts = opts or {}
  callback = callback or function() end

  local host = M.host
  local program = opts.program
  local args = type(opts.args) == "table" and opts.args or {}
  local finished = false
  ---@type vim.SystemObj?
  local record_process
  ---@type vim.SystemObj?
  local replay_process
  ---@type uv.uv_timer_t?
  local readiness_timer
  local replay_output = ""
  local record_output = ""

  local function finish(result, stop, port)
    if finished then return end
    finished = true
    if readiness_timer then
      readiness_timer:stop()
      readiness_timer:close()
      readiness_timer = nil
    end
    if stop then
      if record_process then record_process:close() end
      if replay_process then replay_process:close() end
    end
    record_process = nil
    replay_process = nil
    if active_rr_finish == finish then active_rr_finish = nil end
    -- Callbacks can originate from libuv or while DAP is resuming the current
    -- coroutine. Defer so callers always resume from the main loop.
    vim.schedule(function() callback(result, port) end)
  end

  local function fail(message)
    rr_term_write("\n" .. message .. "\n")
    utils.notify(message, vim.log.levels.ERROR)
    finish(dap.ABORT, true)
  end

  if type(program) ~= "string" or program == "" then
    finish(dap.ABORT)
    return
  end

  if active_rr_finish then active_rr_finish(dap.ABORT, true) end
  active_rr_finish = finish

  if vim.fn.executable "rr" == 0 then
    fail "Cannot record execution: `rr` is not executable"
    return
  end

  local function start_replay()
    local port, err = get_free_port()
    if not port then
      fail(
        ("Cannot allocate rr replay port on %s: %s"):format(
          host,
          err or "unknown error"
        )
      )
      return
    end

    -- Drop the recording output so Console reflects the replay position.
    rr_term_write(
      ("\27[2J\27[3J\27[H$ rr replay -h %s -s %d\n"):format(host, port)
    )

    local function on_stderr(stderr_err, data)
      if stderr_err then
        if not finished then fail("rr replay output failed: " .. stderr_err) end
        return
      end
      if not data then return end
      rr_term_write(data)
      if finished then return end
      replay_output = replay_output .. data
      -- This is printed after rr binds its socket. A TCP probe would
      -- consume the only debugger connection and stop the replay.
      if replay_output:find("Launch debugger with", 1, true) then
        finish(program, nil, port)
      end
    end

    local function on_stdout(_, data) rr_term_write(data) end

    local ok, process = pcall(vim.system, {
      "rr",
      "replay",
      "-h",
      host,
      "-s",
      tostring(port),
    }, {
      stdout = on_stdout,
      stderr = on_stderr,
    }, function(result)
      replay_process = nil
      if finished then return end
      fail(rr_failure("replay", result, replay_output))
    end)
    if not ok then
      fail("Cannot start rr replay: " .. tostring(process))
      return
    end
    replay_process = process
    readiness_timer = assert(vim.uv.new_timer())
    readiness_timer:start(30000, 0, function()
      local details = vim.trim(replay_output)
      fail(
        ("Timed out waiting for rr replay on %s:%d%s"):format(
          host,
          port,
          details == "" and "" or "\n" .. details
        )
      )
    end)
  end

  local function on_record_output(_, data)
    if not data then return end
    record_output = record_output .. data
    rr_term_write(data)
  end

  local command = { "stdbuf", "-oL", "-e0", "rr", "record", program }
  vim.list_extend(command, args)
  rr_term_write(("\27[2J\27[H$ %s\n"):format(shell_join(command)))

  local ok, process = pcall(vim.system, command, {
    stdout = on_record_output,
    stderr = on_record_output,
    cwd = opts.cwd,
    env = opts.env,
  }, function(result)
    record_process = nil
    if finished then return end
    if result.code ~= 0 or result.signal ~= 0 then
      fail(rr_failure("record", result, record_output))
      return
    end
    start_replay()
  end)
  if not ok then
    fail("Cannot start rr record: " .. tostring(process))
    return
  end
  record_process = process
end

---DAP adapter that records `config.program` before delegating to codelldb.
---@param callback fun(adapter: dap.Adapter)
---@param config dap.Configuration
function M.adapter(callback, config)
  if type(config.program) ~= "string" then
    utils.notify(
      "Cannot record execution: no executable was selected",
      vim.log.levels.ERROR
    )
    return
  end

  local adapter = dap.adapters.codelldb
  if type(adapter) ~= "table" and type(adapter) ~= "function" then
    utils.notify(
      "Cannot start rr replay: the codelldb adapter is not configured",
      vim.log.levels.ERROR
    )
    return
  end

  M.record_and_replay({
    program = config.program,
    args = config.args,
    cwd = config.cwd,
    env = config.env,
  }, function(result, port)
    if result == dap.ABORT then return end
    config.processCreateCommands = M.process_create_commands(assert(port))
    if type(adapter) == "table" then
      callback(adapter)
    else
      adapter(callback, config)
    end
  end)
end

---@param port integer
---@return string[]
function M.process_create_commands(port)
  return {
    ("gdb-remote %s:%d"):format(M.host, port),
    "process continue",
  }
end

dap.listeners.before.event_initialized["rr_terminal"] = function(session)
  if
    session.config.open_terminal
    and rr_term_buf
    and vim.api.nvim_buf_is_valid(rr_term_buf)
  then
    session.term_buf = rr_term_buf
  end
end

return M
