-- ============================================================================
-- ON_DEMAND TESTS
-- ============================================================================
-- vim.pack.add est remplacé par une fonction factice (option `add`) : aucun
-- accès réseau. Les événements `User` avec `pattern` servent de déclencheurs.
-- ============================================================================
if not _G.describe then
  return
end

describe('core.on_demand', function()
  local on_demand = require('core.on_demand')
  local safe = require('utils.safe')

  local function find_group(name)
    for _, group in ipairs(on_demand.status()) do
      if group.name == name then
        return group
      end
    end
    return nil
  end

  before_each(function()
    safe._reset()
  end)

  it('registers a pending group with a lazyload description', function()
    on_demand.on('User', { 'https://example.invalid/pending' }, {
      name = 'spec-pending',
      pattern = 'SpecLazyPending',
      add = function() end,
    })

    local group = find_group('spec-pending')
    assert.is_not_nil(group)
    assert.are.equal('pending', group.state)

    local found = false
    for _, ac in ipairs(vim.api.nvim_get_autocmds({ event = 'User' })) do
      if ac.desc == 'lazyload: spec-pending' then
        found = true
      end
    end
    assert.is_true(found, 'autocmd with desc "lazyload: spec-pending" not found')
  end)

  it('is idempotent for the same name', function()
    local first = on_demand.on('User', { 'x' }, {
      name = 'spec-idem',
      pattern = 'SpecLazyIdem',
      add = function() end,
    })
    local second = on_demand.on('User', { 'y' }, { name = 'spec-idem', pattern = 'SpecLazyIdem' })
    assert.are.equal(first, second)
  end)

  it('adds plugins, THEN runs setup exactly once', function()
    local calls = {}
    local plugins = { 'https://example.invalid/loaded' }

    on_demand.on('User', plugins, {
      name = 'spec-loaded',
      pattern = 'SpecLazyLoaded',
      replay = false,
      add = function(added)
        table.insert(calls, 'add')
        assert.are.same(plugins, added)
      end,
      setup = function()
        table.insert(calls, 'setup')
      end,
    })

    vim.api.nvim_exec_autocmds('User', { pattern = 'SpecLazyLoaded' })
    vim.api.nvim_exec_autocmds('User', { pattern = 'SpecLazyLoaded' })

    assert.are.same({ 'add', 'setup' }, calls)
    assert.are.equal('loaded', find_group('spec-loaded').state)
    assert.are.equal(0, vim.tbl_count(safe.get_setup_failures()))
  end)

  it('records a failure and re-arms when add fails', function()
    local attempts = 0

    on_demand.on('User', { 'https://example.invalid/fail' }, {
      name = 'spec-fail',
      pattern = 'SpecLazyFail',
      replay = false,
      add = function()
        attempts = attempts + 1
        error('network down')
      end,
      setup = function()
        error('setup must not run when add failed')
      end,
    })

    vim.api.nvim_exec_autocmds('User', { pattern = 'SpecLazyFail' })

    assert.are.equal(1, attempts)
    assert.is_not_nil(safe.get_setup_failures()['lazyload:spec-fail'])

    local group = find_group('spec-fail')
    assert.are.equal('pending', group.state)
    assert.is_truthy(group.error:find('network down', 1, true))

    -- Le ré-armement est différé (vim.schedule) : on laisse la boucle tourner
    vim.wait(100)

    -- Nouvelle chance au déclenchement suivant
    vim.api.nvim_exec_autocmds('User', { pattern = 'SpecLazyFail' })
    assert.are.equal(2, attempts)
  end)

  it('isolates a failing setup (plugin stays loaded)', function()
    on_demand.on('User', { 'https://example.invalid/badsetup' }, {
      name = 'spec-badsetup',
      pattern = 'SpecLazyBadSetup',
      replay = false,
      add = function() end,
      setup = function()
        error('setup exploded')
      end,
    })

    vim.api.nvim_exec_autocmds('User', { pattern = 'SpecLazyBadSetup' })

    assert.are.equal('loaded', find_group('spec-badsetup').state)
    assert.is_not_nil(safe.get_setup_failures()['lazyload:spec-badsetup:setup'])
  end)
end)
