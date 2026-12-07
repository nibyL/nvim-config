-- ============================================================================
-- KEYMAPS TESTS
-- ============================================================================
if not _G.describe then
  return
end
describe('Keymaps', function()
  it('leader key is space', function()
    assert.are.equal(' ', vim.g.mapleader)
  end)

  it('maplocalleader is space', function()
    assert.are.equal(' ', vim.g.maplocalleader)
  end)

  it('Alt+h/j/k/l are mapped in normal mode', function()
    for _, dir in ipairs({ 'h', 'j', 'k', 'l' }) do
      local map = vim.fn.maparg('<A-' .. dir .. '>', 'n')
      assert.is_not_equal('', map, 'Missing keymap: <A-' .. dir .. '>')
    end
  end)

  it('Alt+h/j/k/l are mapped in insert mode', function()
    for _, dir in ipairs({ 'h', 'j', 'k', 'l' }) do
      local map = vim.fn.maparg('<A-' .. dir .. '>', 'i')
      assert.is_not_equal('', map, 'Missing keymap: <A-' .. dir .. '> (insert)')
    end
  end)

  it('Alt+h/j/k/l are mapped in terminal mode', function()
    for _, dir in ipairs({ 'h', 'j', 'k', 'l' }) do
      local map = vim.fn.maparg('<A-' .. dir .. '>', 't')
      assert.is_not_equal('', map, 'Missing keymap: <A-' .. dir .. '> (terminal)')
    end
  end)

  it('no <leader> mapping exists in terminal mode (would lag every typed space)', function()
    for _, map in ipairs(vim.api.nvim_get_keymap('t')) do
      local starts_with_space = map.lhs:sub(1, 1) == ' ' or map.lhs:find('^<Space>') ~= nil
      assert.is_false(starts_with_space, 'Terminal-mode mapping starts with <Space>: ' .. map.lhs)
    end
  end)

  it('terminal toggle and close have Alt mappings', function()
    assert.is_not_equal('', vim.fn.maparg('<A-t>', 'n'), 'Missing keymap: <A-t> (normal)')
    assert.is_not_equal('', vim.fn.maparg('<A-t>', 't'), 'Missing keymap: <A-t> (terminal)')
    assert.is_not_equal('', vim.fn.maparg('<A-q>', 't'), 'Missing keymap: <A-q> (terminal)')
  end)

  it('<leader>tt is mapped in normal mode', function()
    assert.is_not_equal('', vim.fn.maparg('<leader>tt', 'n'), 'Missing keymap: <leader>tt')
  end)

  it('<leader>q is mapped', function()
    local map = vim.fn.maparg('<leader>q', 'n')
    assert.is_not_equal('', map, 'Missing keymap: <leader>q')
  end)

  it('<leader>e is mapped (explorer)', function()
    local map = vim.fn.maparg('<leader>e', 'n')
    assert.is_not_equal('', map, 'Missing keymap: <leader>e')
  end)

  it('<leader>fm is mapped (format)', function()
    local map = vim.fn.maparg('<leader>fm', 'n')
    assert.is_not_equal('', map, 'Missing keymap: <leader>fm')
  end)

  it('picker mappings are declared', function()
    local expected = { '<leader>ff', '<leader>sg', '<leader>fb', '<leader>fR', '<leader>fD' }
    for _, lhs in ipairs(expected) do
      assert.is_not_equal('', vim.fn.maparg(lhs, 'n'), 'Missing keymap: ' .. lhs)
    end
  end)

  it('L and H are mapped for buffer navigation', function()
    assert.is_not_equal('', vim.fn.maparg('L', 'n'), 'Missing keymap: L')
    assert.is_not_equal('', vim.fn.maparg('H', 'n'), 'Missing keymap: H')
  end)

  it('s and S are mapped for leap (if installed)', function()
    if vim.fn.isdirectory(vim.fn.stdpath('data') .. '/site/pack/core/opt/leap.nvim') == 1 then
      assert.is_not_equal('', vim.fn.maparg('s', 'n'), 'Missing keymap: s')
      assert.is_not_equal('', vim.fn.maparg('S', 'n'), 'Missing keymap: S')
    end
  end)

  it('<leader>/ is mapped for comments', function()
    local map_n = vim.fn.maparg('<leader>/', 'n')
    local map_v = vim.fn.maparg('<leader>/', 'v')
    assert.is_not_equal('', map_n, 'Missing keymap: <leader>/ (normal)')
    assert.is_not_equal('', map_v, 'Missing keymap: <leader>/ (visual)')
  end)

  it('<C-a> is mapped for select all', function()
    local map_n = vim.fn.maparg('<C-a>', 'n')
    local map_i = vim.fn.maparg('<C-a>', 'i')
    local map_x = vim.fn.maparg('<C-a>', 'x')
    assert.is_not_equal('', map_n, 'Missing keymap: <C-a> (normal)')
    assert.is_not_equal('', map_i, 'Missing keymap: <C-a> (insert)')
    assert.is_not_equal('', map_x, 'Missing keymap: <C-a> (visual)')
  end)

  it('Alt+R and F6 are mapped for compilation', function()
    assert.is_not_equal('', vim.fn.maparg('<A-r>', 'n'), 'Missing keymap: Alt+R')
    assert.is_not_equal('', vim.fn.maparg('<F6>', 'n'), 'Missing keymap: F6')
  end)

  it('Alt+1..9 jump to a tab, Alt+0 to the last one', function()
    for index = 0, 9 do
      local lhs = '<A-' .. index .. '>'
      assert.is_not_equal('', vim.fn.maparg(lhs, 'n'), 'Missing keymap: ' .. lhs)
    end
  end)
  it('<CR> is mapped in normal mode', function()
    assert.is_not_equal('', vim.fn.maparg('<CR>', 'n'), 'Missing keymap: <CR>')
  end)

  it('Ctrl+Z / Ctrl+Y undo and redo in insert mode', function()
    assert.is_not_equal('', vim.fn.maparg('<C-z>', 'i'), 'Missing keymap: <C-z>')
    assert.is_not_equal('', vim.fn.maparg('<C-y>', 'i'), 'Missing keymap: <C-y>')
  end)

  it('Alt+R and F6 also work from insert mode', function()
    assert.is_not_equal('', vim.fn.maparg('<A-r>', 'i'), 'Missing keymap: <A-r> (insert)')
    assert.is_not_equal('', vim.fn.maparg('<F6>', 'i'), 'Missing keymap: <F6> (insert)')
  end)
end)
