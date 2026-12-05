if vim.env.NVIM_PROFILE then
  local real_require, depth, times = require, 0, {}
  _G.require = function(name)
    if package.loaded[name] ~= nil then
      return real_require(name)
    end
    depth = depth + 1
    local t0 = vim.uv.hrtime()
    local ok, result = pcall(real_require, name)
    depth = depth - 1
    table.insert(times, { name = name, ms = (vim.uv.hrtime() - t0) / 1e6, depth = depth })
    if not ok then
      error(result, 0)
    end
    return result
  end
  vim.api.nvim_create_autocmd('VimEnter', {
    once = true,
    callback = function()
      table.sort(times, function(a, b)
        return a.ms > b.ms
      end)
      for i = 1, math.min(15, #times) do
        print(('%7.1f ms  %s%s'):format(times[i].ms, ('  '):rep(times[i].depth), times[i].name))
      end
    end,
  })
end
-- ============================================================================
-- Neovim 0.12+ - Configuration personnelle (Chef d'orchestre)
-- ============================================================================
-- Production-grade strict :
--   - Garde de version avant tout require
--   - Loader Lua natif activé
--   - Chargement par criticité avec isolation d'erreur
--   - Silence total en usage normal (Option A)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- GARDE DE VERSION (exécutée AVANT tout require)
-- ----------------------------------------------------------------------------
-- Toute API utilisée dans cette config suppose Neovim 0.12+ :
--   vim.pack, vim.lsp.config/enable, vim.hl.on_yank,
--   vim.diagnostic.count, vim.filetype.match({buf=}), vim.loader
-- Sur une version antérieure, on refuse de démarrer proprement.
-- ----------------------------------------------------------------------------
local _start_time = vim.uv.hrtime()
if vim.fn.has('nvim-0.12') == 0 then
  local detected = tostring(vim.version())
  vim.api.nvim_echo({
    {
      '════════════════════════════════════════════════════════\n',
      'ErrorMsg',
    },
    { ' Configuration Neovim : version incompatible\n', 'ErrorMsg' },
    {
      '════════════════════════════════════════════════════════\n',
      'ErrorMsg',
    },
    { '\n' },
    { ' Requis  : Neovim 0.12 ou supérieur\n', 'WarningMsg' },
    { ' Détecté : ' .. detected .. '\n', 'WarningMsg' },
    { '\n' },
    { ' Mettez à jour Neovim puis relancez.\n', 'Comment' },
    { ' https://github.com/neovim/neovim/releases\n', 'Comment' },
    { '\n' },
  }, true, {})
  vim.cmd('cq')
end

-- ----------------------------------------------------------------------------
-- LOADER LUA NATIF
-- ----------------------------------------------------------------------------
-- Compile les modules Lua en bytecode à la volée : gain moyen 30-50%
-- sur le temps de require au démarrage. Idempotent, sans effet de bord.
-- ----------------------------------------------------------------------------
vim.loader.enable()
vim.g.debug_mode = vim.env.NVIM_DEBUG == '1'

-- ----------------------------------------------------------------------------
-- MODULES UTILITAIRES (requis avant tout le reste)
-- ----------------------------------------------------------------------------
-- Ces deux modules sont volontairement chargés hors de safe.require :
-- s'ils échouent, on ne peut plus rien tracer. C'est le point de rupture.
-- ----------------------------------------------------------------------------
local ok_safe, safe = pcall(require, 'utils.safe')
if not ok_safe then
  vim.api.nvim_echo({
    { 'ERREUR CRITIQUE : utils.safe introuvable\n', 'ErrorMsg' },
    { tostring(safe) .. '\n', 'WarningMsg' },
  }, true, {})
  vim.cmd('cq')
end

-- ----------------------------------------------------------------------------
-- DÉCLARATION DES MODULES PAR CRITICITÉ
-- ----------------------------------------------------------------------------
-- Niveau 1 — CORE (fatal)        : sans eux, la config est inutilisable
-- Niveau 2 — PLUGINS (warn)      : échec → notification ERROR, démarrage dégradé
-- Niveau 3 — LSP (fatal)         : utilise les capabilities de blink si dispo,
--                                  sinon celles par défaut de Neovim
-- Niveau 4 — TOOLS (optional)    : confort, non bloquant
-- ----------------------------------------------------------------------------

local CORE_MODULES = {
  'core.options',
  'core.keymaps',
  'core.autocmds',
  'core.statusline',
  'core.on_demand',
}

local PLUGIN_MODULES = {
  'plugins.init',
  'plugins.ui',
  'plugins.diagnostics',
  'plugins.treesitter',
  'plugins.blink',
}

local TOOL_MODULES = {
  'tools.autosave',
  'tools.compiler',
  'tools.leap',
  'tools.pandoc',
  'tools.tabline',
}

-- ----------------------------------------------------------------------------
-- CHARGEMENT
-- ----------------------------------------------------------------------------
-- safe.require / safe.call enregistrent chaque échec dans le registre de
-- utils.safe pour que utils.health puisse les remonter dans
-- :checkhealth monprofil (ou :CheckConfig).
-- ----------------------------------------------------------------------------

for _, mod in ipairs(CORE_MODULES) do
  safe.require(mod, { mode = 'fatal' })
end

for _, mod in ipairs(PLUGIN_MODULES) do
  local setup_fn = safe.require(mod, { mode = 'warn' })
  if type(setup_fn) == 'function' then
    safe.call(mod, setup_fn)
  end
end

safe.require('lsp', { mode = 'fatal' })

for _, mod in ipairs(TOOL_MODULES) do
  safe.require(mod, { mode = 'optional' })
end

-- Historique des dossiers : doit être actif dès le démarrage (autocmd
-- DirChanged), pas seulement à la première ouverture du picker.
safe.call('utils.directory_history:setup', function()
  require('utils.directory_history').setup()
end)

vim.g._config_load_ms = (vim.uv.hrtime() - _start_time) / 1e6
-- ============================================================================
-- USER COMMANDS
-- ============================================================================

vim.api.nvim_create_user_command('CheckConfig', function()
  vim.cmd('checkhealth monprofil')
end, { desc = 'Vérifier la configuration Neovim' })

-- ============================================================================
-- AUCUNE NOTIFICATION DE DÉMARRAGE (Option A)
-- ============================================================================
-- Le silence est le signal par défaut. Toute anomalie a déjà été
-- remontée par safe.require() via utils.notify, et reste consultable
-- dans :checkhealth monprofil.
-- ----------------------------------------------------------------------------
