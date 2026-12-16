-- ============================================================================
-- COMPILATION / EXÉCUTION (C, C++, ASM, Python, Java ; natif, WSL, Linux/macOS)
-- ============================================================================
-- Deux fonctions PURES (sans effet de bord, testables) :
--   M.plan(file, ctx)                  → quoi compiler/exécuter, et où
--   M.compose(plan, run_after, kind)   → la ligne de commande finale, selon la
--                                        syntaxe du shell du terminal
-- puis la glue (terminal, notifications, raccourcis Alt+R / F6).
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
    is_file = function(path)
      return vim.fn.filereadable(path) == 1
    end,
    is_dir = function(path)
      return vim.fn.isdirectory(path) == 1
    end,
    read_lines = function(path)
      local ok, lines = pcall(vim.fn.readfile, path)
      return ok and lines or {}
    end,
    list_java = function(dir)
      return vim.fn.glob(dir .. '/*.java', false, true)
    end,
    -- `vim.g.java_maven_fast = false` force l'usage de Maven pour tous les projets
    maven_fast = vim.g.java_maven_fast ~= false,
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
-- JAVA : détection automatique de la structure du projet
-- ==========================================================================
-- Ordre de priorité (le dossier le plus proche du fichier gagne) :
--   1. pom.xml                  → Maven   (mvnw si présent, sinon mvn)
--   2. build.gradle[.kts] / settings.gradle[.kts] → Gradle (gradlew sinon gradle)
--   3. .classpath (Eclipse)     → dossiers src / out / lib lus dans le fichier
--   4. sinon                    → javac « standard », racine des sources
--      déduite de la ligne `package` (src/, bin/ s'il existe, sinon out/)
-- ==========================================================================

local BUILD_FILES = {
  'pom.xml',
  'build.gradle',
  'build.gradle.kts',
  'settings.gradle',
  'settings.gradle.kts',
  '.classpath', -- projet Eclipse : après Maven/Gradle, qui gagnent au même niveau
}

--- Dossiers « de sources » usuels : la sortie est alors un dossier frère.
local SOURCE_DIRS = { src = true, source = true, sources = true, java = true }

local function path_sep(path)
  return path:find('\\', 1, true) and '\\' or '/'
end

local function join(dir, name)
  local last = dir:sub(-1)
  if last == '/' or last == '\\' then
    return dir .. name
  end
  return dir .. path_sep(dir) .. name
end

local function dirname(path)
  local up = path:match('^(.*)[/\\][^/\\]*$')
  if up == nil then
    return nil
  end
  if up == '' then
    return '/'
  end
  return up
end

local function basename(path)
  return path:match('([^/\\]*)$')
end

--- Remonte l'arborescence à la recherche du premier dossier contenant un des `names`.
local function find_up(dir, names, ctx)
  local current = dir
  for _ = 1, 20 do
    for _, name in ipairs(names) do
      if ctx.is_file(join(current, name)) then
        return current, name
      end
    end
    local up = dirname(current)
    if up == nil or up == current then
      break
    end
    current = up
  end
  return nil, nil
end

--- Extrait `package` et la présence d'une méthode main d'un source Java.
local function parse_java(lines)
  local pkg, has_main
  for index, line in ipairs(lines) do
    if index == 1 then
      line = line:gsub('^\239\187\191', '') -- BOM UTF-8
    end
    if not pkg then
      pkg = line:match('^%s*package%s+([%w_.]+)%s*;')
    end
    if line:find('static%s+void%s+main%s*%(') then
      has_main = true
    end
  end
  return pkg, has_main == true
end

--- Le projet Maven peut-il être compilé directement avec javac, sans lancer Maven ?
--- Oui s'il n'a AUCUNE dépendance d'exécution (seulement `test`), pas de parent,
--- pas de modules et pas de dossier de sources personnalisé : tout ce qui est
--- nécessaire se trouve alors dans src/main/java.
--- @param lines string[]  contenu de pom.xml
--- @return boolean
local function pom_is_simple(lines)
  local pom = table.concat(lines, '\n')
  pom = pom:gsub('<!%-%-.-%-%->', '') -- commentaires

  if
    pom:find('<parent>', 1, true)
    or pom:find('<modules>', 1, true)
    or pom:find('<sourceDirectory>', 1, true)
  then
    return false
  end

  -- Gestion de versions, plugins et profils : ce ne sont pas des dépendances du projet
  pom = pom:gsub('<dependencyManagement>.-</dependencyManagement>', '')
  pom = pom:gsub('<build>.-</build>', '')
  pom = pom:gsub('<profiles>.-</profiles>', '')

  for dependency in pom:gmatch('<dependency>(.-)</dependency>') do
    local scope = dependency:match('<scope>%s*(.-)%s*</scope>') or 'compile'
    if scope ~= 'test' then
      return false
    end
  end
  return true
end

--- `file` est-il dans le dossier `dir` ? (insensible à la casse sous Windows)
local function is_under(file, dir, windows)
  local normalized_file = file:gsub('\\', '/')
  local normalized_dir = dir:gsub('\\', '/')
  if windows then
    normalized_file, normalized_dir = normalized_file:lower(), normalized_dir:lower()
  end
  return normalized_file:sub(1, #normalized_dir + 1) == normalized_dir .. '/'
end

--- Entrées utiles d'un fichier .classpath Eclipse : dossiers source, dossier de
--- sortie et bibliothèques (.jar).
--- @param lines string[]
--- @return { sources: string[], output: string|nil, libs: string[] }
local function parse_classpath(lines)
  local entries = { sources = {}, output = nil, libs = {} }
  local text = table.concat(lines, '\n')

  for attributes in text:gmatch('<classpathentry%s+([^>]-)/?>') do
    local kind = attributes:match('kind="([^"]*)"')
    local path = attributes:match('path="([^"]*)"')
    if kind and path and path ~= '' then
      if kind == 'src' then
        table.insert(entries.sources, path)
      elseif kind == 'out' or kind == 'output' then
        entries.output = path
      elseif kind == 'lib' then
        table.insert(entries.libs, path)
      end
    end
  end
  return entries
end

--- Chemin d'une entrée .classpath : relatif au projet, ou absolu (lecteur Windows).
--- nil pour les références à un autre projet de l'espace de travail (« /AutreProjet »).
local function resolve_entry(root, entry)
  if entry:match('^%a:[/\\]') then
    return entry
  end
  local first = entry:sub(1, 1)
  if first == '/' or first == '\\' then
    return nil
  end
  return join(root, (entry:gsub('/', path_sep(root))))
end
--- @return CompilePlan|nil plan
--- @return string|nil err
local function plan_java(file, base, ctx)
  local dir = dirname(file) or '.'
  local class = basename(base)
  local pkg, has_main = parse_java(ctx.read_lines(file))
  local fqcn = pkg and (pkg .. '.' .. class) or class
  local quote = ctx.is_windows and quote_win or quote_posix

  local warn
  if not has_main then
    warn = 'Aucune méthode main dans ' .. class .. ' : compilation seule.'
  end

  --- Exécutable référencé par chemin (PowerShell exige l'opérateur d'appel &)
  local function exe_ref(path)
    if ctx.shell_kind == 'pwsh' then
      return '& ' .. quote(path)
    end
    return quote(path)
  end

  --- Wrapper du projet (mvnw / gradlew) en priorité, sinon la commande globale
  local function build_tool(root, wrapper, command)
    local wrapper_path = join(root, wrapper)
    if ctx.is_file(wrapper_path) then
      return exe_ref(wrapper_path)
    end
    if ctx.has(command) then
      return command
    end
    return nil
  end

  --- Compilation directe avec javac pour un projet Maven « simple ». Évite de
  --- démarrer Maven (JVM + plugins) : une fraction de seconde au lieu de plusieurs.
  --- Renvoie nil quand ce n'est pas possible : Maven prend alors le relais.
  local function maven_fast_plan(root)
    if ctx.maven_fast == false or not ctx.has('javac') then
      return nil
    end
    if has_main and not ctx.has('java') then
      return nil
    end

    local sources = join(join(join(root, 'src'), 'main'), 'java')
    if not is_under(file, sources, ctx.is_windows) then
      return nil
    end
    if not pom_is_simple(ctx.read_lines(join(root, 'pom.xml'))) then
      return nil
    end

    local classes = join(join(root, 'target'), 'classes')
    local resources = join(join(join(root, 'src'), 'main'), 'resources')
    local classpath = classes
    if ctx.is_dir(resources) then
      classpath = classes .. (ctx.is_windows and ';' or ':') .. resources
    end

    local plan = {
      title = 'Java (Maven → javac)',
      runner = 'native',
      compile = string.format(
        'javac -encoding UTF-8 -d %s -sourcepath %s %s',
        quote(classes),
        quote(sources),
        quote(file)
      ),
      warn = warn,
    }
    if has_main then
      plan.run = string.format('java -cp %s %s', quote(classpath), fqcn)
    end
    return plan
  end

  --- Projet Eclipse : les dossiers source, de sortie et les bibliothèques viennent
  --- du fichier .classpath. Renvoie nil si le fichier n'appartient à aucun dossier
  --- source déclaré (le mode « javac standard » prend alors le relais).
  local function eclipse_plan(root)
    if not ctx.has('javac') or (has_main and not ctx.has('java')) then
      return nil
    end

    local entries = parse_classpath(ctx.read_lines(join(root, '.classpath')))
    local sources, belongs = {}, false
    for _, entry in ipairs(entries.sources) do
      local source = resolve_entry(root, entry)
      if source then
        table.insert(sources, source)
        if is_under(file, source, ctx.is_windows) then
          belongs = true
        end
      end
    end
    if not belongs then
      return nil
    end

    local sep = ctx.is_windows and ';' or ':'
    local output = resolve_entry(root, entries.output or 'bin') or join(root, 'bin')
    local libs = {}
    for _, entry in ipairs(entries.libs) do
      local lib = resolve_entry(root, entry)
      if lib then
        table.insert(libs, lib)
      end
    end

    local compile = 'javac -encoding UTF-8 -d ' .. quote(output)
    if #libs > 0 then
      compile = compile .. ' -cp ' .. quote(table.concat(libs, sep))
    end
    compile = compile .. ' -sourcepath ' .. quote(table.concat(sources, sep)) .. ' ' .. quote(file)

    local plan = {
      title = 'Java (Eclipse)',
      runner = 'native',
      compile = compile,
      warn = warn,
    }
    if has_main then
      local classpath = { output }
      for _, lib in ipairs(libs) do
        table.insert(classpath, lib)
      end
      plan.run = string.format('java -cp %s %s', quote(table.concat(classpath, sep)), fqcn)
    end
    return plan
  end

  local root, marker = find_up(dir, BUILD_FILES, ctx)

  -- --- Maven ----------------------------------------------------------------
  if marker == 'pom.xml' then
    local fast = maven_fast_plan(root)
    if fast then
      return fast
    end

    local wrapper = ctx.is_windows and 'mvnw.cmd' or 'mvnw'
    local tool = build_tool(root, wrapper, ctx.has('mvnd') and 'mvnd' or 'mvn')
    if not tool then
      return nil, 'Maven introuvable (ni `mvnw` dans le projet, ni `mvn` dans le PATH).'
    end
    local pom = quote(join(root, 'pom.xml'))
    local plan = {
      title = 'Java (Maven)',
      runner = 'native',
      -- Un seul appel Maven : compile puis lance la classe (classpath complet)
      check = string.format('%s -q -f %s compile', tool, pom),
      warn = warn,
    }
    if has_main then
      plan.run = string.format(
        '%s -q -f %s compile exec:java %s',
        tool,
        pom,
        quote('-Dexec.mainClass=' .. fqcn)
      )
    end
    return plan
  end

  -- --- Eclipse (.classpath) ---------------------------------------------------
  if marker == '.classpath' then
    local eclipse = eclipse_plan(root)
    if eclipse then
      return eclipse
    end
  end

  -- --- Gradle ---------------------------------------------------------------
  if marker and marker ~= '.classpath' then
    local tool = build_tool(root, ctx.is_windows and 'gradlew.bat' or 'gradlew', 'gradle')
    if not tool then
      return nil, 'Gradle introuvable (ni `gradlew` dans le projet, ni `gradle` dans le PATH).'
    end
    if has_main and not ctx.has('java') then
      return nil, 'JDK introuvable (java).'
    end
    local classes = join(join(join(join(root, 'build'), 'classes'), 'java'), 'main')
    local plan = {
      title = 'Java (Gradle)',
      runner = 'native',
      compile = string.format('%s -q -p %s classes', tool, quote(root)),
      warn = warn,
    }
    if has_main then
      plan.run = string.format('java -cp %s %s', quote(classes), fqcn)
    end
    return plan
  end

  -- --- javac « standard » (sans outil de build) ------------------------------
  if not ctx.has('javac') then
    return nil, 'JDK introuvable (javac).'
  end
  if has_main and not ctx.has('java') then
    return nil, 'JDK introuvable (java).'
  end

  -- Racine des sources = dossier du fichier moins le chemin du package
  local srcroot = dir
  local matched = true
  if pkg then
    local pkg_path = pkg:gsub('%.', '/')
    local norm = dir:gsub('\\', '/')
    if ctx.is_windows then
      norm, pkg_path = norm:lower(), pkg_path:lower()
    end
    local tail = norm:sub(-#pkg_path)
    local before = norm:sub(-#pkg_path - 1, -#pkg_path - 1)
    if #dir > #pkg_path + 1 and tail == pkg_path and before == '/' then
      srcroot = dir:sub(1, #dir - #pkg_path - 1)
    else
      matched = false
    end
  end

  -- Sortie : bin/ (Eclipse) si présent, sinon out/ (IntelliJ), à la racine du projet
  local outroot = srcroot
  if SOURCE_DIRS[basename(srcroot):lower()] then
    outroot = dirname(srcroot) or srcroot
  end
  local outdir = join(outroot, 'out')
  if ctx.is_dir(join(outroot, 'bin')) then
    outdir = join(outroot, 'bin')
  end

  local compile = 'javac -encoding UTF-8 -d ' .. quote(outdir)
  if matched then
    compile = compile .. ' -sourcepath ' .. quote(srcroot) .. ' ' .. quote(file)
  else
    -- Le package ne correspond pas au dossier : javac ne retrouverait pas les
    -- classes voisines par -sourcepath, on compile donc tout le dossier.
    local siblings = ctx.list_java(dir)
    if #siblings == 0 then
      siblings = { file }
    end
    for _, sibling in ipairs(siblings) do
      compile = compile .. ' ' .. quote(sibling)
    end
    local note = 'Le package « '
      .. pkg
      .. ' » ne correspond pas au dossier : '
      .. 'tous les .java du dossier sont compilés.'
    warn = warn and (note .. ' ' .. warn) or note
  end

  local plan = {
    title = 'Java',
    runner = 'native',
    compile = compile,
    warn = warn,
  }
  if has_main then
    plan.run = string.format('java -cp %s %s', quote(outdir), fqcn)
  end
  return plan
end

-- ==========================================================================
-- PLAN
-- ==========================================================================

--- @class CompilePlan
--- @field title string
--- @field runner 'native'|'wsl'   où les commandes s'exécutent
--- @field compile? string         commande de compilation
--- @field run? string             commande d'exécution
--- @field check? string           « compilation seule » sans étape compile (Python, Maven)
--- @field warn? string            avertissement à afficher avant l'exécution

--- @param file string  chemin absolu du fichier source
--- @param ctx? table   { is_windows, is_macos, shell_kind, has, is_file, is_dir, ... }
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

  -- --- Java -----------------------------------------------------------------
  if ext == 'java' then
    return plan_java(file, base, ctx)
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
  if not compile and not run then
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
  local term_win = require('snacks').terminal.open(vim.o.shell, require('utils.terminal').WIN_OPTS)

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

  -- Sauvegarde du fichier courant uniquement (et non de tous les buffers).
  -- Avant plan() : certains plans (Java) relisent le source sur disque.
  vim.cmd('silent! update')

  local ctx = default_ctx()
  local plan, err = M.plan(file, ctx)
  if not plan then
    vim.notify(err or 'Impossible de construire la commande', vim.log.levels.ERROR)
    return
  end

  if plan.warn then
    vim.notify(plan.warn, vim.log.levels.WARN, { title = plan.title })
  end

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
vim.keymap.set('n', '<A-r>', function()
  compile_and_run(true)
end, { desc = 'Compiler & Exécuter' })
vim.keymap.set('n', '<F6>', function()
  compile_and_run(false)
end, { desc = 'Compiler uniquement' })

-- Depuis le mode Insertion : on en sort d'abord (Esc), puis le mapping Normal
-- s'exécute. (Un mapping direct en Insertion échouerait : `startinsert` est
-- ignoré quand on est déjà en Insertion, le terminal ne recevrait pas le focus.)
vim.keymap.set('i', '<A-r>', '<Esc><A-r>', {
  remap = true,
  desc = 'Compiler & Exécuter (depuis l’insertion)',
})
vim.keymap.set('i', '<F6>', '<Esc><F6>', {
  remap = true,
  desc = 'Compiler uniquement (depuis l’insertion)',
})

return M
