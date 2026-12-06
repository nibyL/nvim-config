-- ============================================================================
-- LIGNE VIDE EN MODE NORMAL (<CR>)
-- ============================================================================
-- `insert_below(count)` insère `count` ligne(s) vide(s) sous le curseur, place
-- le curseur sur la dernière et mémorise l'indentation de la ligne d'origine.
-- Au prochain passage en Insertion sur cette ligne (i, a, A…), l'indentation
-- est appliquée ; si rien n'est tapé, elle est retirée en sortie : aucune
-- ligne blanche n'est enregistrée avec des espaces parasites.
--
-- Le chargement est paresseux (premier <CR>) : aucun coût au démarrage.
-- ============================================================================

local M = {}

local namespace = vim.api.nvim_create_namespace('UserBlankLine')
local group = vim.api.nvim_create_augroup('UserBlankLine', { clear = true })

--- pending[buf][extmark_id] = indentation à appliquer à cette ligne vide
local pending = {}

--- Indentation posée par InsertEnter : retirée en sortie si rien n'est tapé.
local applied

--- Repère mémorisé sur la ligne `row` (0-indexée) du buffer.
--- @return integer|nil id
--- @return string|nil indent
local function pending_at(buf, row)
  local marks = vim.api.nvim_buf_get_extmarks(buf, namespace, { row, 0 }, { row, -1 }, {})
  for _, mark in ipairs(marks) do
    local indent = pending[buf] and pending[buf][mark[1]]
    if indent then
      return mark[1], indent
    end
  end
  return nil, nil
end

--- Insère `count` ligne(s) vide(s) sous le curseur.
--- @param count integer
function M.insert_below(count)
  local buf = vim.api.nvim_get_current_buf()
  local row = vim.api.nvim_win_get_cursor(0)[1] - 1
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ''

  -- Sur une ligne vide déjà mémorisée, on hérite de son indentation
  local _, inherited = pending_at(buf, row)
  local indent = inherited or line:match('^%s*')

  local blanks = {}
  for index = 1, count do
    blanks[index] = ''
  end
  vim.api.nvim_buf_set_lines(buf, row + 1, row + 1, false, blanks)

  pending[buf] = pending[buf] or {}
  for index = 1, count do
    local id = vim.api.nvim_buf_set_extmark(buf, namespace, row + index, 0, {})
    pending[buf][id] = indent
  end

  vim.api.nvim_win_set_cursor(0, { row + 1 + count, 0 })
end

vim.api.nvim_create_autocmd('InsertEnter', {
  group = group,
  desc = 'Appliquer l’indentation mémorisée sur une ligne vide créée par <CR>',
  callback = function(args)
    local buf = args.buf
    local row = vim.api.nvim_win_get_cursor(0)[1] - 1
    local id, indent = pending_at(buf, row)
    if not id then
      return
    end

    -- Repère consommé : un passage en insertion suffit
    vim.api.nvim_buf_del_extmark(buf, namespace, id)
    pending[buf][id] = nil

    if indent ~= '' and vim.api.nvim_get_current_line() == '' then
      vim.api.nvim_set_current_line(indent)
      vim.api.nvim_win_set_cursor(0, { row + 1, #indent })
      applied = { buf = buf, indent = indent }
    end
  end,
})

vim.api.nvim_create_autocmd('InsertLeave', {
  group = group,
  desc = 'Retirer l’indentation mémorisée si rien n’a été tapé',
  callback = function(args)
    local info = applied
    applied = nil
    if info and info.buf == args.buf and vim.api.nvim_get_current_line() == info.indent then
      vim.api.nvim_set_current_line('')
    end
  end,
})

vim.api.nvim_create_autocmd('BufWipeout', {
  group = group,
  desc = 'Oublier les lignes mémorisées d’un buffer supprimé',
  callback = function(args)
    pending[args.buf] = nil
  end,
})

return M
