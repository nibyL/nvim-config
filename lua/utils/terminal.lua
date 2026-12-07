-- ============================================================================
-- TERMINAL : touche <Esc>
-- ============================================================================
-- Dans un terminal, <Esc> doit ramener en mode Normal. Exception : les
-- applications plein écran (lazygit, fzf, un autre Neovim…) utilisent <Esc>
-- pour elles-mêmes ; on le leur laisse passer tel quel.
--
-- La détection ne porte que sur les terminaux ouverts par Snacks (qui
-- enregistre la commande lancée dans `vim.b.snacks_terminal`). Pour une
-- application lancée à la main DANS le shell, utiliser <C-\><C-n> ou Alt+h/j/k/l.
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
  return '<C-\\><C-n>'
end


--- Impose <Esc> dans CHAQUE terminal, à chaque entrée en mode terminal.
--- Snacks pose ses propres mappings locaux au buffer (double <Esc>) : un mapping
--- défini ici, après eux, sur le même buffer, les remplace de façon certaine.
function M.setup()
  vim.api.nvim_create_autocmd('TermEnter', {
    group = vim.api.nvim_create_augroup('UserTerminalEsc', { clear = true }),
    desc = 'Esc → mode Normal dans les terminaux',
    callback = function(args)
      local buf = args.buf
      vim.keymap.set('t', '<Esc>', function()
        return M.esc_keys(buf)
      end, { buffer = buf, expr = true, desc = 'Quitter le mode terminal (Esc)' })
    end,
  })
end
return M
