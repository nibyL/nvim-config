-- ============================================================================
-- INSTALLATION DES PLUGINS IMMÉDIATS (vim.pack)
-- ============================================================================
-- Ce fichier n'installe/charge que ce qui est nécessaire dès le démarrage.
-- Les plugins chargés PARESSEUSEMENT sont déclarés à côté de leur
-- configuration (plugins/ui.lua, plugins/diagnostics.lua) via core.on_demand,
-- qui exécute leur `setup` juste après leur chargement.
--
-- blink.cmp est volontairement IMMÉDIAT : le LSP a besoin de ses capabilities
-- dès l'activation des serveurs. Le charger sur BufReadPost n'apportait rien
-- (le LSP attendait de toute façon) et créait une course au démarrage.
-- ============================================================================

local safe = require('utils.safe')

-- Plugin natif de Neovim (absent des versions plus anciennes : on tolère)
pcall(vim.cmd, 'packadd! nohlsearch')

-- ============================================================================
-- FONCTION DE SÉCURISATION DE L'INSTALLATION
-- ============================================================================
local function pack_add_safe(plugins, label)
  return safe.call('plugins.init:' .. label, function()
    vim.pack.add(plugins, { confirm = false })
  end)
end

-- ============================================================================
-- 1. UI DE BASE ET THÈMES
-- ============================================================================
pack_add_safe({
  'https://github.com/folke/snacks.nvim',
  'https://github.com/nvim-treesitter/nvim-treesitter',
  'https://github.com/D0nw0r/dark2026.nvim',
  'https://github.com/Mofiqul/dracula.nvim',
  'https://github.com/folke/tokyonight.nvim',
  'https://github.com/Mofiqul/vscode.nvim',
}, 'core_ui')

-- ============================================================================
-- 2. COMPLÉTION (immédiat : requis par le LSP)
-- ============================================================================
pack_add_safe({
  'https://github.com/saghen/blink.lib',
  'https://github.com/saghen/blink.cmp',
}, 'completion')

-- ============================================================================
-- 3. LSP (configs par défaut des serveurs)
-- ============================================================================
pack_add_safe({ 'https://github.com/neovim/nvim-lspconfig' }, 'lspconfig')

-- ============================================================================
-- 4. LEAP (mappings s / S définis dans tools/leap.lua)
-- ============================================================================
pack_add_safe({ 'https://codeberg.org/andyg/leap.nvim' }, 'leap')
