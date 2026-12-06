-- ============================================================================
-- UI & OUTILS
-- ============================================================================
-- Retourne une fonction `setup` appelée par init.lua (via safe.call).
--   - Snacks et le thème : configurés immédiatement (plugins déjà chargés).
--   - gitsigns, quicker, autopairs : chargés par événement ; leur `setup`
--     s'exécute juste après leur chargement (voir core/on_demand.lua).
-- ============================================================================

local lazyload = require('core.on_demand')
local safe = require('utils.safe')

return function()
  -- --------------------------------------------------------------------------
  -- Snacks
  -- --------------------------------------------------------------------------
  safe.call('plugins.ui:snacks', function()
    require('snacks').setup({
      terminal = {
        enabled = true,
        win = {
          keys = {
            -- Esc simple → mode Normal, sauf pour les applications plein écran
            -- (lazygit, fzf, nvim…) qui ont besoin du vrai <Esc>.
            term_normal = {
              '<esc>',
              function(self)
                if require('utils.terminal').runs_fullscreen_app(self.buf) then
                  return '<esc>'
                end
                vim.cmd('stopinsert')
              end,
              mode = 't',
              expr = true,
              desc = 'Esc → mode Normal (sauf applications plein écran)',
            },
          },
        },
      },
      picker = {
        enabled = true,
        sources = {
          files = { hidden = true, ignored = false },
          grep = { hidden = true, ignored = false },
          explorer = { hidden = true, ignored = true },
        },
      },
    })
  end)

  -- --------------------------------------------------------------------------
  -- Thème persistant (dans son propre safe.call : un échec ne bloque rien)
  -- --------------------------------------------------------------------------
  safe.call('plugins.ui:colorscheme', function()
    require('utils.theme').apply()
  end)

  -- --------------------------------------------------------------------------
  -- Git : à l'ouverture d'un fichier
  -- --------------------------------------------------------------------------
  lazyload.on('BufReadPost', { 'https://github.com/lewis6991/gitsigns.nvim' }, {
    name = 'gitsigns',
    setup = function()
      require('gitsigns').setup({})
    end,
  })

  -- --------------------------------------------------------------------------
  -- Quickfix amélioré
  -- --------------------------------------------------------------------------
  lazyload.on('BufEnter', { 'https://github.com/stevearc/quicker.nvim' }, {
    name = 'quicker',
    replay = false,
    setup = function()
      require('quicker').setup({})
    end,
  })

  -- --------------------------------------------------------------------------
  -- Autopairs : uniquement en insertion (setup unique, dans le callback)
  -- --------------------------------------------------------------------------
  lazyload.on('InsertEnter', { 'https://github.com/windwp/nvim-autopairs' }, {
    name = 'autopairs',
    setup = function()
      require('nvim-autopairs').setup({})
    end,
  })
end
