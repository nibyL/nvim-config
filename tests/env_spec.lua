-- ============================================================================
-- ENV TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('Environment utils', function()
  local env = require('utils.env')

  it('detects the current OS correctly', function()
    local uname = vim.uv.os_uname().sysname
    if uname:find('Windows') then
      assert.is_true(env.is_windows)
      assert.is_false(env.is_linux)
    elseif uname == 'Linux' then
      assert.is_true(env.is_linux)
      assert.is_false(env.is_windows)
    end
  end)

  it('finds a known executable (git)', function()
    local path = env.find_executable('git')
    assert.is_not_nil(path, 'git should be found')
  end)

  it('returns nil for a non-existent executable', function()
    local path = env.find_executable('this_binary_does_not_exist_12345')
    assert.is_nil(path)
  end)

  it('returns at least one valid disk root', function()
    local roots = env.get_disk_roots()
    assert.is_true(#roots > 0)
    for _, root in ipairs(roots) do
      assert.is_true(vim.fn.isdirectory(root) == 1, 'Root must be a directory: ' .. root)
    end
  end)
  it('shell_kind classifies shells by name, whatever the path style', function()
    assert.are.equal('pwsh', env.shell_kind('C:\\Program Files\\PowerShell\\7\\pwsh.exe'))
    assert.are.equal('pwsh', env.shell_kind('powershell.exe'))
    assert.are.equal('cmd', env.shell_kind('C:/Windows/System32/CMD.EXE'))
    assert.are.equal('posix', env.shell_kind('/bin/bash'))
    assert.are.equal('posix', env.shell_kind('/usr/bin/fish'))
  end)

  it('get_shell returns the configured shell', function()
    assert.are.equal(vim.o.shell, env.get_shell())
  end)

  it('get_fd_excludes always excludes .git and node_modules', function()
    local excludes = env.get_fd_excludes()
    assert.is_true(vim.tbl_contains(excludes, '.git'))
    assert.is_true(vim.tbl_contains(excludes, 'node_modules'))
  end)

  it('get_fd_excludes returns a fresh table (callers may extend it)', function()
    local first = env.get_fd_excludes()
    table.insert(first, '*.tmp')
    assert.is_false(vim.tbl_contains(env.get_fd_excludes(), '*.tmp'))
  end)

  it('setup_tempdir returns an existing directory', function()
    local dir = env.setup_tempdir()
    assert.is_true(vim.fn.isdirectory(dir) == 1, 'tempdir must exist: ' .. tostring(dir))
  end)
end)
