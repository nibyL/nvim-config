# Architecture

This configuration follows a **modular, criticality-tiered architecture**.

---

## Module loading order

`init.lua` loads modules in four tiers:

### Tier 1 — Core (required, fatal)
- `core.options` — Leader key, Neovim options and environment setup
- `core.keymaps` — All global keymaps (declarative; logic lives in `utils.pickers` / `utils.theme`)
- `core.autocmds` — General autocommands
- `core.statusline` — Native statusline (`render()` called through `v:lua`)
- `core.on_demand` — Event-driven plugin loading

If any of these fails, Neovim **refuses to start** and writes the error to `stdpath('log')/startup.log`
(the directory is created if it does not exist yet).

### Tier 2 — Plugins (warn)
Each module returns a `setup` function that `init.lua` runs through `safe.call`.
- `plugins.init` — Installs the **immediate** plugins via `vim.pack` (Snacks, Treesitter, themes, blink, lspconfig, leap)
- `plugins.ui` — Snacks + colorscheme (immediate); gitsigns, quicker, autopairs (lazy)
- `plugins.diagnostics` — Native diagnostic signs; tiny-inline-diagnostic (lazy)
- `plugins.treesitter` — Syntax highlighting and folding
- `plugins.blink` — Completion engine (immediate)

If any fails, Neovim starts with an error notification and records it in `:checkhealth monprofil`.

### Tier 3 — LSP (required, fatal)
- `lsp` — LSP configuration. blink.cmp is loaded **before** it, so the LSP capabilities are
  computed synchronously. If blink is unavailable, the default Neovim capabilities are used and
  `:checkhealth monprofil` reports the degradation.

### Tier 4 — Tools (optional)
- `tools.autosave` — Autosave after inactivity (`:AutosaveToggle`)
- `tools.compiler` — Alt+R / F6 compilation
- `tools.leap` — Leap motion
- `tools.pandoc` — Markdown preview
- `tools.tabline` — Native tabline: one clickable tab per listed buffer (`Alt+1…9`, `Alt+0`, `:Tab N`, close-all)

If any fails, Neovim starts without that feature.

`init.lua` also calls `utils.directory_history.setup()` at startup so that every visited directory
is recorded, not only those visited after the first use of the picker.

---

## Lazy loading (`core/on_demand.lua`)

```lua
require('core.on_demand').on('BufReadPost', { 'https://github.com/x/y' }, {
  name = 'y',
  setup = function() require('y').setup({}) end,
})
```

On the first matching event the plugin is added with `vim.pack.add`, **then** `setup` runs (never
before: a `require` on a plugin that is not yet on the runtimepath fails), then the event is
replayed on the current buffer so the plugin sees the event it "missed" (`replay = false` to skip).

- A failing `vim.pack.add` is recorded and retried at the next event (3 attempts max).
- A failing `setup` is recorded through `safe.call`; the plugin stays loaded.
- `on_demand.status()` feeds the "Lazy Loading" section of `:checkhealth monprofil`.

Why is blink.cmp **not** lazy? The LSP needs its capabilities when servers are enabled, so lazy
loading it gained nothing and required a timing workaround.

---

## Utils layer

`lua/utils/` provides reusable helpers:

| Module | Purpose |
|---|---|
| `safe` | Safe module loading (`require`, `call`, `fail`) with strict fail-fast contract |
| `notify` | Uniform notifications with 5s dedup window |
| `env` | Cross-platform environment detection (OS, shell, fd excludes, PATH, temp dir) |
| `theme` | Persistent colorscheme (load at startup, picker, save) |
| `pickers` | Snacks pickers (project files, grep, disk-wide search) |
| `health` | Custom `:checkhealth` implementation |
| `directory_history` | Persistent directory history (`setup()`, `list()`, `pick()`) |
| `blank_line` | `<CR>` in normal mode: blank line below, indentation applied on the next insert (lazy-loaded) |
| `multicursor` | multicursor.nvim loader: installs and configures the plugin on first use; every call is guarded |
| `completion` | Completion accept in `replace` mode (VS Code `insertMode`): replaces the rest of the word; `vim.g.suggest_insert_mode = 'insert'` to disable |
---

## Strict fail-fast contract

`utils/safe.lua` exposes `safe.require(module, { mode = ... })` with three modes:

- **`fatal`**: if the module fails to load, Neovim prints a message, writes to `startup.log`, and exits via `cq`.
- **`warn`**: if the module fails, an error is logged and recorded, but Neovim continues.
- **`optional`**: if the module fails, a warning is logged and Neovim continues.

**Default** is `warn`. A required module must be explicitly marked `fatal`.

`safe.call(name, fn)` isolates a `setup` and records its failure; `safe.fail(name, err)` records a
failure that is already known. Both are listed by `:checkhealth monprofil`.

---

## Environment portability

