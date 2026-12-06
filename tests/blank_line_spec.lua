-- ============================================================================
-- BLANK LINE (<CR> en mode Normal) TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('utils.blank_line', function()
  local blank_line = require('utils.blank_line')

  local function fresh(lines, row)
    vim.cmd('enew!')
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    vim.api.nvim_win_set_cursor(0, { row or 1, 0 })
  end

  local function current_lines()
    return vim.api.nvim_buf_get_lines(0, 0, -1, false)
  end

  local function cursor()
    return vim.api.nvim_win_get_cursor(0)
  end

  it('inserts an empty line below and moves onto it', function()
    fresh({ '    foo' })
    blank_line.insert_below(1)
    assert.are.same({ '    foo', '' }, current_lines())
    assert.are.same({ 2, 0 }, cursor())
  end)

  it('applies the remembered indentation when insert mode starts', function()
    fresh({ '    foo' })
    blank_line.insert_below(1)
    vim.api.nvim_exec_autocmds('InsertEnter', {})
    assert.are.same({ '    foo', '    ' }, current_lines())
    -- En mode Normal (le test), Neovim ramène le curseur sur le dernier
    -- caractère (colonne 3) ; en vraie Insertion, il est placé en colonne 4.
    assert.are.equal(2, cursor()[1])
    assert.is_true(cursor()[2] >= 3)
  end)

  it('removes the indentation again when nothing was typed', function()
    fresh({ '    foo' })
    blank_line.insert_below(1)
    vim.api.nvim_exec_autocmds('InsertEnter', {})
    vim.api.nvim_exec_autocmds('InsertLeave', {})
    assert.are.same({ '    foo', '' }, current_lines())
  end)

  it('keeps what was typed', function()
    fresh({ '    foo' })
    blank_line.insert_below(1)
    vim.api.nvim_exec_autocmds('InsertEnter', {})
    vim.api.nvim_set_current_line('    bar')
    vim.api.nvim_exec_autocmds('InsertLeave', {})
    assert.are.same({ '    foo', '    bar' }, current_lines())
  end)

  it('supports a count and stacks blank lines', function()
    fresh({ '  a' })
    blank_line.insert_below(2)
    assert.are.same({ '  a', '', '' }, current_lines())
    assert.are.same({ 3, 0 }, cursor())
    vim.api.nvim_exec_autocmds('InsertEnter', {})
    assert.are.equal('  ', vim.api.nvim_get_current_line())
  end)

  it('inherits the indentation when pressed again on a remembered blank line', function()
    fresh({ '    foo' })
    blank_line.insert_below(1)
    blank_line.insert_below(1)
    assert.are.same({ 3, 0 }, cursor())
    vim.api.nvim_exec_autocmds('InsertEnter', {})
    assert.are.equal('    ', vim.api.nvim_get_current_line())
  end)

  it('does not touch an ordinary empty line', function()
    fresh({ '    foo', '' }, 2)
    vim.api.nvim_exec_autocmds('InsertEnter', {})
    assert.are.same({ '    foo', '' }, current_lines())
  end)

  it('does nothing when the remembered indentation is empty', function()
    fresh({ 'foo' })
    blank_line.insert_below(1)
    vim.api.nvim_exec_autocmds('InsertEnter', {})
    assert.are.same({ 'foo', '' }, current_lines())
  end)
end)
