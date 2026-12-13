-- ============================================================================
-- BLINK.CMP
-- ============================================================================
-- Retourne une fonction `setup` appelée par init.lua (via safe.call).
-- Le plugin est installé/chargé immédiatement par plugins/init.lua ; si le
-- require échoue, l'erreur remonte à safe.call (visible dans :CheckConfig)
-- au lieu d'être avalée silencieusement.
-- ============================================================================

return function()
  local ok, blink = pcall(require, 'blink.cmp')
  if not ok then
    vim.g._blink_state = 'missing'
    error('blink.cmp introuvable (installation échouée ?) : ' .. tostring(blink))
  end

  -- Construction du moteur fuzzy Rust (asynchrone, sans bloquer Neovim)
  if type(blink.library_available) == 'function' and not blink.library_available() then
    vim.notify(
      'Blink.cmp : compilation du moteur Rust en arrière-plan...',
      vim.log.levels.INFO,
      { title = 'Blink' }
    )
    pcall(blink.build, { notify = false })
  end

  blink.setup({
    keymap = {
      ['<CR>'] = { require('utils.completion').accept_replace, 'fallback' },
      ['<Tab>'] = { 'select_next', 'snippet_forward', 'fallback' },
      ['<S-Tab>'] = { 'select_prev', 'snippet_backward', 'fallback' },
      ['<Esc>'] = { 'cancel', 'fallback' },
      ['<C-Space>'] = { 'show', 'show_documentation', 'hide' },
    },
    completion = {
      accept = {
        auto_brackets = { enabled = true },
      },
    },
    sources = {
      default = { 'lsp', 'path', 'snippets', 'buffer' },
    },
    fuzzy = {
      implementation = 'rust',
    },
  })

  vim.g._blink_state = 'ready'
end
