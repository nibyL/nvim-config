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

  it('leaves terminal mode for a plain shell', function()
    assert.are.equal('<C-\\><C-n>', terminal.esc_keys(buffer_running('pwsh')))
  end)

  it('leaves terminal mode for a terminal Snacks knows nothing about', function()
    assert.are.equal('<C-\\><C-n>', terminal.esc_keys(buffer_running(nil)))
  end)

  it('passes <Esc> through to full-screen applications', function()
    for _, cmd in ipairs({ 'lazygit', 'fzf --height 40%', 'nvim -u NONE', 'btop' }) do
      assert.are.equal('<Esc>', terminal.esc_keys(buffer_running(cmd)), cmd)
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
end)
