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
  local scrollback = math.min(math.max(input_line_count, 10000), 1000000)
  local term_buf = vim.api.nvim_create_buf(true, false)
  -- TermOpen runs before Neovim allocates the terminal's scrollback buffer.
  vim.api.nvim_create_autocmd("TermOpen", {
    group = group,
    buffer = term_buf,
    once = true,
    callback = function() vim.bo[term_buf].scrollback = scrollback end,
  })
  local term_io = vim.api.nvim_open_term(term_buf, {})
  vim.api.nvim_buf_set_keymap(term_buf, "n", "q", "<Cmd>q<CR>", {})
  vim.api.nvim_buf_set_keymap(term_buf, "n", "<ESC>", "<Cmd>q<CR>", {})

  local setCursor = function()
    vim.api.nvim_feedkeys(tostring(INPUT_LINE_NUMBER) .. [[ggzt]], "n", true)
    local line = vim.api.nvim_buf_line_count(term_buf)
    if CURSOR_LINE <= line then line = CURSOR_LINE end
    vim.api.nvim_feedkeys(tostring(line - 1) .. [[j]], "n", true)
    vim.api.nvim_feedkeys([[0]], "n", true)
    vim.api.nvim_feedkeys(tostring(CURSOR_COLUMN - 1) .. [[l]], "n", true)
  end

  vim.api.nvim_create_autocmd("ModeChanged", {
    group = group,
    buf = term_buf,
    callback = function()
      local mode = vim.fn.mode()
      if mode == "t" then
        vim.cmd.stopinsert()
        vim.schedule(setCursor)
      end
    end,
  })

  vim.api.nvim_create_autocmd("VimEnter", {
    group = group,
    pattern = "*",
    once = true,
    callback = function(ev)
      local current_win = vim.fn.win_getid()
      for _, line in ipairs(vim.api.nvim_buf_get_lines(ev.buf, 0, -2, false)) do
        vim.api.nvim_chan_send(term_io, line)
        vim.api.nvim_chan_send(term_io, "\r\n")
      end
      for _, line in ipairs(vim.api.nvim_buf_get_lines(ev.buf, -2, -1, false)) do
        vim.api.nvim_chan_send(term_io, line)
      end
      vim.api.nvim_win_set_buf(current_win, term_buf)
      vim.api.nvim_buf_delete(ev.buf, { force = true })
      vim.schedule(setCursor)
    end,
  })
end
