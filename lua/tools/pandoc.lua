-- ============================================================================
-- APERÇU MARKDOWN VIA PANDOC
-- ============================================================================
-- Génère un HTML standalone dans le dossier temporaire (le dossier du projet
-- n'est jamais pollué), puis l'ouvre dans le navigateur par défaut.
-- ============================================================================

local function notify(msg, level)
  vim.notify(msg, level, { title = 'Pandoc' })
end

vim.keymap.set('n', '<leader>mp', function()
  local file = vim.fn.expand('%:p')
  local ext = vim.fn.expand('%:e'):lower()

  if ext ~= 'md' and ext ~= 'markdown' then
    notify('Ce fichier n’est pas du Markdown', vim.log.levels.WARN)
    return
  end

  if vim.fn.executable('pandoc') == 0 then
    notify('`pandoc` est introuvable dans le PATH', vim.log.levels.ERROR)
    return
  end

  vim.cmd('silent! update')

  local output = vim.fn.tempname() .. '.html'
  local errors = {}

  local job = vim.fn.jobstart({
    'pandoc',
    file,
    '-o',
    output,
    '--standalone',
    '--embed-resources',
    '--highlight-style=tango',
  }, {
    -- Les images relatives du Markdown sont résolues depuis son dossier
    cwd = vim.fn.fnamemodify(file, ':h'),
    stderr_buffered = true,
    on_stderr = function(_, data)
      errors = data or {}
    end,
    on_exit = function(_, code)
      if code ~= 0 then
        local detail = vim.trim(table.concat(errors, '\n'))
        notify(
          'Échec de la conversion Pandoc' .. (detail ~= '' and (' :\n' .. detail) or ''),
          vim.log.levels.ERROR
        )
        return
      end

      -- Ouverture portable (explorer.exe / open / xdg-open)
      local _, err = vim.ui.open(output)
      if err then
        notify('Impossible d’ouvrir l’aperçu : ' .. err, vim.log.levels.ERROR)
        return
      end

      notify('Aperçu Pandoc généré : ' .. vim.fn.fnamemodify(file, ':t'), vim.log.levels.INFO)
    end,
  })

  if job <= 0 then
    notify('Impossible de lancer pandoc', vim.log.levels.ERROR)
  end
end, { desc = 'Aperçu Markdown avec Pandoc' })
