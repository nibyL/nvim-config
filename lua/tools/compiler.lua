-- ============================================================================
-- COMPILATION / EXÉCUTION (Natif Windows, WSL, Linux/macOS, ou Python)
-- ============================================================================
-- Deux fonctions PURES (sans effet de bord, testables) :
--   M.plan(file, ctx)                  → quoi compiler/exécuter, et où
--   M.compose(plan, run_after, kind)   → la ligne de commande finale, selon la
--                                        syntaxe du shell du terminal
-- puis la glue (terminal, notifications, raccourcis F5/F6).
-- ============================================================================

local M = {}

-- ==========================================================================
-- CONTEXTE
-- ==========================================================================

local function default_ctx()
  local env = require('utils.env')
  return {
    is_windows = env.is_windows,
    is_macos = env.is_macos,
    shell_kind = env.shell_kind(),
    has = function(bin)
      return vim.fn.executable(bin) == 1
    end,
  }
end

-- ==========================================================================
-- QUOTING
-- ==========================================================================

--- Quoting POSIX : 'a b' ; une apostrophe devient '\''
local function quote_posix(s)
  return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

--- Quoting « Windows » : "a b" (compilateurs natifs, cmd.exe)
local function quote_win(s)
  return '"' .. tostring(s):gsub('"', '\\"') .. '"'
end

--- Littéral PowerShell entre apostrophes : 'a b' ; une apostrophe est doublée.
--- (Aucune interpolation de $ ni de backtick, contrairement aux guillemets.)
local function quote_pwsh(s)
  return "'" .. tostring(s):gsub("'", "''") .. "'"
end

--- C:\Users\me\x.c → /mnt/c/Users/me/x.c
local function to_wsl(win_path)
  local path = win_path:gsub('\\', '/')
  path = path:gsub('^([A-Za-z]):', function(drive)
    return '/mnt/' .. drive:lower()
  end)
  return path
end

-- ==========================================================================
-- DÉTECTION DES COMPILATEURS
-- ==========================================================================

local function first_available(ctx, names)
  for _, name in ipairs(names) do
    if ctx.has(name) then
      return name
    end
  end
  return nil
end

--- @return string|nil bin
--- @return boolean use_wsl
local function find_c_compiler(ctx, cpp)
  local natives
  if ctx.is_windows then
    natives = cpp and { 'g++' } or { 'gcc' }
  else
    natives = cpp and { 'g++', 'c++', 'clang++' } or { 'gcc', 'cc', 'clang' }
  end

  local bin = first_available(ctx, natives)
  if bin then
    return bin, false
  end

  if ctx.is_windows and ctx.has('wsl') then
    return cpp and 'g++' or 'gcc', true
  end
  return nil, false
end

-- ==========================================================================
-- PLAN
-- ==========================================================================

--- @class CompilePlan
--- @field title string
--- @field runner 'native'|'wsl'   où les commandes s'exécutent
--- @field compile? string         commande de compilation
--- @field run? string             commande d'exécution
--- @field check? string           « compilation seule » quand il n'y a pas de compile (Python)

