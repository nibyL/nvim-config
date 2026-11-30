-- ============================================================================
-- LSP : OVERRIDES PAR SERVEUR (optionnels)
-- ============================================================================
-- Un override est un fichier lua/lsp/<serveur>.lua qui retourne une table
-- passée à vim.lsp.config(). Il est OPTIONNEL : un serveur sans fichier
-- utilise simplement la configuration par défaut de nvim-lspconfig.
--
-- Contrat de M.load(name) :
--   - pas de fichier         → nil, nil    (cas normal, pas une erreur)
--   - fichier invalide/KO    → nil, erreur (à enregistrer via safe.call)
--   - fichier valide         → table, nil
-- ============================================================================

local M = {}

local function has_runtime_file(path)
  return #vim.api.nvim_get_runtime_file(path, false) > 0
end

--- Indique si un fichier d'override existe pour ce serveur.
--- @param name string
--- @return boolean
function M.exists(name)
  local base = 'lua/lsp/' .. name
  if has_runtime_file(base .. '.lua') then
    return true
  end
  return has_runtime_file(base .. '/init.lua')
end

--- Charge l'override d'un serveur, s'il existe.
--- @param name string
--- @return table|nil override
--- @return string|nil err
function M.load(name)
  if not M.exists(name) then
    return nil, nil
  end

  local ok, mod = pcall(require, 'lsp.' .. name)
  if not ok then
    return nil, tostring(mod)
  end

  if type(mod) ~= 'table' then
    return nil, ('lsp.%s doit retourner une table, reçu %s'):format(name, type(mod))
  end

  return mod, nil
end

return M
