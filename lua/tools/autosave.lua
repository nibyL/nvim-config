-- ============================================================================
-- SAUVEGARDE AUTOMATIQUE
-- ============================================================================
-- Désactivable à chaud : `:AutosaveToggle` (ou `vim.g.autosave_enabled = false`).
-- ============================================================================

local autosave_group = vim.api.nvim_create_augroup('AutosaveGroup', { clear = true })

local DELAY_MS = 1000

-- Un timer libuv PERSISTANT par buffer, redémarré à chaque frappe.
-- (Avant : vim.defer_fn() recréé à chaque frappe puis :stop() sans :close(),
-- ce qui laissait un handle libuv non fermé par frappe.)
local save_timers = {}

if vim.g.autosave_enabled == nil then
  vim.g.autosave_enabled = true
end

-- ============================================================================
-- SAUVEGARDE SÉCURISÉE D'UN BUFFER
-- ============================================================================

local function safe_save(buf)
  if vim.g.autosave_enabled == false then
    return
  end

  -- Le buffer existe-t-il encore ?
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end

  -- Le buffer est-il réellement modifié (et modifiable) ?
  if not vim.bo[buf].modified or not vim.bo[buf].modifiable or vim.bo[buf].readonly then
    return
  end

  -- Ignorer les buffers spéciaux (terminal, quickfix, etc.)
  if vim.bo[buf].buftype ~= '' then
    return
  end

  -- Récupérer le nom du fichier
  local filename = vim.api.nvim_buf_get_name(buf)

  if filename == '' then
    return
  end

  -- Vérifier que le dossier existe
  local dir = vim.fn.fnamemodify(filename, ':h')

  if vim.fn.isdirectory(dir) ~= 1 then
    return
  end

  -- Sauvegarder dans le contexte du bon buffer
  vim.api.nvim_buf_call(buf, function()
    vim.cmd('silent! update')
  end)
end

-- ============================================================================
-- GESTION DES TIMERS
-- ============================================================================

local function drop_timer(buf)
  local timer = save_timers[buf]
  if not timer then
    return
  end
  save_timers[buf] = nil
  timer:stop()
  if not timer:is_closing() then
    timer:close()
  end
end

local function schedule_save(buf)
  local timer = save_timers[buf]
  if not timer then
    timer = vim.uv.new_timer()
    if not timer then
      return
    end
    save_timers[buf] = timer
  end

  -- start() sur un timer actif le redémarre : pas de stop() manuel nécessaire
  timer:start(
    DELAY_MS,
    0,
    vim.schedule_wrap(function()
      safe_save(buf)
    end)
  )
end

-- ============================================================================
-- SAUVEGARDE APRÈS 1 SECONDE D'INACTIVITÉ
-- ============================================================================

vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI' }, {
  group = autosave_group,
  desc = 'Sauvegarde automatique après inactivité',

  callback = function()
    if vim.g.autosave_enabled == false then
      return
    end
    schedule_save(vim.api.nvim_get_current_buf())
  end,
})

-- ============================================================================
-- SAUVEGARDE À LA PERTE DE FOCUS
-- ============================================================================

vim.api.nvim_create_autocmd('FocusLost', {
  group = autosave_group,
  desc = 'Sauvegarde à la perte de focus',

  callback = function()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      safe_save(buf)
    end
  end,
})

-- ============================================================================
-- NETTOYAGE DES TIMERS
-- ============================================================================

vim.api.nvim_create_autocmd({ 'BufDelete', 'BufWipeout' }, {
  group = autosave_group,
  desc = 'Nettoyage des timers à la fermeture du buffer',
  callback = function(args)
    drop_timer(args.buf)
  end,
})

vim.api.nvim_create_autocmd('VimLeavePre', {
  group = autosave_group,
  desc = 'Nettoyage des timers',

  callback = function()
    for buf in pairs(save_timers) do
      drop_timer(buf)
    end
  end,
})

-- ============================================================================
-- COMMANDE
-- ============================================================================

vim.api.nvim_create_user_command('AutosaveToggle', function()
  vim.g.autosave_enabled = not vim.g.autosave_enabled
  vim.notify(
    'Autosave ' .. (vim.g.autosave_enabled and 'activé' or 'désactivé'),
    vim.log.levels.INFO,
    { title = 'Autosave' }
  )
end, { desc = 'Activer/désactiver la sauvegarde automatique' })