--- @param file string  chemin absolu du fichier source
--- @param ctx? table   { is_windows, is_macos, shell_kind, has }
--- @return CompilePlan|nil plan
--- @return string|nil err
function M.plan(file, ctx)
  ctx = ctx or default_ctx()

  local ext = (file:match('%.([^./\\]+)$') or ''):lower()
  local base = ext ~= '' and file:sub(1, #file - #ext - 1) or file
  local native_quote = ctx.is_windows and quote_win or quote_posix

  -- --- Python ---------------------------------------------------------------
  if ext == 'py' then
    local bins = ctx.is_windows and { 'python', 'python3' } or { 'python3', 'python' }
    local bin = first_available(ctx, bins)
    if not bin then
      return nil, 'Python introuvable (python / python3).'
    end
    return {
      title = 'Python',
      runner = 'native',
      run = bin .. ' ' .. native_quote(file),
      check = bin .. ' -m py_compile ' .. native_quote(file),
    }
  end

  -- --- C / C++ --------------------------------------------------------------
  local is_c = ext == 'c'
  local is_cpp = ext == 'cpp' or ext == 'cc' or ext == 'cxx'
  if is_c or is_cpp then
    local bin, use_wsl = find_c_compiler(ctx, is_cpp)
    if not bin then
      return nil, 'Compilateur introuvable pour .' .. ext .. '. Installez GCC/G++ (natif ou WSL).'
    end

    local src, exe = file, base
    local quote = native_quote
    if use_wsl then
      src, exe = to_wsl(file), to_wsl(base)
      quote = quote_posix
    end

    local run
    if use_wsl or not ctx.is_windows then
      run = quote_posix(exe)
    else
      -- cmd.exe /c : conserve l'interactivité (stdin) du programme
      run = 'cmd.exe /c "' .. exe .. '"'
    end

    return {
      title = bin:upper() .. (use_wsl and ' (WSL)' or ''),
      runner = use_wsl and 'wsl' or 'native',
      compile = string.format('%s %s -o %s -Wall -Wextra', bin, quote(src), quote(exe)),
      run = run,
    }
  end

  -- --- Assembleur (NASM) ----------------------------------------------------
  if ext == 'asm' or ext == 's' or ext == 'nasm' then
    local obj = base .. '.o'

    -- Linux, ou Windows via WSL : nasm -f elf64 + ld
    local function elf_plan(src, o, exe, runner, title)
      return {
        title = title,
        runner = runner,
        compile = string.format(
          'rm -f %s %s && nasm -f elf64 %s -o %s && ld %s -o %s',
          quote_posix(o),
          quote_posix(exe),
          quote_posix(src),
          quote_posix(o),
          quote_posix(o),
          quote_posix(exe)
        ),
        run = quote_posix(exe),
      }
    end

    if ctx.is_windows and ctx.has('wsl') then
      return elf_plan(to_wsl(file), to_wsl(obj), to_wsl(base), 'wsl', 'NASM (WSL)')
    end

    if ctx.is_windows and ctx.has('nasm') then
      -- Assemblage seul : pas d'éditeur de liens, donc rien à exécuter
      return {
        title = 'NASM (Windows)',
        runner = 'native',
        compile = string.format('nasm -f win64 %s -o %s', quote_win(file), quote_win(obj)),
      }
    end

    if not ctx.is_windows and not ctx.is_macos and ctx.has('nasm') and ctx.has('ld') then
      return elf_plan(file, obj, base, 'native', 'NASM')
    end

    return nil, 'NASM introuvable (ASM : Linux, ou Windows avec WSL ou nasm).'
  end

  return nil, 'Extension non prise en charge : .' .. ext
end

-- ==========================================================================
-- COMPOSITION DE LA COMMANDE FINALE
-- ==========================================================================

--- Marqueur de fin, selon la syntaxe du shell.
local function done_marker(kind, label)
  if kind == 'pwsh' then
    return ' ; Write-Host "`n--- ' .. label .. ' ---"'
  elseif kind == 'cmd' then
    return ' & echo. & echo --- ' .. label .. ' ---'
  end
  return " ; printf '\\n--- " .. label .. " ---\\n'"
end

--- @param plan CompilePlan
--- @param run_after boolean  true = compiler puis exécuter ; false = compiler seulement
--- @param kind 'pwsh'|'cmd'|'posix'  syntaxe du shell du terminal
--- @return string
function M.compose(plan, run_after, kind)
  local compile = plan.compile
  local run = run_after and plan.run or nil
  if not compile and not run_after then
    compile = plan.check
  end

  -- --- Commandes exécutées dans WSL : un seul `bash -c` ---------------------
  if plan.runner == 'wsl' then
    local body = compile or ''
    if run then
      body = body
        .. ' && '
        .. run
        .. " && echo -e '\\n--- [Terminé] ---' || echo -e '\\n--- [Échec] ---'"
    else
      body = body
        .. " && echo -e '\\n--- [Compilation OK] ---' || echo -e '\\n--- [Échec compilation] ---'"
    end

    if kind == 'pwsh' then
      return 'wsl.exe bash -c ' .. quote_pwsh(body)
    elseif kind == 'cmd' then
      return 'wsl.exe bash -c ' .. quote_win(body)
    end
    return 'wsl.exe bash -c ' .. quote_posix(body)
  end

  -- --- Commandes natives ----------------------------------------------------
  local chain
  if compile and run then
    if kind == 'pwsh' then
      chain = compile .. ' ; if ($LASTEXITCODE -eq 0) { ' .. run .. ' }'
    else
      chain = compile .. ' && ' .. run
    end
  else
    chain = compile or run or ''
  end

  return chain .. done_marker(kind, run and '[Terminé]' or '[Compilation terminée]')
end

-- ==========================================================================
-- GESTION DU TERMINAL
-- ==========================================================================

--- Un terminal qui exécute lazygit ne doit pas recevoir de commandes shell.
local function is_lazygit(buf)
  local info = vim.b[buf].snacks_terminal
  local cmd = type(info) == 'table' and info.cmd or nil
  if type(cmd) == 'table' then
    cmd = table.concat(cmd, ' ')
  end
  return type(cmd) == 'string' and cmd:find('lazygit', 1, true) ~= nil
end

local function execute_in_terminal(cmd)
  -- 1. On cherche d'abord une fenêtre qui affiche déjà un terminal shell
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype == 'terminal' and not is_lazygit(buf) then
      local job_id = vim.b[buf].terminal_job_id
      if job_id then
        vim.api.nvim_chan_send(job_id, cmd .. '\r')
        vim.api.nvim_set_current_win(win)
        vim.cmd('startinsert')
        return true
      end
    end
  end

  -- 2. Sinon on en ouvre un nouveau (shell configuré par utils.env)
  local term_win = require('snacks').terminal.open(vim.o.shell, {
    win = { position = 'bottom', height = 0.4 },
  })

  if term_win and term_win.buf and vim.api.nvim_buf_is_valid(term_win.buf) then
    local job_id = vim.b[term_win.buf].terminal_job_id
    if job_id then
      vim.api.nvim_chan_send(job_id, cmd .. '\r')
      return true
    end
  end

  return false
end

-- ==========================================================================
-- FONCTION PRINCIPALE
-- ==========================================================================

local function compile_and_run(run_after)
  local file = vim.fn.expand('%:p')
  if file == '' then
    vim.notify('Aucun fichier à exécuter', vim.log.levels.WARN, { title = 'Exécution' })
    return
  end

  local ctx = default_ctx()
  local plan, err = M.plan(file, ctx)
  if not plan then
    vim.notify(err or 'Impossible de construire la commande', vim.log.levels.ERROR)
    return
  end

  -- Sauvegarde du fichier courant uniquement (et non de tous les buffers)
  vim.cmd('silent! update')

  vim.notify(
    (run_after and 'Exécution' or 'Compilation') .. ' de ' .. vim.fn.expand('%:t') .. '...',
    vim.log.levels.INFO,
    { title = plan.title }
  )

  if not execute_in_terminal(M.compose(plan, run_after, ctx.shell_kind)) then
    vim.notify('Impossible de trouver ou créer un terminal', vim.log.levels.ERROR)
  end
end

-- ==========================================================================
-- RACCOURCIS
-- ==========================================================================
vim.keymap.set('n', '<F5>', function()
  compile_and_run(true)
end, { desc = 'Compiler & Exécuter' })
vim.keymap.set('n', '<F6>', function()
  compile_and_run(false)
end, { desc = 'Compiler uniquement' })

return M
