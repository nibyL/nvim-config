-- ============================================================================
-- TABLINE NATIVE (onglets = buffers listés, style éditeur classique)
-- ============================================================================
-- Aucun plugin : rendue par `require('tools.tabline').render()` via `%!v:lua`.
--   - un onglet par buffer listé (même ordre que H / L : :bnext / :bprevious) ;
--   - numéro d'onglet (Ctrl/Alt+1 … 9), marqueur ● si modifié ;
--   - noms identiques → « dossier/nom » ;
--   - trop d'onglets : fenêtre glissante autour du buffer courant (‹ … ›) ;
--   - indicateur « TAB 2/3 » si vous utilisez les onglets natifs (:tabnew, gt) ;
--   - clic gauche : sélectionne l'onglet ; clic molette : le ferme ;
--   - Ctrl/Alt+0 : dernier onglet ; `:Tab 12` : n'importe quel numéro ;
--   - close_all() : ferme tous les onglets (Ctrl+Shift+Z / Alt+Shift+Q).
-- Les fonctions `labels`, `item_width` et `window` sont pures (testables).
-- ============================================================================

-- luacheck: globals UserTabline

local M = {}

--- Largeur réservée à chaque flèche de défilement (« ‹ » ou « › » + espace).
local ARROW_WIDTH = 2

vim.o.showtabline = 2

-- ============================================================================
-- COULEURS (mêmes teintes que la statusline, réappliquées après chaque thème)
-- ============================================================================

local function apply_tabline_colors()
  local set = vim.api.nvim_set_hl
  set(0, 'UserTabFill', { fg = '#6c7086', bg = '#11111b' })
  set(0, 'UserTab', { fg = '#6c7086', bg = '#181825' })
  set(0, 'UserTabSel', { fg = '#cdd6f4', bg = '#313244', bold = true })
  set(0, 'UserTabMod', { fg = '#f9e2af', bg = '#181825', bold = true })
  set(0, 'UserTabModSel', { fg = '#f9e2af', bg = '#313244', bold = true })
  set(0, 'UserTabPage', { fg = '#11111b', bg = '#cba6f7', bold = true })
end

apply_tabline_colors()

vim.api.nvim_create_autocmd('ColorScheme', {
  group = vim.api.nvim_create_augroup('UserTabline', { clear = true }),
  desc = 'Réappliquer les couleurs de la tabline après un changement de thème',
  callback = apply_tabline_colors,
})

-- ============================================================================
-- FONCTIONS PURES
-- ============================================================================

--- Texte de chaque onglet. Deux fichiers de même nom sont distingués par
--- leur dossier parent (« models/user.lua » / « views/user.lua »).
--- @param entries { name: string, buftype: string }[]
--- @return string[]
function M.labels(entries)
  local tails, counts = {}, {}
  for index, entry in ipairs(entries) do
    local tail
    if entry.buftype == 'terminal' then
      tail = 'terminal'
    elseif entry.name == '' then
      tail = '[No Name]'
    else
      tail = entry.name:match('([^/\\]+)$') or entry.name
    end
    tails[index] = tail
    counts[tail] = (counts[tail] or 0) + 1
  end

  local texts = {}
  for index, entry in ipairs(entries) do
    local text = tails[index]
    if counts[text] > 1 and entry.name ~= '' and entry.buftype ~= 'terminal' then
      local parent = entry.name:match('([^/\\]+)[/\\][^/\\]+$')
      if parent then
        text = parent .. '/' .. text
      end
    end
    texts[index] = text
  end
  return texts
end

--- Largeur (colonnes) d'un onglet : « ␠N␠texte[␠●]␠ ».
--- @param index integer
--- @param text string
--- @param modified boolean
--- @param width_fn? fun(s: string): integer
--- @return integer
function M.item_width(index, text, modified, width_fn)
  width_fn = width_fn or vim.fn.strdisplaywidth
  local width = 1 + #tostring(index) + 1 + width_fn(text) + 1
  if modified then
    width = width + 2
  end
  return width
end

--- Intervalle d'onglets à afficher : tout si ça tient, sinon une fenêtre
--- autour de l'onglet courant (en réservant la place des flèches).
--- @param widths integer[]
--- @param current integer  index de l'onglet à garder visible
--- @param columns integer  largeur disponible
--- @return integer first
--- @return integer last
function M.window(widths, current, columns)
  local count = #widths
  if count == 0 then
    return 1, 0
  end
  current = math.min(math.max(current, 1), count)

  local total = 0
  for _, width in ipairs(widths) do
    total = total + width
  end
  if total <= columns then
    return 1, count
  end

  local available = columns - 2 * ARROW_WIDTH
  local first, last, used = current, current, widths[current]
  local grew = true
  while grew do
    grew = false
    if last < count and used + widths[last + 1] <= available then
      last = last + 1
      used = used + widths[last]
      grew = true
    end
    if first > 1 and used + widths[first - 1] <= available then
      first = first - 1
      used = used + widths[first]
      grew = true
    end
  end
  return first, last
end

-- ============================================================================
-- RENDU
-- ============================================================================

local function listed_entries()
  local entries = {}
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    table.insert(entries, {
      bufnr = info.bufnr,
      name = info.name,
      buftype = vim.bo[info.bufnr].buftype,
      modified = info.changed == 1,
    })
  end
  return entries
end

--- '%' est spécial dans une tabline : on l'échappe.
local function escape(text)
  return (text:gsub('%%', '%%%%'))
end

