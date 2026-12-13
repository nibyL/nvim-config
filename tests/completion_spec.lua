-- ============================================================================
-- COMPLETION TESTS (mode « replace »)
-- ============================================================================
if not _G.describe then
  return
end

describe('utils.completion', function()
  local completion = require('utils.completion')

  local function fresh(line, col)
    vim.cmd('enew!')
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { line })
    vim.api.nvim_win_set_cursor(0, { 1, col })
  end

  --- Fausse commande `accept` : insère « XYZ » au curseur et se place derrière.
  local function fake_cmp(accepts)
    return {
      accept = function()
        if not accepts then
          return false
        end
        local col = vim.api.nvim_win_get_cursor(0)[2]
        vim.api.nvim_buf_set_text(0, 0, col, 0, col, { 'XYZ' })
        vim.api.nvim_win_set_cursor(0, { 1, col + 3 })
        return true
      end,
    }
  end

  after_each(function()
    vim.g.suggest_insert_mode = nil
  end)

  describe('word_tail', function()
    it('returns the rest of the word to the right of the cursor', function()
      assert.are.equal('bar', completion.word_tail('foobar baz', 3))
    end)

    it('is empty at the end of a word or before a non-word character', function()
      assert.are.equal('', completion.word_tail('foobar baz', 6))
      assert.are.equal('', completion.word_tail('foo(bar)', 3))
    end)
  end)

  describe('accept_replace', function()
    it('replaces the rest of the word (replace mode, the default)', function()
      fresh('foobar baz', 3)
      assert.is_true(completion.accept_replace(fake_cmp(true)))
      vim.wait(50)
      assert.are.same({ 'fooXYZ baz' }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    end)

    it('keeps the rest of the word in insert mode', function()
      vim.g.suggest_insert_mode = 'insert'
      fresh('foobar baz', 3)
      assert.is_true(completion.accept_replace(fake_cmp(true)))
      vim.wait(50)
      assert.are.same({ 'fooXYZbar baz' }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    end)

    it('leaves the text alone and falls back when nothing is accepted', function()
      fresh('foobar baz', 3)
      assert.is_false(completion.accept_replace(fake_cmp(false)))
      vim.wait(50)
      assert.are.same({ 'foobar baz' }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    end)

    it('does nothing more when the cursor is at the end of a word', function()
      fresh('foo baz', 3)
      assert.is_true(completion.accept_replace(fake_cmp(true)))
      vim.wait(50)
      assert.are.same({ 'fooXYZ baz' }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    end)
  end)
end)