`utils/env.lua` handles **all** cross-platform differences:
- Detects OS (Windows, Linux, macOS, WSL)
- Configures the shell (`pwsh` on Windows when available, `$SHELL` elsewhere) and exposes it through
  `env.get_shell()` / `env.shell_kind()` (`'pwsh' | 'cmd' | 'posix'`)
- Relocates the temp directory on Windows **only if** the current one contains spaces
- Detects `clang` for Treesitter
- Adds custom paths to `PATH` (without duplicates)
- Provides per-OS `fd` exclusion patterns (`env.get_fd_excludes()`)

**No other file hardcodes a shell name or an OS-specific path**, apart from the candidate lists in
`health.lua` (documented as such). Terminals use `vim.o.shell`.

---

## Compilation (Alt+R / F6)

`tools/compiler.lua` is split into two **pure** functions and some glue:

- `plan(file, ctx)` decides what to compile/run and where (native or WSL);
- `compose(plan, run_after, shell_kind)` builds the final command line for the terminal's shell
  (PowerShell, cmd.exe or POSIX);
- the glue reuses a visible shell terminal (never a lazygit one) or opens a Snacks terminal.

Behaviour:
- **C / C++**: native `gcc`/`g++` if available (`cc`/`clang` as fallbacks on Linux/macOS), otherwise WSL on Windows.
  Programs run through `cmd.exe /c` on native Windows (to preserve interactivity).
- **ASM**: `nasm -f elf64` + `ld` on Linux or through WSL; assemble-only with native `nasm` on Windows.
- **Python**: `python3`/`python`. Alt+R runs the script, F6 only byte-compiles it.
- **Java**: nearest build file wins: pom.xml → Maven (mvnw/mvn, exec:java), build.gradle(.kts) → Gradle (gradlew/gradle), otherwise javac with the source root deduced from the package line (out/ or bin/). A class without main is only compiled. Maven projects with only test dependencies, no parent/modules and sources in src/main/java bypass Maven (javac → target/classes) for speed; otherwise mvnd/mvnw/mvn + exec:java.

---


## Tabline (`tools/tabline.lua`)

A native tabline (no plugin), in the same spirit as the statusline: `render()` is called through
`%!v:lua` and wrapped in a `pcall`.

- One tab per **listed buffer**, in the same order as `H` / `L` (`:bnext` / `:bprevious`).
- `labels`, `item_width` and `window` are **pure** functions (tested without Neovim state):
  duplicate names get their parent folder, and when tabs overflow a sliding window keeps the
  current tab visible with `‹` / `›` markers.
- Native Neovim tab pages still work; a `TAB n/m` indicator appears when there is more than one.
- Mouse: each tab is a clickable region (`%N@v:lua.UserTabline.click@ … %X`). Neovim calls the
  handler **by name**, which is why `UserTabline` is a global (declared for luacheck).
- Tabs always open in an **editing window**: if the focus is in the explorer, a picker or a
  terminal, the focus first moves to a normal window.
- It lives in `tools/` (optional tier): a rendering failure must never prevent editing.

## Design decisions

### Why `vim.pack` instead of lazy.nvim?

Neovim 0.12+ ships with a native plugin manager (`vim.pack`). Using it means:
- Zero external dependencies for plugin management
- Less code to maintain
- Native performance

### Why native statusline instead of lualine?

- No plugin dependency
- Full control over styling
- Cheap to render: diagnostics are cached and no LSP request is made. A Lua function is still
  called on each redraw (through `%!v:lua`), which is why `render()` is wrapped in a `pcall`.

### Why no `<leader>` keymap in terminal mode?

`<Space>` is the leader. A terminal-mode mapping starting with it makes Neovim wait for
`timeoutlen` before sending **every** space typed in the shell. Terminal actions use `<A-t>` and
`<A-q>` instead (a test guards against regressions).

### Why custom health check?

- Detects missing binaries specific to this config
- Checks Windows-specific paths (WindowsApps, LLVM)
- Documents the environment
- Centralizes all failure registries (`safe.get_failures()`, `safe.get_setup_failures()`) and the lazy-load registry

### Why relocate the temp directory on Windows?

When the user path contains spaces (`HP ELITE BOOK`), several plugins break while parsing paths.
Only in that case, `C:\Temp\NvimTemp` is used instead of `%TEMP%`.

---

## Testing

The test suite (`tests/`) uses **plenary.nvim**; `minimal_init.lua` loads the core without plugins.
Specs cover keymaps (including the "no leader in terminal mode" guard), options, autocmds, utils,
environment detection, `safe` (including the fatal path in a child process), lazy loading
(`on_demand_spec.lua`, with `vim.pack.add` stubbed), the compiler's pure functions, autosave and the statusline.

CI (`.github/workflows/ci.yml`) runs stylua + luacheck, then the specs on Ubuntu, Windows and macOS
with Neovim nightly and stable. Run locally with `make test`; `make check` verifies formatting and lint.
