-- ============================================================================
-- COMPILER TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('tools.compiler', function()
  it('module loads without error', function()
    local ok = pcall(require, 'tools.compiler')
    assert.is_true(ok)
  end)

  it('F5 keymap is registered', function()
    assert.is_not_equal('', vim.fn.maparg('<F5>', 'n'))
  end)

  it('F6 keymap is registered', function()
    assert.is_not_equal('', vim.fn.maparg('<F6>', 'n'))
  end)

  it('detects gcc or wsl for .c files', function()
    local has_gcc = vim.fn.executable('gcc') == 1
    local has_wsl = vim.fn.executable('wsl') == 1
    -- Au moins l'un des deux doit exister pour que la config soit utilisable
    if vim.fn.has('win32') == 1 then
      assert.is_true(has_gcc or has_wsl, 'Windows needs gcc or wsl for C')
    end
  end)
end)
