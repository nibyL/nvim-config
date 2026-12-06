-- ============================================================================
-- LSP : DISPONIBILITÉ DES BINAIRES (avec cache persistant)
-- ============================================================================
-- Sous Windows, `vim.fn.executable()` parcourt tout le PATH × PATHEXT : ~13 ms
-- PAR binaire (12 serveurs ≈ 160 ms à chaque démarrage). Le résultat ne change
-- que si l'on installe un serveur ou si le PATH change : il est donc mis en
-- cache dans stdpath('state')/lsp_binaries.json.
--
-- Le cache est invalidé :
--   - si le PATH change (installer un outil qui s'ajoute au PATH suffit) ;
--   - si la liste des binaires du registre change ;
--   - au bout de 24 h ;
--   - à la demande : `:LspRescan`.
-- ============================================================================

local M = {}

local TTL_SECONDS = 24 * 60 * 60

local function default_io()
  local file = vim.fs.joinpath(vim.fn.stdpath('state'), 'lsp_binaries.json')
  return {
    path = function()
      return vim.env.PATH or ''
    end,
    now = os.time,
    executable = function(bin)
      return vim.fn.executable(bin) == 1
    end,
    read = function()
      local ok, lines = pcall(vim.fn.readfile, file)
      if not ok then
        return nil
      end
      local ok_json, data = pcall(vim.json.decode, table.concat(lines, '\n'))
      return ok_json and type(data) == 'table' and data or nil
    end,
    write = function(data)
      pcall(vim.fn.mkdir, vim.fn.fnamemodify(file, ':h'), 'p')
      pcall(vim.fn.writefile, { vim.json.encode(data) }, file)
    end,
    delete = function()
      pcall(vim.fn.delete, file)
    end,
  }
end

--- Empreinte de l'état « PATH + binaires recherchés ».
--- @param path string
--- @param bins string[]
--- @return string
function M.signature(path, bins)
  return vim.fn.sha256(path .. '\n' .. table.concat(bins, ','))
end

--- Indique, pour chaque binaire, s'il est exécutable.
--- @param bins string[]
--- @param io? table  accès injectables (tests) : path, now, executable, read, write
--- @return table<string, boolean> found
--- @return boolean from_cache
function M.resolve(bins, io)
  io = io or default_io()
  local signature = M.signature(io.path(), bins)

  local cached = io.read()
  if
    cached
    and cached.signature == signature
    and type(cached.found) == 'table'
    and io.now() - (cached.time or 0) < TTL_SECONDS
  then
    return cached.found, true
  end

  local found = {}
  for _, bin in ipairs(bins) do
    found[bin] = io.executable(bin)
  end
  io.write({ signature = signature, time = io.now(), found = found })
  return found, false
end

--- Supprime le cache (prochain démarrage ou :LspRescan : nouvelle analyse).
--- @param io? table
function M.clear(io)
  io = io or default_io()
  io.delete()
end

return M
