-- ============================================================================
-- DIAGNOSTICS
-- ============================================================================
-- Retourne une fonction `setup` appelée par init.lua (via safe.call).
-- La configuration native (signes) est toujours appliquée ; le texte virtuel
-- natif n'est désactivé que si tiny-inline-diagnostic est réellement chargé,
-- afin de ne jamais se retrouver sans aucun affichage inline.
-- ============================================================================

local lazyload = require('core.on_demand')

return function()
  -- Configuration native de Neovim (toujours dispo)
  vim.diagnostic.config({
    signs = {
      text = {
        [vim.diagnostic.severity.ERROR] = '●',
        [vim.diagnostic.severity.WARN] = '●',
        [vim.diagnostic.severity.INFO] = '●',
        [vim.diagnostic.severity.HINT] = '●',
      },
    },
  })

  lazyload.on('BufEnter', { 'https://github.com/rachartier/tiny-inline-diagnostic.nvim' }, {
    name = 'tiny-inline-diagnostic',
    replay = false,
    setup = function()
      require('tiny-inline-diagnostic').setup({
        options = {
          multilines = { enabled = true },
        },
        preset = 'ghost',
      })
      -- Le plugin remplace le texte virtuel natif
      vim.diagnostic.config({ virtual_text = false })
    end,
  })
end
