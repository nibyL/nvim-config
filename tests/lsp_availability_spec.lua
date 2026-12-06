-- ============================================================================
-- LSP AVAILABILITY TESTS (cache des binaires)
-- ============================================================================
-- Accès disque et `executable()` sont remplacés par des fonctions factices.
-- ============================================================================
if not _G.describe then
  return
end

describe('lsp.availability', function()
  local availability = require('lsp.availability')

  local function make_state(present)
    return { path = '/a:/b', now = 1000, lookups = 0, present = present or {}, stored = nil }
  end

  local function make_io(state)
    return {
      path = function()
        return state.path
      end,
      now = function()
        return state.now
      end,
      executable = function(bin)
        state.lookups = state.lookups + 1
        return state.present[bin] == true
      end,
      read = function()
        return state.stored
      end,
      write = function(data)
        state.stored = data
      end,
      delete = function()
        state.stored = nil
      end,
    }
  end

  local BINS = { 'clangd', 'jdtls', 'nu' }

  it('looks every binary up once and stores the result', function()
    local state = make_state({ clangd = true, jdtls = true })
    local found, cached = availability.resolve(BINS, make_io(state))
    assert.are.same({ clangd = true, jdtls = true, nu = false }, found)
    assert.is_false(cached)
    assert.are.equal(3, state.lookups)
    assert.is_not_nil(state.stored)
  end)

  it('reuses the cache without any lookup', function()
    local state = make_state({ clangd = true })
    local io = make_io(state)
    availability.resolve(BINS, io)
    state.lookups = 0

    local found, cached = availability.resolve(BINS, io)
    assert.is_true(cached)
    assert.are.equal(0, state.lookups)
    assert.is_true(found.clangd)
    assert.is_false(found.nu)
  end)

  it('rescans when the PATH changes (installing a tool is enough)', function()
    local state = make_state({ clangd = true })
    local io = make_io(state)
    availability.resolve(BINS, io)

    state.path = '/a:/b:/c'
    state.present.nu = true
    local found, cached = availability.resolve(BINS, io)
    assert.is_false(cached)
    assert.is_true(found.nu)
  end)

  it('rescans when the list of binaries changes', function()
    local state = make_state({ clangd = true })
    local io = make_io(state)
    availability.resolve(BINS, io)

    local _, cached = availability.resolve({ 'clangd', 'jdtls', 'nu', 'svelteserver' }, io)
    assert.is_false(cached)
  end)

  it('expires after 24 hours', function()
    local state = make_state({ clangd = true })
    local io = make_io(state)
    availability.resolve(BINS, io)

    state.now = state.now + 23 * 3600
    assert.is_true(select(2, availability.resolve(BINS, io)))

    state.now = state.now + 2 * 3600
    assert.is_false(select(2, availability.resolve(BINS, io)))
  end)

  it('clear() forces a new scan', function()
    local state = make_state({ clangd = true })
    local io = make_io(state)
    availability.resolve(BINS, io)

    availability.clear(io)
    assert.is_nil(state.stored)
    assert.is_false(select(2, availability.resolve(BINS, io)))
  end)

  it('ignores a corrupted cache entry', function()
    local state = make_state({ clangd = true })
    state.stored = { signature = 'x', found = 'not a table', time = 'nope' }
    local found, cached = availability.resolve(BINS, make_io(state))
    assert.is_false(cached)
    assert.is_true(found.clangd)
  end)
end)