--- Indicateur des onglets natifs de Neovim (vide s'il n'y en a qu'un).
local function page_indicator()
  local total = vim.fn.tabpagenr('$')
  if total <= 1 then
    return '', 0
  end
  local text = (' TAB %d/%d '):format(vim.fn.tabpagenr(), total)
  return '%#UserTabPage#' .. text, #text
end

--- Dernier buffer listé affiché : garde la fenêtre en place quand le buffer
--- courant n'est pas un onglet (aide, picker, terminal Snacks…).
local last_active

local function render_tabline()
  local entries = listed_entries()
  local current = vim.api.nvim_get_current_buf()

  local current_index
  for index, entry in ipairs(entries) do
    if entry.bufnr == current then
      current_index = index
      last_active = current
    end
  end
  local active_index = current_index or 1
  if not current_index then
    for index, entry in ipairs(entries) do
      if entry.bufnr == last_active then
        active_index = index
      end
    end
  end

  local texts = M.labels(entries)
  local widths = {}
  for index, entry in ipairs(entries) do
    widths[index] = M.item_width(index, texts[index], entry.modified)
  end

  local indicator, indicator_width = page_indicator()
  local first, last = M.window(widths, active_index, vim.o.columns - indicator_width)

  local parts = {}
  if first > 1 then
    table.insert(parts, '%#UserTabFill#‹ ')
  end
  for index = first, last do
    local selected = index == current_index
    local base = selected and 'UserTabSel' or 'UserTab'
    -- %N@fonction@ … %X : région cliquable ; N = numéro de buffer
    table.insert(parts, ('%%%d@v:lua.UserTabline.click@'):format(entries[index].bufnr))
    table.insert(parts, '%#' .. base .. '# ' .. index .. ' ' .. escape(texts[index]))
    if entries[index].modified then
      table.insert(parts, '%#' .. (selected and 'UserTabModSel' or 'UserTabMod') .. '# ●')
    end
    table.insert(parts, '%#' .. base .. '# %X')
  end
  if last < #entries then
    table.insert(parts, '%#UserTabFill# ›')
  end

  table.insert(parts, '%#UserTabFill#%=')
  table.insert(parts, indicator)
  return table.concat(parts)
end

--- Point d'entrée appelé par l'option 'tabline'.
--- Une erreur de rendu désactiverait la tabline : on l'attrape.
--- @return string
function M.render()
  local ok, result = pcall(render_tabline)
  if ok then
    return result
  end
  return '%#UserTabFill# tabline : ' .. tostring(result):gsub('%%', '%%%%')
end

-- ============================================================================
-- NAVIGATION
-- ============================================================================

--- Les onglets s'ouvrent dans une fenêtre d'édition : si le focus est dans
--- l'explorateur, un picker ou un terminal, on n'y charge pas le fichier.
local function focus_editor_window()
  if vim.bo.buftype == '' then
    return
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype == '' and vim.api.nvim_win_get_config(win).relative == '' then
      vim.api.nvim_set_current_win(win)
      return
    end
  end
end

local function show(bufnr)
  focus_editor_window()
  vim.api.nvim_set_current_buf(bufnr)
end

--- Aller à l'onglet numéro `index` (celui affiché dans la tabline).
--- @param index integer
function M.goto_index(index)
  local entry = listed_entries()[index]
  if entry then
    show(entry.bufnr)
  end
end

--- Aller au dernier onglet (utile au-delà de 9 onglets).
function M.goto_last()
  local entries = listed_entries()
  local entry = entries[#entries]
  if entry then
    show(entry.bufnr)
  end
end

--- Fermer tous les onglets (buffers listés ; les terminaux sont conservés).
--- Propose d'enregistrer les fichiers modifiés.
function M.close_all()
  local entries = listed_entries()

  local modified = {}
  for _, entry in ipairs(entries) do
    if entry.modified and entry.buftype ~= 'terminal' then
      local name = entry.name ~= '' and vim.fn.fnamemodify(entry.name, ':t') or '[No Name]'
      table.insert(modified, name)
    end
  end

  if #modified > 0 then
    local list = table.concat(modified, '\n')
    local message = ('%d fichier(s) modifié(s) :\n%s'):format(#modified, list)
    local choices = '&Enregistrer tout\n&Ignorer les modifications\n&Annuler'
    local choice = vim.fn.confirm(message, choices, 3)
    if choice == 1 then
      vim.cmd('silent! wall')
    elseif choice ~= 2 then
      return
    end
  end

  focus_editor_window()
  vim.cmd('enew!')
  local keep = vim.api.nvim_get_current_buf()
  for _, entry in ipairs(entries) do
    if entry.bufnr ~= keep and entry.buftype ~= 'terminal' then
      pcall(vim.api.nvim_buf_delete, entry.bufnr, { force = true })
    end
  end
end

-- ============================================================================
-- SOURIS
-- ============================================================================

--- Gestionnaire de clics : clic gauche = sélectionner, clic molette = fermer
--- (avec confirmation si le fichier est modifié).
--- @param bufnr integer
--- @param button string  'l', 'm' ou 'r'
function M.click(bufnr, _, button)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  if button == 'l' then
    show(bufnr)
  elseif button == 'm' then
    pcall(vim.cmd, 'confirm bdelete ' .. bufnr)
  end
end

-- Neovim appelle le gestionnaire par son NOM : il doit être global.
UserTabline = { click = M.click }

vim.api.nvim_create_user_command('Tab', function(opts)
  M.goto_index(tonumber(opts.args))
end, { nargs = 1, desc = 'Aller à l’onglet N (ex. :Tab 12)' })

vim.o.tabline = "%!v:lua.require'tools.tabline'.render()"

return M
