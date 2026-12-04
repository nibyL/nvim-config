-- ============================================================================
-- LAZY LOADING (Zéro dépendance)
-- ============================================================================
-- Charge des plugins vim.pack uniquement sur un événement donné, puis exécute
-- le `setup` du plugin JUSTE APRÈS son chargement (jamais avant : un require()
-- sur un plugin pas encore ajouté au runtimepath échoue).
--
-- Usage :
--   require('core.on_demand').on('BufReadPost', { 'https://github.com/x/y' }, {
--     name = 'y',
--     setup = function() require('y').setup({}) end,
--   })
-- ============================================================================

local M = {}
local safe = require('utils.safe')

--- Nombre maximal de tentatives si vim.pack.add échoue (ex. réseau coupé).
local MAX_ATTEMPTS = 3

--- @class OnDemandGroup
--- @field name string
--- @field plugins string[]
--- @field events string[]
--- @field state 'pending'|'loaded'
--- @field attempts integer
--- @field error? string

--- Registre des groupes (consulté par utils.health via M.status()).
--- @type table<string, OnDemandGroup>
local groups = {}
local order = {}

local function default_add(plugins)
  vim.pack.add(plugins, { confirm = false })
end

--- Rejoue l'événement sur le buffer courant pour que le plugin qui vient
--- d'être chargé reçoive l'événement qu'il a « manqué » (BufReadPost, ...).
--- Neovim interdit `pattern` et `buffer` ensemble : on cible le buffer.
local function replay(event)
  vim.schedule(function()
    local buf = vim.api.nvim_get_current_buf()
    if vim.api.nvim_buf_is_valid(buf) then
      pcall(vim.api.nvim_exec_autocmds, event, { buffer = buf })
    end
  end)
end

--- @param events string[]
--- @param group OnDemandGroup
--- @param opts table
local function arm(events, group, opts)
  vim.api.nvim_create_autocmd(events, {
    once = true,
    pattern = opts.pattern,
    desc = 'lazyload: ' .. group.name,
    callback = function(args)
      group.attempts = group.attempts + 1

      -- 1. Installation / chargement dans le runtimepath
      local add = opts.add or default_add
      local ok, err = pcall(add, group.plugins)
      if not ok then
        group.error = tostring(err)
        safe.fail(
          'lazyload:' .. group.name,
          'Échec de vim.pack.add (' .. table.concat(group.plugins, ', ') .. ') : ' .. group.error
        )
        -- On ne « consomme » pas définitivement l'événement : nouvelle chance
        -- au prochain déclenchement, dans la limite de MAX_ATTEMPTS.
        -- Le ré-armement est différé : un autocmd créé pendant le dispatch
        -- d'un événement ne doit pas pouvoir se redéclencher immédiatement.
        if group.attempts < MAX_ATTEMPTS then
          vim.schedule(function()
            arm(events, group, opts)
          end)
        end
        return
      end

      group.state = 'loaded'
      group.error = nil

      -- 2. Setup du plugin (maintenant qu'il est dans le runtimepath)
      if opts.setup then
        safe.call('lazyload:' .. group.name .. ':setup', opts.setup)
      end

      -- 3. Rejeu de l'événement (désactivable : replay = false)
      if opts.replay ~= false then
        replay(args.event)
      end
    end,
  })
end

--- Enregistre un déclencheur paresseux.
--- Idempotent : un même `name` n'est enregistré qu'une seule fois.
--- @param event string|string[]  Événement(s) déclencheur(s)
--- @param plugins string[]       URLs des plugins à charger
--- @param opts? table Options :
---   name?    string                  identifiant (défaut : URLs jointes)
---   setup?   fun()                   exécuté après le chargement du plugin
---   replay?  boolean                 rejouer l'événement (défaut : true)
---   pattern? string|string[]         filtre de l'autocmd (ex. événement User)
---   add?     fun(plugins: string[])  remplace vim.pack.add (tests)
--- @return OnDemandGroup
function M.on(event, plugins, opts)
  opts = opts or {}
  local events = type(event) == 'table' and event or { event }
  local name = opts.name or table.concat(plugins, '|')

  if groups[name] then
    return groups[name]
  end

  --- @type OnDemandGroup
  local group = {
    name = name,
    plugins = plugins,
    events = events,
    state = 'pending',
    attempts = 0,
  }
  groups[name] = group
  table.insert(order, name)

  arm(events, group, opts)
  return group
end

--- État de tous les groupes, dans l'ordre de déclaration.
--- @return OnDemandGroup[]
function M.status()
  local result = {}
  for _, name in ipairs(order) do
    table.insert(result, vim.deepcopy(groups[name]))
  end
  return result
end

return M
