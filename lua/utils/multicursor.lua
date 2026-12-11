-- ============================================================================
-- MULTI-CURSEURS (multicursor.nvim)
-- ============================================================================
-- Le plugin est installé et configuré À LA PREMIÈRE UTILISATION d'une des
-- touches ci-dessous : aucun coût au démarrage de Neovim.
--
-- Toutes les fonctions du plugin passent par `M.call(nom, ...)` : si une
-- fonction n'existe pas dans la version installée, on affiche un message clair
-- au lieu d'une erreur Lua.
-- ============================================================================

local safe = require('utils.safe')

local M = {}

--- Branche « 1.0 » : API stable, recommandée par le plugin.
--- (Si l'installation échoue, retirer `version` pour suivre la branche par défaut.)
local SPEC = { src = 'https://github.com/jake-stewart/multicursor.nvim', version = '1.0' }

--- Module du plugin, une fois chargé.
local plugin

--- Charge, configure et renvoie le plugin (une seule fois).
--- @return table|nil
function M.load()
  if plugin then
    return plugin
  end

  local ok, err = pcall(vim.pack.add, { SPEC }, { confirm = false })
  if not ok then
    safe.fail('multicursor:install', err)
    return nil
  end

  local ok_require, loaded = pcall(require, 'multicursor-nvim')
  if not ok_require then
    safe.fail('multicursor:require', loaded)
    return nil
  end

  loaded.setup()

  -- Touches actives UNIQUEMENT quand il y a plusieurs curseurs
  loaded.addKeymapLayer(function(layer_set)
    layer_set('n', '<Esc>', function()
      if not loaded.cursorsEnabled() then
        loaded.enableCursors()
      else
        loaded.clearCursors()
      end
    end, { desc = 'Multi-curseurs : réactiver / supprimer les curseurs' })
    layer_set({ 'n', 'x' }, '<leader>cx', loaded.deleteCursor, {
      desc = 'Multi-curseurs : supprimer le curseur principal',
    })
  end)

  plugin = loaded
  return plugin
end

--- Appelle `nom(...)` du plugin (chargé au besoin).
--- @param name string
--- @return any
function M.call(name, ...)
  local loaded = M.load()
  if not loaded then
    return nil
  end

  local fn = loaded[name]
  if type(fn) ~= 'function' then
    vim.notify(
      ('multicursor.nvim : fonction « %s » introuvable (version incompatible ?)'):format(name),
      vim.log.levels.ERROR,
      { title = 'Multi-curseurs' }
    )
    return nil
  end
  return fn(...)
end

--- Déclare les touches (appelé par core/keymaps.lua).
function M.setup_keymaps()
  local map = vim.keymap.set

  -- Souris : Alt+clic ajoute / retire un curseur, Alt+glisser en ajoute en colonne
  map('n', '<A-LeftMouse>', function()
    M.call('handleMouse')
  end, { desc = 'Multi-curseurs : ajouter/retirer un curseur (Alt+clic)' })
  map('n', '<A-LeftDrag>', function()
    M.call('handleMouseDrag')
  end, { desc = 'Multi-curseurs : glisser' })
  map('n', '<A-LeftRelease>', function()
    M.call('handleMouseRelease')
  end, { desc = 'Multi-curseurs : relâcher' })

  -- Clavier (équivalents de Ctrl+D / Ctrl+Shift+L de VS Code)
  map({ 'n', 'x' }, '<A-d>', function()
    M.call('matchAddCursor', 1)
  end, { desc = 'Multi-curseurs : ajouter la prochaine occurrence' })
  map({ 'n', 'x' }, '<A-D>', function()
    M.call('matchSkipCursor', 1)
  end, { desc = 'Multi-curseurs : ignorer cette occurrence, passer à la suivante' })
  map({ 'n', 'x' }, '<leader>cm', function()
    M.call('matchAllAddCursors')
  end, { desc = 'Multi-curseurs : toutes les occurrences' })
  map({ 'n', 'x' }, '<leader>cj', function()
    M.call('lineAddCursor', 1)
  end, { desc = 'Multi-curseurs : ajouter un curseur en dessous' })
  map({ 'n', 'x' }, '<leader>ck', function()
    M.call('lineAddCursor', -1)
  end, { desc = 'Multi-curseurs : ajouter un curseur au-dessus' })
end

--- Réinitialise l'état (tests uniquement).
function M._reset()
  plugin = nil
end

return M
