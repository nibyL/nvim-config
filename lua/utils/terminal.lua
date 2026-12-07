-- ============================================================================
-- TERMINAL : touche <Esc>
-- ============================================================================
-- Dans un terminal, <Esc> ramène dans la fenêtre de CODE, en mode Normal
-- (`vim.g.terminal_esc_target = 'terminal'` : reste dans le mode Normal du
-- terminal à la place). <C-\><C-n> entre toujours dans le mode Normal du
-- terminal (défilement, copie de la sortie).
--
-- Exception : les applications plein écran (lazygit, fzf, un autre Neovim…)
-- utilisent <Esc> pour elles-mêmes ; on le leur laisse passer tel quel.
-- La détection ne porte que sur les terminaux ouverts par Snacks (qui
-- enregistre la commande lancée dans `vim.b.snacks_terminal`).
-- ============================================================================

local M = {}

local FULLSCREEN_APPS = {
  'lazygit',
  'lazydocker',
  'fzf',
  'nvim',
  'vim',
  'htop',
  'btop',
  'yazi',
  'less',
}

local TO_NORMAL = '<C-\\><C-n>'
local TO_CODE = TO_NORMAL .. '<Cmd>lua require("utils.terminal").focus_code()<CR>'

--- Commande lancée par Snacks dans ce terminal, en minuscules ('' si inconnue).
local function snacks_command(buf)
  local info = vim.b[buf].snacks_terminal
  local cmd = type(info) == 'table' and info.cmd or nil
  if type(cmd) == 'table' then
    cmd = table.concat(cmd, ' ')
  end
  return type(cmd) == 'string' and cmd:lower() or ''
end

--- Ce terminal exécute-t-il une application plein écran ?
--- @param buf integer
--- @return boolean
function M.runs_fullscreen_app(buf)
  local cmd = snacks_command(buf)
  for _, name in ipairs(FULLSCREEN_APPS) do
    if cmd:find('%f[%w]' .. name .. '%f[%W]') then
      return true
    end
  end
  return false
end

--- Touches à émettre quand <Esc> est pressé dans ce terminal.
--- @param buf integer
--- @return string
function M.esc_keys(buf)
  if M.runs_fullscreen_app(buf) then
    return '<Esc>'
  end
  if vim.g.terminal_esc_target == 'terminal' then
    return TO_NORMAL
  end
  return TO_CODE
end

--- Fenêtre d'édition : un vrai fichier, dans une fenêtre non flottante.
local function is_editor_window(win)
  if vim.api.nvim_win_get_config(win).relative ~= '' then
    return false
  end
  return vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ''
end

--- Retourne dans la fenêtre de code : la précédente si c'est un vrai fichier,
--- sinon la première fenêtre d'édition trouvée.
function M.focus_code()
  local previous = vim.fn.winnr('#')
  if previous > 0 then
    local win = vim.fn.win_getid(previous)
    if win ~= 0 and is_editor_window(win) then
      vim.api.nvim_set_current_win(win)
      return
    end
  end

  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if is_editor_window(win) then
      vim.api.nvim_set_current_win(win)
      return
    end
  end
end

-- Touche « terminal » : focus_or_toggle()
--- Options Snacks du terminal bas : en bas, 40 % de la hauteur.
--- ⚠ `position` et `height` doivent être DANS `win` : passés à la racine, Snacks
--- les ignore et ouvre le terminal en fenêtre flottante.
M.WIN_OPTS = { win = { position = 'bottom', height = 0.4 } }

--- Fenêtre visible (onglet courant) d'un terminal shell, ou nil.
--- Les applications plein écran (lazygit…) ne comptent pas.
--- @return integer|nil
function M.find_shell_window()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype == 'terminal' and not M.runs_fullscreen_app(buf) then
      return win
    end
  end
  return nil
end

--- Que doit faire la touche « terminal » ? (fonction pure, testable)
--- Un compteur (`2<A-t>`) désigne un terminal numéroté : comportement Snacks inchangé.
--- @param shell_win integer|nil  fenêtre d'un terminal shell visible
--- @param current_win integer    fenêtre active
--- @param count integer          compteur saisi avant la touche (0 = aucun)
--- @return 'focus'|'toggle'
function M.toggle_action(shell_win, current_win, count)
  if count == 0 and shell_win ~= nil and shell_win ~= current_win then
    return 'focus'
  end
  return 'toggle'
end

--- Touche « terminal » : y entrer s'il est visible ailleurs, sinon le basculer.
function M.focus_or_toggle()
  local shell_win = M.find_shell_window()
  local action = M.toggle_action(shell_win, vim.api.nvim_get_current_win(), vim.v.count)

  if action == 'focus' then
    vim.api.nvim_set_current_win(shell_win)
    vim.cmd('startinsert')
    return
  end
  require('snacks').terminal.toggle(vim.o.shell, M.WIN_OPTS)
end

--- Impose <Esc> dans CHAQUE terminal, à chaque entrée en mode terminal.
--- Snacks pose ses propres mappings locaux au buffer (double <Esc>) : un mapping
--- défini ici, après eux, sur le même buffer, les remplace de façon certaine.
function M.setup()
  vim.api.nvim_create_autocmd('TermEnter', {
    group = vim.api.nvim_create_augroup('UserTerminalEsc', { clear = true }),
    desc = 'Esc → fenêtre de code en mode Normal',
    callback = function(args)
      local buf = args.buf
      vim.keymap.set('t', '<Esc>', function()
        return M.esc_keys(buf)
      end, { buffer = buf, expr = true, desc = 'Quitter le terminal vers le code (Esc)' })
    end,
  })
end

return M
