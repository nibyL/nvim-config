-- ============================================================================
-- TABLINE TESTS
-- ============================================================================
if not _G.describe then
  return
end

describe('tools.tabline', function()
  local tabline = require('tools.tabline')

  local function len(text)
    return #text
  end

  it('is always visible', function()
    assert.are.equal(2, vim.o.showtabline)
  end)

  it('tabline option calls render through v:lua', function()
    assert.is_truthy(vim.o.tabline:find('tools.tabline', 1, true))
    assert.is_truthy(vim.o.tabline:find('render()', 1, true))
  end)

  describe('labels', function()
    it('uses the file name only', function()
      local texts = tabline.labels({
        { name = '/p/src/a.lua', buftype = '' },
        { name = 'C:\\p\\b.java', buftype = '' },
      })
      assert.are.same({ 'a.lua', 'b.java' }, texts)
    end)

    it('adds the parent folder to duplicate names only', function()
      local texts = tabline.labels({
        { name = '/p/models/user.lua', buftype = '' },
        { name = '/p/views/user.lua', buftype = '' },
        { name = '/p/init.lua', buftype = '' },
      })
      assert.are.same({ 'models/user.lua', 'views/user.lua', 'init.lua' }, texts)
    end)

    it('names unnamed and terminal buffers', function()
      local texts = tabline.labels({
        { name = '', buftype = '' },
        { name = 'term://C:/x//123:pwsh', buftype = 'terminal' },
      })
      assert.are.same({ '[No Name]', 'terminal' }, texts)
    end)
  end)

  describe('item_width', function()
    it('counts index, text and spacing', function()
      assert.are.equal(7, tabline.item_width(1, 'abc', false, len))
      assert.are.equal(8, tabline.item_width(10, 'abc', false, len))
    end)

    it('adds two columns for the modified marker', function()
      assert.are.equal(9, tabline.item_width(1, 'abc', true, len))
    end)
  end)

  describe('window', function()
    it('shows everything when it fits', function()
      local first, last = tabline.window({ 10, 10, 10 }, 2, 30)
      assert.are.equal(1, first)
      assert.are.equal(3, last)
    end)

    it('keeps the current tab visible and reserves room for the arrows', function()
      local widths = { 10, 10, 10, 10, 10 }
      local first, last = tabline.window(widths, 3, 30)
      assert.are.same({ 3, 4 }, { first, last })
      first, last = tabline.window(widths, 1, 30)
      assert.are.same({ 1, 2 }, { first, last })
      first, last = tabline.window(widths, 5, 30)
      assert.are.same({ 4, 5 }, { first, last })
    end)

    it('handles an empty list and an out-of-range current index', function()
      local first, last = tabline.window({}, 1, 80)
      assert.are.same({ 1, 0 }, { first, last })
      first, last = tabline.window({ 10, 10 }, 9, 15)
      assert.are.equal(2, first)
      assert.are.equal(2, last)
    end)
  end)

  describe('render and navigation', function()
    it('returns a string with the selected-tab highlight', function()
      local text = tabline.render()
      assert.are.equal('string', type(text))
      assert.is_truthy(text:find('UserTabSel', 1, true))
    end)

    it('goto_index switches to the matching listed buffer', function()
      local original = vim.api.nvim_get_current_buf()
      local created = vim.api.nvim_create_buf(true, false)

      local index
      for position, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
        if info.bufnr == created then
          index = position
        end
      end
      assert.is_not_nil(index)

      tabline.goto_index(index)
      assert.are.equal(created, vim.api.nvim_get_current_buf())

      vim.api.nvim_set_current_buf(original)
      vim.api.nvim_buf_delete(created, { force = true })
    end)

    it('goto_index ignores an unknown index', function()
      local before = vim.api.nvim_get_current_buf()
      tabline.goto_index(999)
      assert.are.equal(before, vim.api.nvim_get_current_buf())
    end)
    it('goto_last jumps to the last listed buffer', function()
      local original = vim.api.nvim_get_current_buf()
      local created = vim.api.nvim_create_buf(true, false)

      tabline.goto_last()
      assert.are.equal(created, vim.api.nvim_get_current_buf())

      vim.api.nvim_set_current_buf(original)
      vim.api.nvim_buf_delete(created, { force = true })
    end)

    it('makes every tab clickable through a global handler', function()
      assert.are.equal('function', type(_G.UserTabline.click))
      assert.is_truthy(tabline.render():find('@v:lua.UserTabline.click@', 1, true))
    end)

    it('left click selects a tab, middle click closes it', function()
      local original = vim.api.nvim_get_current_buf()
      local created = vim.api.nvim_create_buf(true, false)

      tabline.click(created, 1, 'l', '')
      assert.are.equal(created, vim.api.nvim_get_current_buf())

      vim.api.nvim_set_current_buf(original)
      tabline.click(created, 1, 'm', '')
      assert.is_false(vim.api.nvim_buf_is_valid(created) and vim.fn.buflisted(created) == 1)
    end)

    it('registers the :Tab command', function()
      assert.are.equal(2, vim.fn.exists(':Tab'))
    end)
  end)
end)
