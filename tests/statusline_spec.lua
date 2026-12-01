-- ============================================================================
-- STATUSLINE TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('core.statusline', function()
  local statusline = require('core.statusline')

  it('module loads without error', function()
    local ok = pcall(require, 'core.statusline')
    assert.is_true(ok)
  end)

  it('laststatus is 3 (global)', function()
    assert.are.equal(3, vim.o.laststatus)
  end)

  it('exposes a render function', function()
    assert.are.equal('function', type(statusline.render))
  end)

  it('render returns a non-empty string', function()
    local s = statusline.render()
    assert.is_truthy(type(s) == 'string' and #s > 0)
  end)

  it('statusline option calls render through v:lua', function()
    assert.is_truthy(vim.o.statusline:find('core.statusline', 1, true))
    assert.is_truthy(vim.o.statusline:find('render()', 1, true))
  end)

  it('maps compound insert modes (completion) to INSERT, not NORMAL', function()
    for _, mode in ipairs({ 'i', 'ic', 'ix' }) do
      local label = statusline.mode_label(mode)
      assert.are.equal(' INSERT ', label, 'mode ' .. mode)
    end
  end)

  it('maps terminal-normal mode and unknown modes', function()
    assert.are.equal(' T-NORMAL ', (statusline.mode_label('nt')))
    assert.are.equal(' NORMAL ', (statusline.mode_label('no')))
    assert.are.equal(' REPLACE ', (statusline.mode_label('Rv')))
    assert.are.equal(' NORMAL ', (statusline.mode_label('???')))
  end)
end)
