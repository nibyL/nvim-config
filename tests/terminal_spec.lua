-- ============================================================================
-- TERMINAL TESTS (<Esc> dans un terminal)
-- ============================================================================
if not _G.describe then
  return
end

describe('utils.terminal', function()
  local terminal = require('utils.terminal')

  local function buffer_running(cmd)
    local buf = vim.api.nvim_create_buf(false, true)
    if cmd ~= nil then
      vim.b[buf].snacks_terminal = { cmd = cmd }
    end
    return buf
  end

  after_each(function()
    vim.g.terminal_esc_target = nil
  end)

  it('Esc goes back to the code window by default', function()
    local keys = terminal.esc_keys(buffer_running('pwsh'))
    assert.are.equal('<C-\\><C-n>', keys:sub(1, 10))
    assert.is_truthy(keys:find('focus_code', 1, true))
  end)

  it('can stay in the terminal Normal mode instead', function()
    vim.g.terminal_esc_target = 'terminal'
    assert.are.equal('<C-\\><C-n>', terminal.esc_keys(buffer_running('pwsh')))
  end)

  it('treats a terminal Snacks knows nothing about like a shell', function()
    local keys = terminal.esc_keys(buffer_running(nil))
    assert.is_truthy(keys:find('focus_code', 1, true))
  end)

  it('passes <Esc> through to full-screen applications', function()
    for _, target in ipairs({ 'code', 'terminal' }) do
      vim.g.terminal_esc_target = target
      for _, cmd in ipairs({ 'lazygit', 'fzf --height 40%', 'nvim -u NONE', 'btop' }) do
        assert.are.equal('<Esc>', terminal.esc_keys(buffer_running(cmd)), cmd)
      end
    end
  end)

  it('understands a command given as a list and a full path', function()
    assert.is_true(terminal.runs_fullscreen_app(buffer_running({ 'C:\\Tools\\LazyGit.exe' })))
    assert.is_false(terminal.runs_fullscreen_app(buffer_running({ 'C:\\Program Files\\pwsh.exe' })))
  end)

  it('matches whole words only', function()
    assert.is_false(terminal.runs_fullscreen_app(buffer_running('unless')))
    assert.is_false(terminal.runs_fullscreen_app(buffer_running('vimeo-dl')))
  end)

  it('setup() makes <Esc> a buffer-local terminal mapping on TermEnter', function()
    terminal.setup()
    local buf = buffer_running('pwsh')
    vim.api.nvim_exec_autocmds('TermEnter', { buffer = buf })

    local found
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(buf, 't')) do
      if map.lhs == '<Esc>' then
        found = map
      end
    end
    assert.is_not_nil(found, 'no buffer-local <Esc> terminal mapping')
    assert.are.equal(1, found.expr)
  end)

  it('focus_code() goes back to the previous editing window', function()
    vim.cmd('only')
    vim.cmd('enew')
    local code_win = vim.api.nvim_get_current_win()
    vim.cmd('botright new')
    vim.bo.buftype = 'nofile'
    local scratch_win = vim.api.nvim_get_current_win()

    terminal.focus_code()
    assert.are.equal(code_win, vim.api.nvim_get_current_win())

    vim.api.nvim_win_close(scratch_win, true)
  end)

  it('focus_code() skips a previous window that is not an editor', function()
    vim.cmd('only')
    vim.cmd('enew')
    local code_win = vim.api.nvim_get_current_win()
    vim.cmd('botright new') -- fenêtre type « explorateur »
    vim.bo.buftype = 'nofile'
    local explorer_win = vim.api.nvim_get_current_win()
    vim.cmd('botright new') -- fenêtre type « terminal » (la précédente est l'explorateur)
    vim.bo.buftype = 'nofile'
    local terminal_win = vim.api.nvim_get_current_win()

    terminal.focus_code()
    assert.are.equal(code_win, vim.api.nvim_get_current_win())

    vim.api.nvim_win_close(terminal_win, true)
    vim.api.nvim_win_close(explorer_win, true)
  end)

  describe('toggle_action', function()
    it('enters a visible terminal that is not the active window', function()
      assert.are.equal('focus', terminal.toggle_action(20, 10, 0))
    end)

    it('hides the terminal when it is already the active window', function()
      assert.are.equal('toggle', terminal.toggle_action(20, 20, 0))
    end)

    it('opens the terminal when none is visible', function()
      assert.are.equal('toggle', terminal.toggle_action(nil, 10, 0))
    end)

    it('leaves numbered terminals (2<A-t>) to Snacks', function()
      assert.are.equal('toggle', terminal.toggle_action(20, 10, 2))
    end)
  end)

  it('find_shell_window() ignores ordinary windows', function()
    vim.cmd('only')
    assert.is_nil(terminal.find_shell_window())
  end)

  it('the terminal key is mapped to focus_or_toggle()', function()
    for _, lhs in ipairs({ '<leader>tt', '<A-t>' }) do
      assert.is_not_equal('', vim.fn.maparg(lhs, 'n'), 'Missing keymap: ' .. lhs)
    end
    assert.are.equal('function', type(terminal.focus_or_toggle))
  end)

  it('opens the terminal as a bottom split (options wrapped in `win`)', function()
    assert.are.equal('bottom', terminal.WIN_OPTS.win.position)
    assert.are.equal(0.4, terminal.WIN_OPTS.win.height)
    assert.is_nil(terminal.WIN_OPTS.position, 'position at the root is ignored by Snacks')
  end)
end)
