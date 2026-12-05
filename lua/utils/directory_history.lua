-- ============================================================================
-- HISTORIQUE DES DOSSIERS VISITÉS
-- ============================================================================
-- `setup()` DOIT être appelé au démarrage (init.lua s'en charge) : c'est lui
-- qui enregistre l'autocmd DirChanged. Auparavant, tout se faisait au premier
-- `require`, c'est-à-dire à la première ouverture du picker — les dossiers
-- visités avant ce moment n'étaient donc jamais enregistrés.
-- ============================================================================

local M = {}

local MAX_HISTORY = 100

local history = {}
local initialized = false

local function history_file()
  return vim.fs.joinpath(vim.fn.stdpath('state'), 'directory_history')
end

local function save()
  local file = history_file()
  pcall(vim.fn.mkdir, vim.fn.fnamemodify(file, ':h'), 'p')
  pcall(vim.fn.writefile, history, file)
end

-- Ajouter le dossier en tête
local function add(dir)
  dir = vim.fs.normalize(vim.fn.fnamemodify(dir, ':p'))

  if history[1] == dir then
    return -- déjà en tête : rien à écrire
  end

  history = vim.tbl_filter(function(v)
    return v ~= dir
  end, history)

  table.insert(history, 1, dir)

  while #history > MAX_HISTORY do
    table.remove(history)
  end

  save()
end

local function load_history()
  local file = history_file()
  if vim.fn.filereadable(file) ~= 1 then
    return
  end

  for _, dir in ipairs(vim.fn.readfile(file)) do
    dir = vim.fs.normalize(dir)
    if dir ~= '' and vim.fn.isdirectory(dir) == 1 and not vim.tbl_contains(history, dir) then
      table.insert(history, dir)
    end

    if #history >= MAX_HISTORY then
      break
    end
  end
end

--- Charge l'historique, enregistre le dossier courant et suit DirChanged.
--- Idempotent.
function M.setup()
  if initialized then
    return
  end
  initialized = true

  load_history()
  add(vim.fn.getcwd())

  vim.api.nvim_create_autocmd('DirChanged', {
    group = vim.api.nvim_create_augroup('DirectoryHistory', { clear = true }),
    desc = 'Enregistrer les dossiers visités',
    callback = function()
      add(vim.fn.getcwd())
    end,
  })
end

--- Liste (copie) de l'historique, du plus récent au plus ancien.
--- @return string[]
function M.list()
  M.setup()
  return vim.list_slice(history, 1, #history)
end

--- Ouvre le picker de dossiers visités.
function M.pick()
  M.setup()

  local items = {}
  for _, dir in ipairs(history) do
    if vim.fn.isdirectory(dir) == 1 then
      items[#items + 1] = {
        text = dir,
        file = dir,
      }
    end
  end

  require('snacks').picker({
    title = 'Dossiers visités',
    items = items,
    format = 'file',
    confirm = function(picker, item)
      picker:close()
      if item and item.file then
        vim.cmd('cd ' .. vim.fn.fnameescape(item.file))
      end
    end,
  })
end

return M
