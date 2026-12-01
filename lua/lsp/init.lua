-- ============================================================================
-- LSP — point d'entrée
-- ============================================================================
-- blink.cmp est chargé immédiatement (plugins/init.lua + plugins/blink.lua),
-- donc ses capabilities sont disponibles de façon synchrone : plus d'attente
-- de 2 s ni de repli « capacités par défaut » définitif.
-- ============================================================================

local safe = require('utils.safe')
local env = require('utils.env')
local registry = require('lsp.registry')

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
-- 3. OVERRIDES PAR SERVEUR
-- ----------------------------------------------------------------------------
--- Un fichier lua/lsp/<name>.lua existe-t-il ? (évite de confondre « pas
--- d'override » — cas normal — avec une vraie erreur de chargement)
local function has_override(name)
  return #vim.api.nvim_get_runtime_file('lua/lsp/' .. name .. '.lua', false) > 0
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

  local skipped = {}

  for _, srv in ipairs(registry) do
    local name = srv.name

    -- Filtre : ne pas activer un serveur dont le binaire est absent
    if not env.find_executable(srv.bin) then
      table.insert(skipped, name)
    else
      if has_override(name) then
        local ok, override = pcall(require, 'lsp.' .. name)
        if ok and type(override) == 'table' then
          vim.lsp.config(name, override)
        elseif not ok then
          safe.fail('lsp.config:' .. name, 'Overrides illisibles : ' .. tostring(override))
        end
      end

      vim.lsp.enable(name)
    end
  end

  -- Enregistre les serveurs non activés pour health.lua
  vim.g._lsp_skipped = skipped
end

init_lsp()
