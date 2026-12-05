-- ============================================================================
-- RACCOURCIS GÉNÉRAUX
-- ============================================================================
-- Ce fichier ne contient que des mappings. La logique vit dans :
--   utils.pickers (recherches), utils.theme (thèmes), utils.directory_history.
--
-- ⚠ Aucun mapping <leader> en mode terminal ('t') : <Space> est la touche
--   leader, et un mapping `<Space>…` en mode terminal retarde CHAQUE espace
--   tapé dans le shell de 'timeoutlen'. On utilise des <A-…> à la place.
-- ============================================================================

local map = vim.keymap.set

-- ============================================================================
-- TERMINAL
-- ============================================================================

local function toggle_terminal()
  -- `vim.o.shell` est configuré par utils.env (pwsh sous Windows, $SHELL ailleurs)
  require('snacks').terminal.toggle(vim.o.shell, {
    win = {
      position = 'bottom', -- Place le terminal en bas comme VS Code
      height = 0.4, -- Prend 40% de la hauteur de l'écran
    },
  })
end

map('n', '<leader>tt', toggle_terminal, { desc = 'Ouvrir/Masquer le terminal (bas)' })
map({ 'n', 't' }, '<A-t>', toggle_terminal, { desc = 'Ouvrir/Masquer le terminal (bas)' })

-- ============================================================================
-- NAVIGATION ENTRE LES FENÊTRES
-- ============================================================================

for _, dir in ipairs({ 'h', 'j', 'k', 'l' }) do
  -- Mode Normal
  map('n', '<A-' .. dir .. '>', '<C-w>' .. dir, { desc = 'Fenêtre ' .. dir })

  -- Mode Insertion
  map('i', '<A-' .. dir .. '>', '<C-o><C-w>' .. dir, { desc = 'Fenêtre ' .. dir })

  -- Mode Terminal
  map('t', '<A-' .. dir .. '>', '<C-\\><C-n><C-w>' .. dir, { desc = 'Fenêtre ' .. dir })
end

-- ============================================================================
-- THÈME
-- ============================================================================

map('n', '<leader>th', function()
  require('utils.theme').pick()
end, { desc = 'Sélecteur de thème' })

-- ============================================================================
-- ÉDITION
-- ============================================================================

-- Ctrl+A : sélectionner tout le fichier
map('n', '<C-a>', 'ggVG', { desc = 'Sélectionner tout le fichier' })
map('i', '<C-a>', '<Esc>ggVG', { desc = 'Sélectionner tout le fichier' })
map({ 'x', 's' }, '<C-a>', '<Esc>ggVG', { desc = 'Sélectionner tout le fichier' })

-- Commentaires (natif Neovim 0.10+)
map('n', '<leader>/', 'gcc', { remap = true, desc = 'Commenter la ligne' })
map('v', '<leader>/', 'gc', { remap = true, desc = 'Commenter la sélection' })

-- Formatage via LSP (message clair s'il n'y a aucun serveur compatible)
map('n', '<leader>fm', function()
  local clients = vim.lsp.get_clients({ bufnr = 0, method = 'textDocument/formatting' })
  if #clients == 0 then
    vim.notify('Aucun serveur LSP ne sait formater ce buffer', vim.log.levels.WARN)
    return
  end
  vim.lsp.buf.format({ async = true })
end, { desc = 'Formater le code' })

-- ============================================================================
-- FICHIERS, DOSSIERS, RECHERCHE
-- ============================================================================

map('n', '<leader>fd', function()
  require('utils.directory_history').pick()
end, { desc = 'Historique des dossiers visités' })

map('n', '<leader>ff', function()
  require('utils.pickers').project_files()
end, { desc = 'Fichiers (Dossier + Historique)' })

map('n', '<leader>sg', function()
  require('utils.pickers').grep()
end, { desc = 'Chercher du texte dans le projet' })

map('n', '<leader>fb', function()
  require('utils.pickers').buffers()
end, { desc = 'Changer de buffer ouvert' })

map('n', '<leader>e', function()
  require('utils.pickers').explorer_toggle()
end, { desc = 'Explorateur de fichiers (toggle)' })

map('n', '<leader>fR', function()
  require('utils.pickers').disk_files()
end, { desc = 'Recherche fichiers (disques)' })

map('n', '<leader>fD', function()
  require('utils.pickers').disk_dirs()
end, { desc = 'Changer dossier (tous disques)' })

-- Navigation entre buffers (une seule main). Remplace H/L natifs
-- (haut/bas de l'écran) : utiliser `<count>H` / `<count>L`… n'est plus possible.
map('n', 'L', '<cmd>bnext<CR>', { desc = 'Buffer suivant' })
map('n', 'H', '<cmd>bprevious<CR>', { desc = 'Buffer précédent' })

-- Aller directement à l'onglet N (numéro affiché dans la tabline)
-- Onglets (tabline) : Ctrl+N si le terminal le transmet, Alt+N en secours
for index = 1, 9 do
  local function goto_tab()
    require('tools.tabline').goto_index(index)
  end
  map('n', '<C-' .. index .. '>', goto_tab, { desc = 'Aller à l’onglet ' .. index })
  map('n', '<A-' .. index .. '>', goto_tab, { desc = 'Aller à l’onglet ' .. index })
end

local function goto_last_tab()
  require('tools.tabline').goto_last()
end
map('n', '<C-0>', goto_last_tab, { desc = 'Aller au dernier onglet' })
map('n', '<A-0>', goto_last_tab, { desc = 'Aller au dernier onglet' })

-- Tout fermer : Ctrl+Shift+Z (terminaux compatibles), Alt+Shift+Q en secours
local function close_all_tabs()
  require('tools.tabline').close_all()
end
map('n', '<C-S-z>', close_all_tabs, { desc = 'Fermer tous les onglets' })
map('n', '<A-Q>', close_all_tabs, { desc = 'Fermer tous les onglets' })

-- ============================================================================
-- FERMETURE PROPRE (buffer, fenêtre ou terminal)
-- ============================================================================

local function close_current()
  local buf = vim.api.nvim_get_current_buf()

  -- Sortir du mode terminal si nécessaire
  if vim.api.nvim_get_mode().mode == 't' then
    vim.cmd('stopinsert')
  end

  -- Buffer terminal : envoyer `exit` et LAISSER NEOVIM nettoyer
  if vim.bo[buf].buftype == 'terminal' then
    local job_id = vim.b[buf].terminal_job_id
    if job_id then
      vim.api.nvim_chan_send(job_id, 'exit\r')
    end
    -- Ne PAS forcer la fermeture : Neovim fermera le buffer
    -- automatiquement quand le shell quittera (TermClose)
    return
  end

  -- Buffer normal : fermer proprement
  if #vim.api.nvim_tabpage_list_wins(0) > 1 then
    vim.cmd('close')
  else
    vim.cmd('bd')
  end
end

map('n', '<leader>q', close_current, { desc = 'Fermer le buffer ou le terminal proprement' })
map('t', '<A-q>', close_current, { desc = 'Fermer le terminal proprement' })

-- ============================================================================
-- LAZYGIT (Interface Git visuelle)
-- ============================================================================

map('n', '<leader>lg', function()
  require('snacks').lazygit()
end, { desc = 'Ouvrir Lazygit' })
