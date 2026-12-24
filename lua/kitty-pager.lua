-- from: https://gist.github.com/galaxia4Eva/9e91c4f275554b4bd844b6feece16b3d
-- relevant issue: https://github.com/kovidgoyal/kitty/issues/719
return function(INPUT_LINE_NUMBER, CURSOR_LINE, CURSOR_COLUMN)
  -- vim.print("kitty sent:", INPUT_LINE_NUMBER, CURSOR_LINE, CURSOR_COLUMN)
  vim.cmd.colorscheme "catppuccin"
  vim.o.clipboard = "unnamed,unnamedplus"
  vim.o.cmdheight = 0
  vim.o.compatible = false
  vim.o.encoding = "utf-8"
  vim.o.laststatus = 0
  vim.o.list = false
  vim.o.number = false
  vim.o.relativenumber = false
  vim.o.ruler = false
  vim.o.showcmd = false
  vim.o.showmode = false
  vim.o.signcolumn = "no"
  vim.o.spell = false
  vim.o.statuscolumn = ""
  vim.o.termguicolors = true
  local group = vim.api.nvim_create_augroup("kitty-pager", {})
  local input_line_count = vim.api.nvim_buf_line_count(0)
  local term_buf = vim.api.nvim_create_buf(true, false)
  local scrollback ---@type integer?

  -- TermOpen runs before Neovim allocates the terminal's scrollback buffer.
  vim.api.nvim_create_autocmd("TermOpen", {
    group = group,
    buffer = term_buf,
    once = true,
    callback = function()
      scrollback = math.min(
        math.max(input_line_count, vim.bo[term_buf].scrollback),
        1000000
      )
      vim.bo[term_buf].scrollback = scrollback
    end,
  })
  local term_io = vim.api.nvim_open_term(term_buf, {})
  vim.api.nvim_buf_set_keymap(term_buf, "n", "q", "<Cmd>q<CR>", {})
  vim.api.nvim_buf_set_keymap(term_buf, "n", "<ESC>", "<Cmd>q<CR>", {})
  local marker = "\027]777;kitty-pager:done" -- custom osc to run TermRequest
  local current_win
  local positioned = false

  local setCursor = function(win)
    if
      not vim.api.nvim_win_is_valid(win)
      or vim.api.nvim_win_get_buf(win) ~= term_buf
    then
      return
    end

    local line_count = vim.api.nvim_buf_line_count(term_buf)
    local top_line = math.max(1, math.min(INPUT_LINE_NUMBER, line_count))
    local cursor_line = math.max(0, INPUT_LINE_NUMBER - 1) + CURSOR_LINE
    cursor_line = math.max(1, math.min(cursor_line, line_count))

    vim.api.nvim_win_set_cursor(win, { cursor_line, 0 })
    vim.api.nvim_win_call(win, function()
      vim.cmd.normal {
        args = { tostring(math.max(CURSOR_COLUMN, 1)) .. "|" },
        bang = true,
      }
      vim.fn.winrestview { topline = top_line }
    end)
  end

  vim.api.nvim_create_autocmd("TermRequest", {
    group = group,
    buffer = term_buf,
    callback = function(ev)
      if positioned or ev.data.sequence ~= marker then return end
      positioned = true
      vim.schedule(function()
        -- TermRequest can arrive before a small visible screen is refreshed.
        -- Toggle upward then back to flush it without discarding any history.
        if scrollback and scrollback < 1000000 then
          vim.bo[term_buf].scrollback = scrollback + 1
          vim.bo[term_buf].scrollback = scrollback
        end
        setCursor(current_win)
      end)
    end,
  })

  vim.api.nvim_create_autocmd("ModeChanged", {
    group = group,
    buf = term_buf,
    callback = function()
      local mode = vim.fn.mode()
      if mode == "t" then vim.cmd.stopinsert() end
    end,
  })

  vim.api.nvim_create_autocmd("VimEnter", {
    group = group,
    pattern = "*",
    once = true,
    callback = function(ev)
      current_win = vim.fn.win_getid()
      for _, line in ipairs(vim.api.nvim_buf_get_lines(ev.buf, 0, -2, false)) do
        vim.api.nvim_chan_send(term_io, line)
        vim.api.nvim_chan_send(term_io, "\r\n")
      end
      for _, line in ipairs(vim.api.nvim_buf_get_lines(ev.buf, -2, -1, false)) do
        vim.api.nvim_chan_send(term_io, line)
      end
      vim.api.nvim_chan_send(term_io, marker .. "\027\\")
      vim.api.nvim_win_set_buf(current_win, term_buf)
      vim.api.nvim_buf_delete(ev.buf, { force = true })
    end,
  })
end
