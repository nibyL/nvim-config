-- ============================================================================
-- THÈME PERSISTANT
-- ============================================================================
-- Source unique pour : lecture du thème sauvegardé (au démarrage), sélecteur
-- interactif (<leader>th) et sauvegarde. Auparavant, le chemin du fichier
-- d'état était dupliqué dans core/keymaps.lua et plugins/ui.lua.
-- ============================================================================

local M = {}

M.default = 'dark2026'
M.fallback = 'habamax'

local function state_file()
  return vim.fs.joinpath(vim.fn.stdpath('data'), 'theme_state')
end

--- Thème sauvegardé, ou nil.
--- @return string|nil
function M.saved()
  local file = state_file()
  if vim.fn.filereadable(file) ~= 1 then
    return nil
  end
  local ok, lines = pcall(vim.fn.readfile, file)
  if ok and lines and lines[1] and lines[1] ~= '' then
    return lines[1]
  end
  return nil
end

--- @param name string
function M.save(name)
  pcall(vim.fn.writefile, { name }, state_file())
end

--- Applique le thème sauvegardé, sinon le thème par défaut, sinon le repli.
--- @return string applied  nom du thème effectivement appliqué
function M.apply()
  local name = M.saved() or M.default

  if pcall(vim.cmd.colorscheme, name) then
    return name
  end
  if name ~= M.default and pcall(vim.cmd.colorscheme, M.default) then
    return M.default
  end

  pcall(vim.cmd.colorscheme, M.fallback)
  return M.fallback
end

--- Ouvre le sélecteur de thèmes (Snacks) ; le choix est appliqué et sauvegardé.
function M.pick()
  require('snacks').picker.colorschemes({
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      local theme = item.text

      -- Évite que l'aperçu restaure l'ancien thème après la fermeture
      if picker.preview and picker.preview.state then
        picker.preview.state.colorscheme = nil
      end

      vim.schedule(function()
        vim.cmd.colorscheme(theme)
        M.save(theme)
        vim.notify('Thème appliqué : ' .. theme, vim.log.levels.INFO, { title = 'Thème' })
      end)
    end,
  })
end

return M
