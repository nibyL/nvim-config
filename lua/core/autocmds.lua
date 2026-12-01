-- ============================================================================
-- AUTOCOMMANDES GÉNÉRALES
-- ============================================================================

local group = vim.api.nvim_create_augroup('UserAutocmds', { clear = true })

-- ============================================================================
-- SURLIGNAGE APRÈS UN YANK
-- ============================================================================

vim.api.nvim_create_autocmd('TextYankPost', {
  group = group,
  desc = 'Surligner temporairement le texte copié',
  callback = function()
    vim.hl.on_yank()
  end,
})

-- ============================================================================
-- DÉTECTION DU FILETYPE POUR LES NOUVEAUX FICHIERS
-- ============================================================================

vim.api.nvim_create_autocmd('BufEnter', {
  group = group,
  desc = 'Détecter le filetype des nouveaux fichiers',
  callback = function(args)
    -- Ignore les buffers spéciaux (terminal, picker, quickfix, ...)
    if not vim.bo[args.buf].modifiable or vim.bo[args.buf].buftype ~= '' then
      return
    end

    -- On force la détection si le filetype est vide OU s'il est 'conf' (souvent par défaut sur Windows)
    local current_ft = vim.bo[args.buf].filetype
    if current_ft == '' or current_ft == 'conf' then
      -- On tente de détecter par le nom/extension du fichier
      local ft =
        vim.filetype.match({ buf = args.buf, filename = vim.api.nvim_buf_get_name(args.buf) })
      if ft then
        vim.bo[args.buf].filetype = ft
      end
    end
  end,
})

-- ============================================================================
-- FICHIERS MODIFIÉS À L'EXTÉRIEUR
-- ============================================================================
-- Avec l'autosave, un fichier modifié par un autre programme (git, formateur,
-- autre éditeur) doit être rechargé dès que Neovim reprend le focus.

vim.api.nvim_create_autocmd({ 'FocusGained', 'TermClose', 'TermLeave' }, {
  group = group,
  desc = 'Recharger les fichiers modifiés à l’extérieur',
  callback = function()
    if vim.o.buftype ~= 'nofile' then
      vim.cmd('silent! checktime')
    end
  end,
})

-- ============================================================================
-- REDIMENSIONNEMENT DE LA FENÊTRE
-- ============================================================================

vim.api.nvim_create_autocmd('VimResized', {
  group = group,
  desc = 'Rééquilibrer les splits après redimensionnement du terminal',
  callback = function()
    local current = vim.fn.tabpagenr()
    vim.cmd('tabdo wincmd =')
    vim.cmd('tabnext ' .. current)
  end,
})
