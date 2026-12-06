-- ============================================================================
-- SAFE : test du contrat fatal via sous-processus
-- ============================================================================
-- On ne peut pas tester `cq` in-process (il tue Neovim).
-- On lance donc un Neovim enfant qui appelle safe.require('module.inexistant', {mode='fatal'})
-- et on vérifie que :
--   1. le code de sortie est non-zéro
--   2. le fichier startup.log contient une entrée FATAL
-- ============================================================================

if not _G.describe then
  return
end

describe('safe.require fatal contract', function()
  it('kills Neovim (cq) and writes to startup.log', function()
    local log_path = vim.fn.stdpath('log') .. '/startup.log'
    -- Nettoyer l'entrée précédente éventuelle
    pcall(vim.fn.delete, log_path)

    -- Script enfant : charge safe, tente un module fatal inexistant
    local child_script = table.concat({
      ('vim.opt.rtp:append(%q)'):format(vim.fs.normalize(vim.fn.getcwd())),
      "require('utils.safe').require('module.qui_nexiste_pas_12345', { mode = 'fatal' })",
      '-- Si on arrive ici, le contrat a échoué',
      "vim.cmd('cq 99')",
    }, '\n')

    local tmp_script = vim.fn.tempname() .. '.lua'
    vim.fn.writefile(vim.split(child_script, '\n'), tmp_script)

    -- Lancer Neovim headless enfant
    local cmd = {
      vim.v.progpath,
      '--headless',
      '-u',
      'NONE',
      '-c',
      'luafile ' .. vim.fn.fnameescape(tmp_script),
      -- Garde-fou : si le script plante avant `cq`, l'enfant ne doit pas rester bloqué
      '-c',
      'cq 97',
    }

    local _ = vim.fn.system(cmd)
    local exit_code = vim.v.shell_error
    pcall(vim.fn.delete, tmp_script)

    -- Le contrat fatal doit produire un code de sortie non-zéro
    assert.is_true(exit_code ~= 0, 'fatal mode should exit non-zero, got ' .. exit_code)

    -- startup.log doit contenir l'entrée FATAL
    assert.is_true(vim.fn.filereadable(log_path) == 1, 'startup.log should exist')
    local log_content = table.concat(vim.fn.readfile(log_path), '\n')
    assert.is_truthy(
      log_content:find('FATAL module.qui_nexiste_pas_12345'),
      'startup.log should record FATAL entry, got: ' .. log_content
    )
  end)
end)
