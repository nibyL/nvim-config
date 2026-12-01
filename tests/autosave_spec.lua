-- ============================================================================
-- AUTOSAVE TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('tools.autosave', function()
  it('module loads without error', function()
    local ok = pcall(require, 'tools.autosave')
    assert.is_true(ok)
  end)

  it('AutosaveGroup autocmds are registered', function()
    local acs = vim.api.nvim_get_autocmds({ group = 'AutosaveGroup' })
    assert.is_true(#acs > 0, 'AutosaveGroup should have autocmds')
  end)

  it('TextChanged autocmd exists', function()
    local acs = vim.api.nvim_get_autocmds({ event = 'TextChanged', group = 'AutosaveGroup' })
    assert.is_true(#acs > 0)
  end)

  it('FocusLost autocmd exists', function()
    local acs = vim.api.nvim_get_autocmds({ event = 'FocusLost', group = 'AutosaveGroup' })
    assert.is_true(#acs > 0)
  end)
  it('AutosaveToggle command exists and flips vim.g.autosave_enabled', function()
    assert.are.equal(2, vim.fn.exists(':AutosaveToggle'))

    local before = vim.g.autosave_enabled
    vim.cmd('AutosaveToggle')
    assert.are.equal(not before, vim.g.autosave_enabled)

    vim.cmd('AutosaveToggle') -- restaure l'état initial
    assert.are.equal(before, vim.g.autosave_enabled)
  end)

  it('BufDelete cleanup autocmd exists', function()
    local acs = vim.api.nvim_get_autocmds({ event = 'BufDelete', group = 'AutosaveGroup' })
    assert.is_true(#acs > 0)
  end)
end)
