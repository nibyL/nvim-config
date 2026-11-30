-- ============================================================================
-- STATUSLINE TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('core.statusline', function()
  it('module loads without error', function()
    local ok = pcall(require, 'core.statusline')
    assert.is_true(ok)
  end)

  it('laststatus is 3 (global)', function()
    assert.are.equal(3, vim.o.laststatus)
  end)

  it('Statusline global function is exposed', function()
    assert.is_not_nil(vim.g.Statusline)
    assert.are.equal('function', type(vim.g.Statusline))
  end)

  it('Statusline function returns a non-empty string', function()
    local s = vim.g.Statusline()
    assert.is_truthy(type(s) == 'string' and #s > 0)
  end)

  it('statusline option references the global function', function()
    assert.is_truthy(vim.o.statusline:find('vim.g.Statusline', 1, true))
  end)
end)
