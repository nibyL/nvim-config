-- ============================================================================
-- MULTICURSOR TESTS
-- ============================================================================
-- vim.pack.add et le plugin sont remplacés par des doublures : aucun accès réseau.
-- ============================================================================
if not _G.describe then
  return
end

describe('utils.multicursor', function()
  local multicursor = require('utils.multicursor')
  local safe = require('utils.safe')

  local real_add, added, calls, layers

  local function fake_plugin()
    return {
      setup = function()
        table.insert(calls, 'setup')
      end,
      addKeymapLayer = function()
        table.insert(layers, 'layer')
      end,
      handleMouse = function()
        table.insert(calls, 'handleMouse')
      end,
      matchAddCursor = function(direction)
        table.insert(calls, 'matchAddCursor:' .. direction)
      end,
    }
  end

  before_each(function()
    real_add = vim.pack.add
    added, calls, layers = nil, {}, {}
    vim.pack.add = function(specs)
      added = specs
    end
    package.loaded['multicursor-nvim'] = fake_plugin()
    multicursor._reset()
    safe._reset()
  end)

  after_each(function()
    vim.pack.add = real_add
    package.loaded['multicursor-nvim'] = nil
    multicursor._reset()
  end)

  it('installs the plugin from its repository on first use', function()
    multicursor.call('handleMouse')
    assert.is_truthy(added[1].src:find('jake-stewart/multicursor.nvim', 1, true))
  end)

  it('sets the plugin up exactly once, whatever the number of calls', function()
    multicursor.call('handleMouse')
    multicursor.call('handleMouse')
    multicursor.call('matchAddCursor', 1)
    assert.are.equal(1, #vim.tbl_filter(function(c)
      return c == 'setup'
    end, calls))
    assert.are.equal(1, #layers)
  end)

  it('forwards the arguments to the plugin', function()
    multicursor.call('matchAddCursor', -1)
    assert.is_true(vim.tbl_contains(calls, 'matchAddCursor:-1'))
  end)

  it('reports a missing plugin function instead of raising an error', function()
    local ok = pcall(multicursor.call, 'nope')
    assert.is_true(ok)
  end)

  it('records a failed installation without raising', function()
    vim.pack.add = function()
      error('network down')
    end
    multicursor._reset()
    local ok = pcall(multicursor.call, 'handleMouse')
    assert.is_true(ok)
    assert.is_not_nil(safe.get_setup_failures()['multicursor:install'])
  end)

  it('maps Alt+click and the keyboard shortcuts', function()
    for _, lhs in ipairs({
      '<A-LeftMouse>',
      '<A-LeftDrag>',
      '<A-LeftRelease>',
      '<A-d>',
      '<A-D>',
      '<leader>cm',
      '<leader>cj',
      '<leader>ck',
    }) do
      assert.is_not_equal('', vim.fn.maparg(lhs, 'n'), 'Missing keymap: ' .. lhs)
    end
  end)
end)
