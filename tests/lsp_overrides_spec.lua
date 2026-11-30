-- ============================================================================
-- LSP REGISTRY & OVERRIDES TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('lsp.registry', function()
  local registry = require('lsp.registry')

  it('is a non-empty list', function()
    assert.is_true(#registry > 0)
  end)

  it('has a non-empty name and bin for every entry', function()
    for i, srv in ipairs(registry) do
      assert.are.equal('string', type(srv.name), 'entry ' .. i .. ': name must be a string')
      assert.are.equal('string', type(srv.bin), 'entry ' .. i .. ': bin must be a string')
      assert.is_true(srv.name ~= '', 'entry ' .. i .. ': empty name')
      assert.is_true(srv.bin ~= '', 'entry ' .. i .. ': empty bin')
    end
  end)

  it('has unique server names', function()
    local seen = {}
    for _, srv in ipairs(registry) do
      assert.is_nil(seen[srv.name], 'duplicate server: ' .. srv.name)
      seen[srv.name] = true
    end
  end)
end)

describe('lsp.overrides', function()
  local overrides = require('lsp.overrides')
  local missing = 'serveur_sans_override_12345'

  it('detects existing override files', function()
    assert.is_true(overrides.exists('clangd'))
    assert.is_true(overrides.exists('lua_ls'))
  end)

  it('reports no override for a server without file', function()
    assert.is_false(overrides.exists(missing))
  end)

  it('returns nil, nil when there is no override (not an error)', function()
    local mod, err = overrides.load(missing)
    assert.is_nil(mod)
    assert.is_nil(err)
  end)

  it('loads an existing override as a table', function()
    local mod, err = overrides.load('lua_ls')
    assert.is_nil(err)
    assert.are.equal('table', type(mod))
  end)
end)
