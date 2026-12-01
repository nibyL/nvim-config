-- ============================================================================
-- COMPILER TESTS
-- ============================================================================
-- plan() et compose() sont purs : on leur injecte un contexte factice
-- (OS, shell, binaires disponibles), sans dépendre de la machine de test.
-- ============================================================================
if not _G.describe then
  return
end

describe('tools.compiler', function()
  local compiler = require('tools.compiler')

  --- @param opts { win?: boolean, mac?: boolean, kind?: string, bins?: string[] }
  local function make_ctx(opts)
    local available = {}
    for _, bin in ipairs(opts.bins or {}) do
      available[bin] = true
    end
    return {
      is_windows = opts.win or false,
      is_macos = opts.mac or false,
      shell_kind = opts.kind or 'posix',
      has = function(bin)
        return available[bin] == true
      end,
    }
  end

  local function contains(haystack, needle)
    return haystack:find(needle, 1, true) ~= nil
  end

  it('module loads without error', function()
    local ok = pcall(require, 'tools.compiler')
    assert.is_true(ok)
  end)

  it('F5 keymap is registered', function()
    assert.is_not_equal('', vim.fn.maparg('<F5>', 'n'))
  end)

  it('F6 keymap is registered', function()
    assert.is_not_equal('', vim.fn.maparg('<F6>', 'n'))
  end)

  it('detects gcc or wsl for .c files', function()
    local has_gcc = vim.fn.executable('gcc') == 1
    local has_wsl = vim.fn.executable('wsl') == 1
    -- Au moins l'un des deux doit exister pour que la config soit utilisable
    if vim.fn.has('win32') == 1 then
      assert.is_true(has_gcc or has_wsl, 'Windows needs gcc or wsl for C')
    end
  end)

  describe('Linux / macOS (POSIX shell)', function()
    it('builds a native C plan with POSIX quoting', function()
      local plan = compiler.plan("/tmp/a b/it's.c", make_ctx({ bins = { 'gcc' } }))
      assert.are.equal('native', plan.runner)
      assert.are.equal(
        "gcc '/tmp/a b/it'\\''s.c' -o '/tmp/a b/it'\\''s' -Wall -Wextra",
        plan.compile
      )
      assert.are.equal("'/tmp/a b/it'\\''s'", plan.run)
    end)

    it('chains with && and never emits PowerShell syntax', function()
      local plan = compiler.plan('/tmp/main.c', make_ctx({ bins = { 'gcc' } }))
      local cmd = compiler.compose(plan, true, 'posix')
      assert.is_true(contains(cmd, ' && '))
      assert.is_false(contains(cmd, 'LASTEXITCODE'))
      assert.is_false(contains(cmd, 'Write-Host'))
    end)

    it('falls back to clang when gcc is absent', function()
      local plan = compiler.plan('/tmp/main.c', make_ctx({ bins = { 'clang' } }))
      assert.are.equal('CLANG', plan.title)
    end)

    it('compile-only does not run the program', function()
      local plan = compiler.plan('/tmp/main.c', make_ctx({ bins = { 'gcc' } }))
      local cmd = compiler.compose(plan, false, 'posix')
      assert.is_false(contains(cmd, ' && '))
      assert.is_true(contains(cmd, 'Compilation terminée'))
    end)

    it('rejects ASM on macOS', function()
      local ctx = make_ctx({ mac = true, bins = { 'nasm', 'ld' } })
      local plan, err = compiler.plan('/tmp/a.asm', ctx)
      assert.is_nil(plan)
      assert.is_truthy(err)
    end)

    it('builds an ELF NASM plan on Linux', function()
      local plan = compiler.plan('/tmp/a.asm', make_ctx({ bins = { 'nasm', 'ld' } }))
      assert.is_true(contains(plan.compile, "nasm -f elf64 '/tmp/a.asm' -o '/tmp/a.o'"))
    end)
  end)

  describe('Windows (PowerShell)', function()
    local win_pwsh = { win = true, kind = 'pwsh' }

    it('builds a native gcc plan with Windows quoting', function()
      local ctx = make_ctx({ win = true, kind = 'pwsh', bins = { 'gcc' } })
      local plan = compiler.plan('C:\\Users\\me\\main.c', ctx)
      assert.are.equal(
        'gcc "C:\\Users\\me\\main.c" -o "C:\\Users\\me\\main" -Wall -Wextra',
        plan.compile
      )
      assert.are.equal('cmd.exe /c "C:\\Users\\me\\main"', plan.run)
    end)

    it('chains with $LASTEXITCODE and a real newline marker', function()
      local ctx = make_ctx({ win = true, kind = 'pwsh', bins = { 'gcc' } })
      local cmd = compiler.compose(compiler.plan('C:\\x\\main.c', ctx), true, 'pwsh')
      assert.is_true(contains(cmd, '; if ($LASTEXITCODE -eq 0) {'))
      assert.is_true(contains(cmd, 'Write-Host "`n--- [Terminé] ---"'))
    end)

    it('falls back to WSL with /mnt paths and a single-quoted bash -c', function()
      win_pwsh.bins = { 'wsl' }
      local plan = compiler.plan('C:\\Users\\me\\main.cpp', make_ctx(win_pwsh))
      assert.are.equal('wsl', plan.runner)
      assert.are.equal('G++ (WSL)', plan.title)
      assert.is_true(contains(plan.compile, "'/mnt/c/Users/me/main.cpp'"))

      local cmd = compiler.compose(plan, true, 'pwsh')
      assert.are.equal("wsl.exe bash -c '", cmd:sub(1, 17))
      assert.is_false(contains(cmd, '"'))
    end)

    it('uses python3 when python is absent', function()
      local plan = compiler.plan('C:\\s.py', make_ctx({ win = true, bins = { 'python3' } }))
      assert.are.equal('python3 "C:\\s.py"', plan.run)
    end)

    it('assembles with nasm on Windows without trying to run', function()
      local plan = compiler.plan('C:\\a.asm', make_ctx({ win = true, bins = { 'nasm' } }))
      assert.is_nil(plan.run)
    end)
  end)

  describe('Python', function()
    it('F6 only byte-compiles, F5 runs', function()
      local plan = compiler.plan('/h/s.py', make_ctx({ bins = { 'python3' } }))
      assert.is_true(contains(compiler.compose(plan, false, 'posix'), "-m py_compile '/h/s.py'"))
      assert.is_true(contains(compiler.compose(plan, true, 'posix'), "python3 '/h/s.py'"))
    end)

    it('reports a missing interpreter', function()
      local plan, err = compiler.plan('/h/s.py', make_ctx({}))
      assert.is_nil(plan)
      assert.is_truthy(err:find('Python', 1, true))
    end)
  end)

  describe('unsupported input', function()
    it('rejects unknown extensions and extension-less files', function()
      local ctx = make_ctx({ bins = { 'gcc' } })
      assert.is_nil((compiler.plan('/h/readme.txt', ctx)))
      assert.is_nil((compiler.plan('/h/Makefile', ctx)))
    end)

    it('reports a missing C compiler', function()
      local plan, err = compiler.plan('/h/a.c', make_ctx({}))
      assert.is_nil(plan)
      assert.is_truthy(err:find('Compilateur', 1, true))
    end)
  end)
end)
