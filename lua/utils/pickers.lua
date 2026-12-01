-- ============================================================================
-- PICKERS (Snacks)
-- ============================================================================
-- Toute la logique de recherche (fichiers, texte, buffers, disques) vit ici ;
-- core/keymaps.lua ne contient plus que des mappings déclaratifs.
-- ============================================================================

local env = require('utils.env')

local M = {}

--- Fichiers du dossier courant + historique global des fichiers ouverts.
function M.project_files()
  local root = vim.fn.getcwd()

  require('snacks').picker({
    title = '📂 Dossier courant + 🌍 Historique Global',

    multi = {
      {
        source = 'files',
        cwd = root,
      },
      {
        source = 'recent',
      },
    },

    transform = function(item, ctx)
      return require('snacks.picker.transform').unique_file(item, ctx)
    end,
  })
end

--- Recherche de texte (grep) dans le projet (racine git, sinon dossier courant).
function M.grep()
  local root = vim.fs.root(0, '.git') or vim.fn.getcwd()
  require('snacks').picker.grep({ cwd = root })
end

function M.buffers()
  require('snacks').picker.buffers()
end

--- Explorateur latéral (toggle).
function M.explorer_toggle()
  local explorer = require('snacks').explorer
  if explorer.win and explorer.win:is_valid() then
    explorer.close()
  else
    explorer.open()
  end
end

--- Recherche de fichiers sur toutes les racines disque.
--- NB : les options `hidden`/`ignored` sont forcées à false ici, sinon une
--- recherche sur C:/ parcourrait aussi node_modules, .git, caches, etc.
--- Le champ de Snacks pour exclure est `exclude` (et non `find_command`, qui
--- est une option de Telescope et était ignorée).
function M.disk_files()
  local roots = env.get_disk_roots()
  if #roots == 0 then
    vim.notify('Aucune racine disque trouvée', vim.log.levels.WARN)
    return
  end

  local exclude = env.get_fd_excludes()
  vim.list_extend(exclude, { '*.exe', '*.dll' })

  require('snacks').picker.files({
    title = 'Fichiers (' .. table.concat(roots, ', ') .. ')',
    dirs = roots,
    hidden = false,
    ignored = false,
    exclude = exclude,
  })
end

--- Recherche de dossiers sur toutes les racines disque (puis `:cd`).
function M.disk_dirs()
  if vim.fn.executable('fd') == 0 then
    vim.notify('`fd` est requis pour cette recherche', vim.log.levels.ERROR)
    return
  end

  local roots = env.get_disk_roots()
  if #roots == 0 then
    vim.notify('Aucune racine disque trouvée', vim.log.levels.WARN)
    return
  end

  local all_items = {}
  local pending = #roots

  -- Options fd communes
  local fd_args = { '--type', 'd', '--color', 'never' }
  for _, pattern in ipairs(env.get_fd_excludes()) do
    vim.list_extend(fd_args, { '--exclude', pattern })
  end
  table.insert(fd_args, '.')

  -- Lance fd en parallèle sur chaque disque
  for _, root in ipairs(roots) do
    vim.fn.jobstart(vim.list_extend({ 'fd' }, fd_args), {
      cwd = root,
      stdout_buffered = true,
      on_stdout = function(_, data)
        if not data then
          return
        end
        for _, line in ipairs(data) do
          if line ~= '' then
            table.insert(all_items, {
              text = line,
              file = vim.fs.joinpath(root, line),
            })
          end
        end
      end,
      on_exit = function()
        pending = pending - 1
        if pending > 0 then
          return
        end

        -- Tous les fd sont finis → ouvre le picker
        vim.schedule(function()
          if #all_items == 0 then
            vim.notify('Aucun dossier trouvé', vim.log.levels.WARN)
            return
          end

          require('snacks').picker({
            title = 'Dossiers (' .. table.concat(roots, ', ') .. ')',
            items = all_items,
            format = 'file',
            confirm = function(picker, item)
              picker:close()
              if item and item.file then
                vim.cmd('cd ' .. vim.fn.fnameescape(item.file))
              end
            end,
          })
        end)
      end,
    })
  end
end

return M
