-- ============================================================================
-- OPTIONS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- LEADER KEY (Doit être défini AVANT les keymaps et les plugins)
-- ----------------------------------------------------------------------------
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- ----------------------------------------------------------------------------
-- Environnement portable (Windows / Linux / macOS / WSL)
-- ----------------------------------------------------------------------------
local env = require('utils.env')
local safe = require('utils.safe')

safe.call('core.options:env.setup', function()
  env.setup()
end)
safe.call('core.options:snacks_dir', function()
  env.ensure_snacks_dir()
end)

-- ----------------------------------------------------------------------------
-- OPTIONS GÉNÉRALES
-- ----------------------------------------------------------------------------
vim.o.number = true
vim.o.relativenumber = true
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.cursorline = true
vim.o.scrolloff = 10
vim.o.list = true
vim.o.confirm = true
vim.o.updatetime = 300
vim.o.winborder = 'rounded'
vim.o.clipboard = 'unnamedplus'
vim.o.showmode = false
vim.o.background = 'dark'

-- Confort d'édition
vim.o.mouse = 'a'
vim.o.signcolumn = 'yes' -- évite le « saut » du texte quand un diagnostic apparaît
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.inccommand = 'split' -- aperçu en direct de :s
vim.o.breakindent = true
vim.o.timeoutlen = 400 -- délai des séquences <leader> (défaut : 1000 ms)

-- Historique d'annulation persistant (indispensable avec l'autosave :
-- le fichier est sauvegardé en continu, l'undo doit survivre à la fermeture)
vim.o.undofile = true

vim.opt.shiftwidth = 4
vim.opt.tabstop = 4
vim.opt.expandtab = true
vim.o.autoindent = true
vim.o.smartindent = true

-- Comportement « éditeur classique » : Shift+flèches sélectionne, la frappe
-- remplace la sélection (mode Select). Retirer ces deux lignes pour le
-- comportement Vim pur.
vim.opt.keymodel = 'startsel,stopsel'
vim.opt.selectmode = 'mouse,key'

-- ----------------------------------------------------------------------------
-- APPARENCE DE BASE (Force le fond coloré même sans thème)
-- ----------------------------------------------------------------------------
local fallback_bg_main = '#121212'
local fallback_bg_float = '#040202'

vim.o.termguicolors = true

vim.api.nvim_set_hl(0, 'Normal', { bg = fallback_bg_main })
vim.api.nvim_set_hl(0, 'NormalFloat', { bg = fallback_bg_float })

vim.api.nvim_create_autocmd('ColorScheme', {
  desc = 'Forcer le fond coloré même avec le thème par défaut',
  callback = function()
    if vim.g.colors_name == nil or vim.g.colors_name == 'default' then
      vim.api.nvim_set_hl(0, 'Normal', { bg = fallback_bg_main })
      vim.api.nvim_set_hl(0, 'NormalFloat', { bg = fallback_bg_float })
    end
  end,
})
