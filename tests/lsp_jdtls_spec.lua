-- ============================================================================
-- JDTLS OVERRIDE TESTS (racine du projet)
-- ============================================================================
if not _G.describe then
  return
end

describe('lsp.jdtls override', function()
  local override = require('lsp.jdtls')

  local function project_root_of(file)
    vim.cmd('edit ' .. vim.fn.fnameescape(file))
    local found
    override.root_dir(vim.api.nvim_get_current_buf(), function(dir)
      found = dir
    end)
    vim.cmd('bwipeout!')
    return found
  end

  it('detects an Eclipse project (.project / .classpath) as the root', function()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root .. '/src', 'p')
    vim.fn.writefile({ '<projectDescription/>' }, root .. '/.project')
    vim.fn.writefile({ 'class A {}' }, root .. '/src/A.java')

    local found = project_root_of(root .. '/src/A.java')
    assert.are.equal(vim.fs.normalize(root), vim.fs.normalize(found))
    vim.fn.delete(root, 'rf')
  end)

  it('prefers the nearest marker (nested project)', function()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root .. '/inner/src', 'p')
    vim.fn.writefile({ '<project/>' }, root .. '/pom.xml')
    vim.fn.writefile({ '<projectDescription/>' }, root .. '/inner/.project')
    vim.fn.writefile({ 'class B {}' }, root .. '/inner/src/B.java')

    local found = project_root_of(root .. '/inner/src/B.java')
    assert.are.equal(vim.fs.normalize(root .. '/inner'), vim.fs.normalize(found))
    vim.fn.delete(root, 'rf')
  end)

  it('falls back to the file folder when there is no marker at all', function()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root, 'p')
    vim.fn.writefile({ 'class C {}' }, root .. '/C.java')

    local found = project_root_of(root .. '/C.java')
    assert.is_not_nil(found)
    vim.fn.delete(root, 'rf')
  end)
end)
