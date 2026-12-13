-- ============================================================================
-- COMPLÉTION : mode « replace » (équivalent de editor.suggest.insertMode de VS Code)
-- ============================================================================
-- Exemple, curseur représenté par | :
--
--     fo|obar        accepter « format »
--       insert  → format|obar     (le reste du mot est conservé : comportement par défaut)
--       replace → format|         (le reste du mot est remplacé)
--
-- Réglage : `vim.g.suggest_insert_mode = 'insert'` rétablit le comportement par défaut
-- (valeur par défaut : 'replace').
-- ============================================================================

local M = {}

--- Reste du mot situé à droite du curseur (vide si le curseur est en fin de mot).
--- @param line string
--- @param col integer  colonne du curseur (octets, 0-indexée, comme nvim_win_get_cursor)
--- @return string
function M.word_tail(line, col)
  return vim.fn.matchstr(line:sub(col + 1), '^\\k*')
end

--- Supprime `tail` s'il se trouve toujours juste après le curseur.
local function remove_tail(tail)
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1] - 1, cursor[2]
  local line = vim.api.nvim_get_current_line()
  if line:sub(col + 1, col + #tail) == tail then
    vim.api.nvim_buf_set_text(0, row, col, row, col + #tail, {})
  end
end

--- Commande blink : accepte la suggestion et remplace le reste du mot à droite.
--- Usage dans le keymap blink : `['<CR>'] = { require('utils.completion').accept_replace, 'fallback' }`
--- @param cmp table  module blink.cmp (passé par blink aux commandes personnalisées)
--- @return boolean accepted  true = touche consommée (pas de repli)
function M.accept_replace(cmp)
  local replace = vim.g.suggest_insert_mode ~= 'insert'
  local line = vim.api.nvim_get_current_line()
  local tail = replace and M.word_tail(line, vim.api.nvim_win_get_cursor(0)[2]) or ''

  if not cmp.accept() then
    return false
  end

  if tail ~= '' then
    -- Après l'insertion de la suggestion (qu'elle soit appliquée tout de suite ou
    -- au prochain tour de boucle, le résultat est le même). Pas pour un snippet :
    -- le curseur est alors sur un champ à remplir, pas en fin de mot.
    vim.schedule(function()
      if not vim.snippet.active() then
        remove_tail(tail)
      end
    end)
  end
  return true
end

return M
