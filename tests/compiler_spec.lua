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

  it('Alt+R keymap is registered', function()
    assert.is_not_equal('', vim.fn.maparg('<A-r>', 'n'))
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
    it('F6 only byte-compiles, Alt+R runs', function()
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

  describe('Java', function()
    --- Contexte factice avec « système de fichiers »
    local function java_ctx(o)
      local files, dirs = {}, {}
      for _, f in ipairs(o.files or {}) do
        files[f] = true
      end
      for _, d in ipairs(o.dirs or {}) do
        dirs[d] = true
      end
      local ctx = make_ctx({ win = o.win, kind = o.kind, bins = o.bins })
      ctx.is_file = function(path)
        return files[path] == true
      end
      ctx.is_dir = function(path)
        return dirs[path] == true
      end
      ctx.read_lines = function(path)
        if o.contents and o.contents[path] then
          return o.contents[path]
        end
        return o.source
      end
      ctx.maven_fast = o.maven_fast
      ctx.list_java = function()
        return o.siblings or {}
      end
      return ctx
    end

    local function program(pkg, class)
      local lines = {}
      if pkg then
        table.insert(lines, 'package ' .. pkg .. ';')
      end
      table.insert(lines, 'public class ' .. class .. ' {')
      table.insert(lines, '  public static void main(String args[]) {')
      table.insert(lines, '  }')
      table.insert(lines, '}')
      return lines
    end

    local JDK = { 'javac', 'java' }

    it('plain: derives the source root from the package line (src/ layout)', function()
      local ctx = java_ctx({ bins = JDK, source = program('metier', 'TestCompte') })
      local plan = compiler.plan('/p/src/metier/TestCompte.java', ctx)
      assert.are.equal('Java', plan.title)
      assert.are.equal(
        "javac -encoding UTF-8 -d '/p/out' -sourcepath '/p/src' '/p/src/metier/TestCompte.java'",
        plan.compile
      )
      assert.are.equal("java -cp '/p/out' metier.TestCompte", plan.run)
    end)

    it('plain: uses bin/ when it exists (Eclipse layout)', function()
      local ctx = java_ctx({ bins = JDK, dirs = { '/p/bin' }, source = program('a', 'M') })
      local plan = compiler.plan('/p/src/a/M.java', ctx)
      assert.is_true(contains(plan.compile, "-d '/p/bin'"))
      assert.are.equal("java -cp '/p/bin' a.M", plan.run)
    end)

    it('plain: default package compiles from the file directory', function()
      local ctx = java_ctx({ bins = JDK, source = program(nil, 'Main') })
      local plan = compiler.plan('/w/Main.java', ctx)
      assert.is_true(contains(plan.compile, "-sourcepath '/w' '/w/Main.java'"))
      assert.are.equal("java -cp '/w/out' Main", plan.run)
    end)

    it('plain: package that does not match the folder compiles the whole folder', function()
      local ctx = java_ctx({
        bins = JDK,
        source = program('metier', 'TestCompte'),
        siblings = { '/w/Compte.java', '/w/TestCompte.java' },
      })
      local plan = compiler.plan('/w/TestCompte.java', ctx)
      assert.is_true(contains(plan.compile, "'/w/Compte.java' '/w/TestCompte.java'"))
      assert.is_false(contains(plan.compile, '-sourcepath'))
      assert.are.equal("java -cp '/w/out' metier.TestCompte", plan.run)
      assert.is_truthy(plan.warn)
    end)

    it('plain on Windows: quoting, backslashes and case-insensitive package match', function()
      local ctx = java_ctx({
        win = true,
        kind = 'pwsh',
        bins = JDK,
        source = program('metier', 'T'),
      })
      local plan = compiler.plan('C:\\w\\src\\Metier\\T.java', ctx)
      local expected = table.concat({
        'javac -encoding UTF-8 -d "C:\\w\\out"',
        '-sourcepath "C:\\w\\src"',
        '"C:\\w\\src\\Metier\\T.java"',
      }, ' ')
      assert.are.equal(expected, plan.compile)
      assert.are.equal('java -cp "C:\\w\\out" metier.T', plan.run)
    end)

    it('a class without main is only compiled (Alt+R never fails at runtime)', function()
      local source = { 'package a;', 'public class Compte {', '}' }
      local plan = compiler.plan('/p/src/a/Compte.java', java_ctx({ bins = JDK, source = source }))
      assert.is_nil(plan.run)
      assert.is_true(contains(plan.warn, 'main'))
      assert.are.equal(
        compiler.compose(plan, true, 'posix'),
        compiler.compose(plan, false, 'posix')
      )
    end)

    it('ignores a UTF-8 BOM before the package line', function()
      local source = program('x', 'X')
      source[1] = '\239\187\191' .. source[1]
      local plan = compiler.plan('/p/src/x/X.java', java_ctx({ bins = JDK, source = source }))
      assert.are.equal("java -cp '/p/out' x.X", plan.run)
    end)

    it('reports a missing JDK', function()
      local ctx = java_ctx({ bins = {}, source = program(nil, 'Main') })
      local plan, err = compiler.plan('/w/Main.java', ctx)
      assert.is_nil(plan)
      assert.is_true(contains(err, 'javac'))
    end)

    it('maven: finds pom.xml in a parent folder and runs exec:java in one call', function()
      local ctx = java_ctx({
        maven_fast = false,
        bins = { 'mvn' },
        files = { '/m/pom.xml' },
        source = program('app', 'Hello'),
      })
      local plan = compiler.plan('/m/src/main/java/app/Hello.java', ctx)
      assert.are.equal('Java (Maven)', plan.title)
      assert.are.equal(
        "mvn -q -f '/m/pom.xml' compile exec:java '-Dexec.mainClass=app.Hello'",
        plan.run
      )
      assert.are.equal("mvn -q -f '/m/pom.xml' compile", plan.check)
      assert.is_true(contains(compiler.compose(plan, true, 'posix'), 'exec:java'))
      assert.are.equal(
        "mvn -q -f '/m/pom.xml' compile ; printf '\\n--- [Compilation terminée] ---\\n'",
        compiler.compose(plan, false, 'posix')
      )
    end)

    it('maven: prefers the project wrapper (mvnw) over the global mvn', function()
      local ctx = java_ctx({
        bins = { 'mvn' },
        files = { '/m/pom.xml', '/m/mvnw' },
        source = program(nil, 'App'),
      })
      local plan = compiler.plan('/m/App.java', ctx)
      assert.are.equal("'/m/mvnw' -q", plan.check:sub(1, 12))
    end)

    it('maven on Windows/PowerShell: wrapper is called with the & operator', function()
      local ctx = java_ctx({
        win = true,
        kind = 'pwsh',
        files = { 'C:\\m\\pom.xml', 'C:\\m\\mvnw.cmd' },
        source = program(nil, 'App'),
      })
      local plan = compiler.plan('C:\\m\\src\\App.java', ctx)
      local prefix = '& "C:\\m\\mvnw.cmd" -q -f "C:\\m\\pom.xml" compile exec:java'
      assert.are.equal(prefix, plan.run:sub(1, #prefix))
      assert.is_true(contains(plan.run, '"-Dexec.mainClass=App"'))
    end)

    it('maven: reports a missing tool', function()
      local ctx = java_ctx({ files = { '/m/pom.xml' }, source = program(nil, 'App') })
      local plan, err = compiler.plan('/m/App.java', ctx)
      assert.is_nil(plan)
      assert.is_true(contains(err, 'Maven'))
    end)

    it('gradle: compiles with gradle and runs from build/classes/java/main', function()
      local ctx = java_ctx({
        bins = { 'gradle', 'java' },
        files = { '/g/build.gradle.kts' },
        source = program('app', 'Hello'),
      })
      local plan = compiler.plan('/g/src/main/java/app/Hello.java', ctx)
      assert.are.equal('Java (Gradle)', plan.title)
      assert.are.equal("gradle -q -p '/g' classes", plan.compile)
      assert.are.equal("java -cp '/g/build/classes/java/main' app.Hello", plan.run)
    end)

    it('the nearest build file wins (pom.xml in a deeper module)', function()
      local ctx = java_ctx({
        bins = { 'mvn', 'gradle', 'java' },
        files = { '/r/build.gradle', '/r/mod/pom.xml' },
        source = program(nil, 'App'),
      })
      assert.are.equal('Java (Maven)', compiler.plan('/r/mod/src/App.java', ctx).title)
    end)

    describe('maven fast path (javac instead of Maven)', function()
      local HELLO = '/m/src/main/java/app/Hello.java'

      local function pom(...)
        local lines = { '<project>' }
        for _, line in ipairs({ ... }) do
          table.insert(lines, line)
        end
        table.insert(lines, '</project>')
        return lines
      end

      local JUNIT = '<dependency><artifactId>junit</artifactId><scope>test</scope></dependency>'
      local LIBRARY = '<dependency><groupId>g</groupId><artifactId>lib</artifactId></dependency>'

      local function maven_ctx(pom_lines, extra)
        local options = {
          bins = { 'javac', 'java', 'mvn' },
          files = { '/m/pom.xml' },
          source = program('app', 'Hello'),
          contents = { ['/m/pom.xml'] = pom_lines },
        }
        for key, value in pairs(extra or {}) do
          options[key] = value
        end
        return java_ctx(options)
      end

      it('compiles with javac when the pom only has test dependencies', function()
        local lines = pom('<dependencies>', JUNIT, '</dependencies>')
        local plan = compiler.plan(HELLO, maven_ctx(lines))
        assert.are.equal('Java (Maven → javac)', plan.title)
        local expected = table.concat({
          "javac -encoding UTF-8 -d '/m/target/classes'",
          "-sourcepath '/m/src/main/java'",
          "'/m/src/main/java/app/Hello.java'",
        }, ' ')
        assert.are.equal(expected, plan.compile)
        assert.are.equal("java -cp '/m/target/classes' app.Hello", plan.run)
      end)

      it('works without any dependency, and ignores commented ones', function()
        local commented = pom('<!-- ', LIBRARY, ' -->')
        assert.are.equal('Java (Maven → javac)', compiler.plan(HELLO, maven_ctx(commented)).title)
        assert.are.equal('Java (Maven → javac)', compiler.plan(HELLO, maven_ctx(pom())).title)
      end)

      it('ignores dependencyManagement and plugin dependencies', function()
        local managed = '<dependencyManagement><dependencies>%s</dependencies>'
          .. '</dependencyManagement>'
        local in_plugin = '<build><plugins><plugin><dependencies>%s</dependencies>'
          .. '</plugin></plugins></build>'
        local lines = pom(managed:format(LIBRARY), in_plugin:format(LIBRARY))
        assert.are.equal('Java (Maven → javac)', compiler.plan(HELLO, maven_ctx(lines)).title)
      end)

      it('adds src/main/resources to the classpath when it exists', function()
        local ctx = maven_ctx(pom(), { dirs = { '/m/src/main/resources' } })
        local plan = compiler.plan(HELLO, ctx)
        assert.are.equal("java -cp '/m/target/classes:/m/src/main/resources' app.Hello", plan.run)
      end)

      it('uses ; as classpath separator and Windows quoting on Windows', function()
        local ctx = java_ctx({
          win = true,
          kind = 'pwsh',
          bins = { 'javac', 'java' },
          files = { 'C:\\m\\pom.xml' },
          dirs = { 'C:\\m\\src\\main\\resources' },
          source = program('app', 'Hello'),
          contents = { ['C:\\m\\pom.xml'] = pom() },
        })
        local plan = compiler.plan('C:\\m\\src\\main\\java\\app\\Hello.java', ctx)
        assert.are.equal(
          'java -cp "C:\\m\\target\\classes;C:\\m\\src\\main\\resources" app.Hello',
          plan.run
        )
      end)

      it('falls back to Maven for compile, runtime or provided dependencies', function()
        for _, scope in ipairs({ '', '<scope>compile</scope>', '<scope>runtime</scope>' }) do
          local dependency = '<dependency><artifactId>lib</artifactId>' .. scope .. '</dependency>'
          local lines = pom('<dependencies>', dependency, '</dependencies>')
          assert.are.equal('Java (Maven)', compiler.plan(HELLO, maven_ctx(lines)).title, scope)
        end
      end)

      it('falls back to Maven with a parent pom, modules or custom sources', function()
        for _, tag in ipairs({
          '<parent><artifactId>boot</artifactId></parent>',
          '<modules><module>a</module></modules>',
          '<build><sourceDirectory>custom</sourceDirectory></build>',
        }) do
          assert.are.equal('Java (Maven)', compiler.plan(HELLO, maven_ctx(pom(tag))).title, tag)
        end
      end)

      it('falls back to Maven outside src/main/java', function()
        local plan = compiler.plan('/m/src/test/java/app/HelloTest.java', maven_ctx(pom()))
        assert.are.equal('Java (Maven)', plan.title)
      end)

      it('falls back to Maven when javac is missing or the switch is off', function()
        local without_javac = maven_ctx(pom(), { bins = { 'java', 'mvn' } })
        assert.are.equal('Java (Maven)', compiler.plan(HELLO, without_javac).title)
        local switched_off = maven_ctx(pom(), { maven_fast = false })
        assert.are.equal('Java (Maven)', compiler.plan(HELLO, switched_off).title)
      end)

      it('does not need Maven installed for a simple project', function()
        local plan = compiler.plan(HELLO, maven_ctx(pom(), { bins = { 'javac', 'java' } }))
        assert.are.equal('Java (Maven → javac)', plan.title)
      end)

      it('prefers mvnd over mvn when Maven is still needed', function()
        local ctx = maven_ctx(pom(LIBRARY), { bins = { 'javac', 'java', 'mvn', 'mvnd' } })
        local plan = compiler.plan(HELLO, ctx)
        assert.are.equal('mvnd -q', plan.check:sub(1, 7))
      end)
    end)
    describe('eclipse projects (.classpath)', function()
      local CLASSPATH = {
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<classpath>',
        '  <classpathentry kind="con" path="org.eclipse.jdt.launching.JRE_CONTAINER"/>',
        '  <classpathentry kind="src" path="src"/>',
        '  <classpathentry kind="out" path="bin"/>',
        '</classpath>',
      }

      local function eclipse_ctx(lines, extra)
        local options = {
          bins = { 'javac', 'java' },
          files = { '/e/.classpath' },
          source = program(nil, 'Segment'),
          contents = { ['/e/.classpath'] = lines },
        }
        for key, value in pairs(extra or {}) do
          options[key] = value
        end
        return java_ctx(options)
      end

      it('uses the source and output folders declared in .classpath', function()
        local plan = compiler.plan('/e/src/Segment.java', eclipse_ctx(CLASSPATH))
        assert.are.equal('Java (Eclipse)', plan.title)
        local expected = table.concat({
          "javac -encoding UTF-8 -d '/e/bin'",
          "-sourcepath '/e/src'",
          "'/e/src/Segment.java'",
        }, ' ')
        assert.are.equal(expected, plan.compile)
        assert.are.equal("java -cp '/e/bin' Segment", plan.run)
      end)

      it('creates bin/ even when it does not exist yet (not out/)', function()
        local ctx = eclipse_ctx(CLASSPATH, { dirs = {} })
        assert.is_true(contains(compiler.plan('/e/src/Segment.java', ctx).compile, "-d '/e/bin'"))
      end)

      it('understands kind="output" and defaults to bin/', function()
        local lines = {
          '<classpath>',
          '<classpathentry kind="src" path="src"/>',
          '<classpathentry kind="output" path="classes"/>',
          '</classpath>',
        }
        local plan = compiler.plan('/e/src/Segment.java', eclipse_ctx(lines))
        assert.is_true(contains(plan.compile, "-d '/e/classes'"))

        local without_output = { '<classpath><classpathentry kind="src" path="src"/></classpath>' }
        plan = compiler.plan('/e/src/Segment.java', eclipse_ctx(without_output))
        assert.is_true(contains(plan.compile, "-d '/e/bin'"))
      end)

      it('takes the package from the source and keeps the declared folders', function()
        local ctx = eclipse_ctx(CLASSPATH, { source = program('metier', 'T') })
        local plan = compiler.plan('/e/src/metier/T.java', ctx)
        assert.are.equal("java -cp '/e/bin' metier.T", plan.run)
        assert.is_true(contains(plan.compile, "-sourcepath '/e/src'"))
      end)

      it('adds lib entries (.jar) to both javac and java classpaths', function()
        local lines = {
          '<classpath>',
          '<classpathentry kind="src" path="src"/>',
          '<classpathentry kind="lib" path="lib/gson.jar"/>',
          '<classpathentry kind="out" path="bin"/>',
          '</classpath>',
        }
        local plan = compiler.plan('/e/src/Segment.java', eclipse_ctx(lines))
        assert.is_true(contains(plan.compile, "-cp '/e/lib/gson.jar'"))
        assert.are.equal("java -cp '/e/bin:/e/lib/gson.jar' Segment", plan.run)
      end)

      it('supports several source folders', function()
        local lines = {
          '<classpath>',
          '<classpathentry kind="src" path="src"/>',
          '<classpathentry kind="src" path="test"/>',
          '<classpathentry kind="out" path="bin"/>',
          '</classpath>',
        }
        local plan = compiler.plan('/e/test/SegmentTest.java', eclipse_ctx(lines))
        assert.is_true(contains(plan.compile, "-sourcepath '/e/src:/e/test'"))
      end)

      it('ignores references to other workspace projects', function()
        local lines = {
          '<classpath>',
          '<classpathentry kind="src" path="/OtherProject"/>',
          '<classpathentry kind="src" path="src"/>',
          '</classpath>',
        }
        local plan = compiler.plan('/e/src/Segment.java', eclipse_ctx(lines))
        assert.is_true(contains(plan.compile, "-sourcepath '/e/src' "))
      end)

      it('falls back to plain javac when the file is outside every source folder', function()
        local ctx = eclipse_ctx(CLASSPATH, { source = program(nil, 'Tool') })
        assert.are.equal('Java', compiler.plan('/e/scripts/Tool.java', ctx).title)
      end)

      it('Maven wins over .classpath at the same level', function()
        local ctx = eclipse_ctx(CLASSPATH, {
          files = { '/e/.classpath', '/e/pom.xml' },
          bins = { 'javac', 'java', 'mvn' },
        })
        assert.are.equal('Java (Maven)', compiler.plan('/e/src/Segment.java', ctx).title)
      end)

      it('uses ; and Windows quoting on Windows', function()
        local lines = {
          '<classpath>',
          '<classpathentry kind="src" path="src"/>',
          '<classpathentry kind="lib" path="lib/gson.jar"/>',
          '<classpathentry kind="out" path="bin"/>',
          '</classpath>',
        }
        local ctx = java_ctx({
          win = true,
          kind = 'pwsh',
          bins = { 'javac', 'java' },
          files = { 'C:\\e\\.classpath' },
          source = program(nil, 'Segment'),
          contents = { ['C:\\e\\.classpath'] = lines },
        })
        local plan = compiler.plan('C:\\e\\src\\Segment.java', ctx)
        assert.are.equal('java -cp "C:\\e\\bin;C:\\e\\lib\\gson.jar" Segment', plan.run)
      end)
    end)
  end)
end)
