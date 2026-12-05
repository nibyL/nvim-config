-- ============================================================================
-- TABLINE NATIVE (onglets = buffers listés, style éditeur classique)
-- ============================================================================
-- Aucun plugin : rendue par `require('core.tabline').render()` via `%!v:lua`.
--   - un onglet par buffer listé (même ordre que H / L : :bnext / :bprevious) ;
--   - numéro d'onglet (Alt+1 … Alt+9), marqueur ● si modifié ;
--   - noms identiques → « dossier/nom » ;
--   - trop d'onglets : fenêtre glissante autour du buffer courant (‹ … ›) ;
--   - si vous utilisez aussi les onglets natifs de Neovim (:tabnew, gt), un
--     indicateur « TAB 2/3 » apparaît à droite.
-- Les fonctions `labels`, `item_width` et `window` sont pures (testables).
-- ============================================================================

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
    table.insert(parts, '%#' .. base .. '# ' .. index .. ' ' .. escape(texts[index]))
    if entries[index].modified then
      table.insert(parts, '%#' .. (selected and 'UserTabModSel' or 'UserTabMod') .. '# ●')
    end
    table.insert(parts, '%#' .. base .. '# ')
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

--- Aller à l'onglet numéro `index` (celui affiché dans la tabline).
--- @param index integer
function M.goto_index(index)
  local entry = listed_entries()[index]
  if entry then
    vim.api.nvim_set_current_buf(entry.bufnr)
  end
end

vim.o.tabline = "%!v:lua.require'core.tabline'.render()"

return M
