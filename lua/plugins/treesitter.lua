-- ============================================================================
-- TREESITTER (API moderne - branche main)
-- ============================================================================

-- NOTE IMPORTANTE :
-- La branche main de nvim-treesitter n'a plus 'ensure_installed'.
-- L'installation des parsers se fait manuellement, par exemple :
--   :TSInstall c cpp lua rust javascript typescript html css json markdown
-- (voir la documentation du plugin pour les options de la commande).

local group = vim.api.nvim_create_augroup('UserTreesitter', { clear = true })

-- ============================================================================
-- ACTIVATION DU PARSING
-- ============================================================================

-- Démarre le parsing Treesitter pour le buffer actuel (silencieux s'il n'y a
-- pas de parser installé pour ce filetype).
vim.api.nvim_create_autocmd('FileType', {
  group = group,
  desc = 'Démarrer Treesitter si un parser est disponible',
  callback = function()
    pcall(vim.treesitter.start)
  end,
})

-- ============================================================================
-- FOLDING
-- ============================================================================

vim.opt.foldenable = false

vim.api.nvim_create_autocmd('FileType', {
  group = group,
  desc = 'Activer le folding Treesitter uniquement si un parser est dispo',
  callback = function(args)
    -- Buffers spéciaux (terminal, picker, ...) : on ne touche à rien
    if vim.bo[args.buf].buftype ~= '' then
      return
    end

    -- pcall(vim.treesitter.get_parser, buf) réussit si un parser existe
    local ok, _ = pcall(vim.treesitter.get_parser, args.buf)
    if ok then
      vim.opt_local.foldmethod = 'expr'
      vim.opt_local.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
    else
      vim.opt_local.foldmethod = 'manual'
    end
  end,
})

-- ============================================================================
-- INDENTATION
-- ============================================================================
-- Expérimental dans nvim-treesitter ; laissé désactivé volontairement :
-- vim.opt.indentexpr = 'v:lua.vim.treesitter.indent()'
