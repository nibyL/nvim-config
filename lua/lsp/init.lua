-- ============================================================================
-- LSP — point d'entrée
-- ============================================================================
-- blink.cmp est chargé immédiatement (plugins/init.lua + plugins/blink.lua),
-- donc ses capabilities sont disponibles de façon synchrone : plus d'attente
-- de 2 s ni de repli « capacités par défaut » définitif.
--
-- L'initialisation est différée après le premier affichage, et la présence des
-- binaires est mise en cache (voir lsp/availability.lua) : `:LspRescan` après
-- avoir installé un serveur.
-- ============================================================================

local safe = require('utils.safe')
local registry = require('lsp.registry')
local overrides = require('lsp.overrides')
local availability = require('lsp.availability')

-- ----------------------------------------------------------------------------
-- 1. CAPABILITIES
-- ----------------------------------------------------------------------------
--- Capabilities par défaut de Neovim, enrichies de celles de blink.cmp.
--- @return table capabilities
--- @return 'blink'|'default' source
local function build_capabilities()
  local capabilities = vim.lsp.protocol.make_client_capabilities()

  local ok, blink = pcall(require, 'blink.cmp')
  if ok and type(blink.get_lsp_capabilities) == 'function' then
    local ok_caps, blink_caps = pcall(blink.get_lsp_capabilities)
    if ok_caps and type(blink_caps) == 'table' then
      return vim.tbl_deep_extend('force', capabilities, blink_caps), 'blink'
    end
  end

  return capabilities, 'default'
end

-- ----------------------------------------------------------------------------
-- 2. KEYMAPS (via LspAttach, buffer-local)
-- ----------------------------------------------------------------------------
local function setup_keymaps()
  vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('UserLspAttach', { clear = true }),
    desc = 'Keymaps LSP buffer-local',
    callback = function(args)
      local function map(mode, lhs, rhs, desc)
        vim.keymap.set(mode, lhs, rhs, { buffer = args.buf, silent = true, desc = desc })
      end

      -- Navigation
      map('n', 'gd', vim.lsp.buf.definition, 'Définition')
      map('n', 'gD', vim.lsp.buf.declaration, 'Déclaration')
      map('n', 'gr', vim.lsp.buf.references, 'Références')
      map('n', 'gi', vim.lsp.buf.implementation, 'Implémentation')
      map('n', 'gt', vim.lsp.buf.type_definition, 'Type')

      -- Documentation & signature
      map('n', 'K', vim.lsp.buf.hover, 'Hover')
      map('i', '<C-k>', vim.lsp.buf.signature_help, 'Signature')

      -- Édition
      map('n', '<leader>rn', vim.lsp.buf.rename, 'Renommer')
      map({ 'n', 'v' }, '<leader>ca', vim.lsp.buf.code_action, 'Code action')

      -- Diagnostics du buffer
      map('n', '<leader>cd', vim.diagnostic.open_float, 'Diagnostic flottant')
      map('n', '[d', function()
        vim.diagnostic.jump({ count = -1 })
      end, 'Diagnostic précédent')
      map('n', ']d', function()
        vim.diagnostic.jump({ count = 1 })
      end, 'Diagnostic suivant')
    end,
  })
end

-- ----------------------------------------------------------------------------
-- 3. ACTIVATION DES SERVEURS (idempotente : rappelée par :LspRescan)
-- ----------------------------------------------------------------------------
local function enable_servers()
  local bins = {}
  for _, srv in ipairs(registry) do
    table.insert(bins, srv.bin)
  end
  local found = availability.resolve(bins)

  local skipped = {}
  for _, srv in ipairs(registry) do
    -- Filtre : ne pas activer un serveur dont le binaire est absent
    if not found[srv.bin] then
      table.insert(skipped, srv.name)
    else
      local override, err = overrides.load(srv.name)
      if err then
        safe.fail('lsp.config:' .. srv.name, 'Overrides illisibles : ' .. err)
      elseif override then
        vim.lsp.config(srv.name, override)
      end

      vim.lsp.enable(srv.name)
    end
  end

  -- Enregistre les serveurs non activés pour health.lua
  vim.g._lsp_skipped = skipped
end

-- ----------------------------------------------------------------------------
-- 4. INITIALISATION
-- ----------------------------------------------------------------------------
local function init_lsp()
  if vim.g._lsp_initialized then
    return
  end
  vim.g._lsp_initialized = true

  local capabilities, source = build_capabilities()
  vim.g._lsp_caps_source = source
  vim.lsp.config('*', { capabilities = capabilities })

  setup_keymaps()
  enable_servers()
end

vim.api.nvim_create_user_command('LspRescan', function()
  availability.clear()
  if vim.g._lsp_initialized then
    enable_servers()
  else
    init_lsp()
  end

  local skipped = vim.g._lsp_skipped or {}
  local absent = #skipped > 0 and table.concat(skipped, ', ') or 'aucun'
  local message = 'Serveurs LSP réanalysés. Absents : ' .. absent
  vim.notify(message, vim.log.levels.INFO, { title = 'LSP' })
end, { desc = 'Réanalyser les serveurs LSP installés (vide le cache des binaires)' })

-- Après le premier affichage : l'écran apparaît sans attendre la recherche des
-- binaires. vim.lsp.enable() s'attache aussi aux buffers déjà ouverts.
vim.schedule(function()
  local ok, err = pcall(init_lsp)
  if not ok then
    safe.fail('lsp.init', err)
  end
end)
