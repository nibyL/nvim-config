-- ============================================================================
-- STATUSLINE NATIVE
-- ============================================================================
-- Rendue par `require('core.statusline').render()` via `%!v:lua...`.
-- (Une fonction Lua est appelée à chaque redraw : elle reste volontairement
-- légère — diagnostics mis en cache, aucune requête LSP.)
-- ============================================================================

local M = {}

vim.opt.laststatus = 3

-- ============================================================================
-- COULEURS (Encapsulées pour éviter l'écrasement par le thème)
-- ============================================================================

local function apply_statusline_colors()
  vim.api.nvim_set_hl(0, 'StatusLine', {
    fg = '#cdd6f4',
    bg = '#1e1e2e',
  })

  vim.api.nvim_set_hl(0, 'StatusLineNC', {
    fg = '#6c7086',
    bg = '#181825',
  })

  vim.api.nvim_set_hl(0, 'StatusModeNormal', {
    fg = '#11111b',
    bg = '#a6e3a1',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusModeInsert', {
    fg = '#11111b',
    bg = '#89b4fa',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusModeVisual', {
    fg = '#11111b',
    bg = '#cba6f7',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusModeCommand', {
    fg = '#11111b',
    bg = '#f9e2af',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusModeReplace', {
    fg = '#11111b',
    bg = '#f38ba8',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusModeTerminal', {
    fg = '#11111b',
    bg = '#94e2d5',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusFile', {
    fg = '#cdd6f4',
    bg = '#313244',
  })

  vim.api.nvim_set_hl(0, 'StatusModified', {
    fg = '#f9e2af',
    bg = '#313244',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusDiagnosticError', {
    fg = '#f38ba8',
    bg = '#1e1e2e',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusDiagnosticWarn', {
    fg = '#f9e2af',
    bg = '#1e1e2e',
    bold = true,
  })

  vim.api.nvim_set_hl(0, 'StatusInfo', {
    fg = '#bac2de',
    bg = '#1e1e2e',
  })
end

local group = vim.api.nvim_create_augroup('UserStatusline', { clear = true })

-- 1. Appliquer les couleurs immédiatement au chargement
apply_statusline_colors()

-- 2. Réappliquer les couleurs à chaque fois qu'un thème est chargé
--    (sinon le thème écrase les groupes de la statusline).
vim.api.nvim_create_autocmd('ColorScheme', {
  group = group,
  desc = 'Réappliquer les couleurs de la statusline après un changement de thème',
  callback = apply_statusline_colors,
})

-- ============================================================================
-- MODE
-- ============================================================================

-- Clé = PREMIER caractère de nvim_get_mode().mode. Les modes composés
-- (« ic »/« ix » complétion en insertion, « niI », « Rv », « cv », ...)
-- retombent ainsi sur leur mode de base au lieu d'afficher NORMAL par erreur.
local MODES = {
  n = { ' NORMAL ', 'StatusModeNormal' },
  i = { ' INSERT ', 'StatusModeInsert' },
  v = { ' VISUAL ', 'StatusModeVisual' },
  V = { ' V-LINE ', 'StatusModeVisual' },
  ['\22'] = { ' V-BLOCK ', 'StatusModeVisual' },
  s = { ' SELECT ', 'StatusModeVisual' },
  S = { ' S-LINE ', 'StatusModeVisual' },
  ['\19'] = { ' S-BLOCK ', 'StatusModeVisual' },
  c = { ' COMMAND ', 'StatusModeCommand' },
  R = { ' REPLACE ', 'StatusModeReplace' },
  t = { ' TERMINAL ', 'StatusModeTerminal' },
  ['!'] = { ' SHELL ', 'StatusModeTerminal' },
}

--- Libellé et groupe de surbrillance d'un mode Neovim.
--- @param mode string  valeur de vim.api.nvim_get_mode().mode
--- @return string label
--- @return string highlight
function M.mode_label(mode)
  -- Mode normal du terminal (Esc dans un terminal) : « nt »
  if mode == 'nt' then
    return ' T-NORMAL ', 'StatusModeTerminal'
  end
  local entry = MODES[mode:sub(1, 1)] or MODES.n
  return entry[1], entry[2]
end

local function status_mode()
  local label, hl = M.mode_label(vim.api.nvim_get_mode().mode)
  return '%#' .. hl .. '#' .. label .. '%*'
end

-- ============================================================================
-- DIAGNOSTICS (Cachés pour éviter le recalcul à chaque redraw)
-- ============================================================================

-- Cache par buffer
local diag_cache = {}

vim.api.nvim_create_autocmd('DiagnosticChanged', {
  group = group,
  callback = function(args)
    local buf = args.buf
    local counts = vim.diagnostic.count(buf)
    diag_cache[buf] = {
      errors = counts[vim.diagnostic.severity.ERROR] or 0,
      warnings = counts[vim.diagnostic.severity.WARN] or 0,
    }
  end,
})

vim.api.nvim_create_autocmd({ 'BufDelete', 'BufWipeout' }, {
  group = group,
  callback = function(args)
    diag_cache[args.buf] = nil
  end,
})

local function status_diagnostics()
  local buf = vim.api.nvim_get_current_buf()
  local cached = diag_cache[buf]

  if not cached then
    -- Fallback : si le cache n'est pas encore initialisé, on calcule à la volée
    local counts = vim.diagnostic.count(buf)
    cached = {
      errors = counts[vim.diagnostic.severity.ERROR] or 0,
      warnings = counts[vim.diagnostic.severity.WARN] or 0,
    }
  end

  local result = ''

  if cached.errors > 0 then
    result = result .. '%#StatusDiagnosticError# E:' .. cached.errors .. '%*'
  end

  if cached.warnings > 0 then
    result = result .. '%#StatusDiagnosticWarn# W:' .. cached.warnings .. '%*'
  end

  return result
end

-- ============================================================================
-- FICHIER
-- ============================================================================

local function status_filename()
  local filename = vim.fn.expand('%:t')

  if vim.bo.buftype == 'terminal' then
    filename = 'terminal'
  elseif filename == '' then
    filename = '[No Name]'
  end

  -- '%' est un caractère spécial dans une statusline : on l'échappe
  filename = filename:gsub('%%', '%%%%')

  local result = '%#StatusFile#' .. ' ' .. filename .. ' '

  if vim.bo.modified then
    result = result .. '%#StatusModified#' .. '[+]' .. '%*'
  end

  if vim.bo.readonly then
    result = result .. ' RO'
  end

  return result .. '%*'
end

-- ============================================================================
-- ENCODAGE
-- ============================================================================

local function status_encoding()
  local encoding = vim.bo.fileencoding

  if encoding == '' then
    encoding = vim.o.encoding
  end

  return encoding
end

-- ============================================================================
-- STATUSLINE
-- ============================================================================

local function render_statusline()
  return table.concat({
    status_mode(),
    status_filename(),

    '%=',

    status_diagnostics(),

    '%#StatusInfo#',
    ' ',
    vim.bo.filetype ~= '' and vim.bo.filetype or 'text',
    ' │ ',
    status_encoding(),
    ' [',
    vim.bo.fileformat,
    '] ',
    '%l:%c',
    ' │ ',
    '%p%% ',
    '%*',
  })
end

--- Point d'entrée appelé par l'option 'statusline'.
--- Une erreur de rendu désactiverait la statusline : on l'attrape.
--- @return string
function M.render()
  local ok, result = pcall(render_statusline)
  if ok then
    return result
  end
  return ' statusline : ' .. tostring(result):gsub('%%', '%%%%')
end

vim.opt.statusline = "%!v:lua.require'core.statusline'.render()"

return M
