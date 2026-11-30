# Architecture

This configuration follows a **modular, criticality-tiered architecture**.

---

## Module loading order

`init.lua` loads modules in four tiers:

### Tier 1 — Core (required, fatal)
- `core.options` — Neovim options and environment setup
- `core.keymaps` — All keymaps
- `core.autocmds` — Autocommands
- `core.statusline` — Native statusline
- `core.on_demand` — Event-driven plugin loading

If any of these fails, Neovim **refuses to start** and writes the error to `stdpath('log')/startup.log`.

### Tier 2 — Plugins (warn)
- `plugins.init` — Plugin installation via `vim.pack`
- `plugins.ui` — UI plugins (Snacks, gitsigns, etc.)
- `plugins.diagnostics` — Diagnostic display
- `plugins.treesitter` — Syntax highlighting
- `plugins.blink` — Completion engine

If any fails, Neovim starts with a warning and records the error in `:checkhealth monprofil`.

### Tier 3 — LSP (required, fatal)
- `lsp` — LSP configuration

If this module fails to load, Neovim refuses to start.

At runtime it behaves as follows:
- It uses the `blink.cmp` capabilities when available. If `blink.cmp` is not loaded
  within 2 s, it falls back to the default capabilities (state exposed in
  `vim.g._blink_state`, visible in `:checkhealth monprofil`).
- Servers come from `lsp/registry.lua`. A server whose binary is not found is
  **skipped** (listed in `:checkhealth monprofil`).
- Per-server overrides live in `lua/lsp/<name>.lua` and are **optional**
  (`lsp/overrides.lua`): a server without an override file uses its default
  configuration, which is not an error. Only an override that exists but fails
  to load is recorded as a setup failure.

### Tier 4 — Tools (optional)
- `tools.autosave` — Autosave after inactivity
- `tools.compiler` — F5/F6 compilation
- `tools.leap` — Leap motion
- `tools.pandoc` — Markdown preview

If any fails, Neovim starts without that feature.

---

## Utils layer

`lua/utils/` provides reusable helpers:

| Module | Purpose |
|---|---|
| `safe` | Safe module loading with strict fail-fast contract |
| `notify` | Uniform notifications with 5s dedup window |
| `env` | Cross-platform environment detection |
| `health` | Custom `:checkhealth` implementation |
| `directory_history` | Persistent directory history |

---

## Strict fail-fast contract

`utils/safe.lua` exposes `safe.require(module, { mode = ... })` with three modes:

- **`fatal`**: if the module fails to load, Neovim prints a message, writes to `startup.log`, and exits via `cq`.
- **`warn`**: if the module fails, an error is logged and recorded, but Neovim continues.
- **`optional`**: if the module fails, a warning is logged and Neovim continues.

**Default** is `warn`. A required module must be explicitly marked `fatal`.

`safe.call(name, fn)` isolates a setup function: an error is recorded in the
setup-failures registry instead of propagating.

### Known exceptions

None. The calls to `env.ensure_snacks_dir()` and `vim.pack.add()` that used to
bypass the wrapper have been fixed (see `core/options.lua` and `plugins/init.lua`).
The health check `:checkhealth monprofil` verifies that there are no setup
failures and reports modules that were not loaded.

---

## Environment portability

`utils/env.lua` handles **all** cross-platform differences:
- Detects OS (Windows, Linux, macOS, WSL)
- Configures shell (`pwsh` on Windows, `$SHELL` elsewhere)
- Sets up temp directory (no spaces!)
- Detects `clang` for Treesitter
- Adds custom paths to `PATH`

**No other files should contain OS-specific paths apart from `env.lua`
and the candidate lists in `health.lua` (which are documented as such).**

---

## Compilation (F5 / F6)

`tools/compiler.lua` uses a **dual strategy**:

- **C / C++**: uses native `gcc` / `g++` if available, otherwise falls back to WSL. Compiled programs run via `cmd.exe /c` on Windows (to preserve interactivity), or directly in WSL.
- **ASM**: forced WSL (because `nasm -f elf64` is Linux-specific).
- **Python**: always native (Windows or Linux).

The terminal used is always the visible Snacks terminal (bottom split). If none exists, one is created.

---

## Design decisions

### Why `vim.pack` instead of lazy.nvim?

Neovim 0.12+ ships with a native plugin manager (`vim.pack`). Using it means:
- Zero external dependencies for plugin management
- Less code to maintain
- Native performance

### Why native statusline instead of lualine?

- No plugin dependency
- Full control over styling
- Faster (no lua function calls per redraw)

### Why custom health check?

- Detects missing binaries specific to this config
- Checks Windows-specific paths (WindowsApps, LLVM)
- Documents the environment
- Centralizes all failure registries (`safe.get_failures()`, `safe.get_setup_failures()`)

### Why `C:\Temp\NvimTemp` instead of `$LOCALAPPDATA\Temp`?

The user path contains spaces (`HP ELITE BOOK`). Several plugins break when parsing
paths with spaces. `C:\Temp\NvimTemp` avoids this issue.

---

## Testing

The test suite (`tests/`) uses **plenary.nvim**:
- `minimal_init.lua` — Minimal init for tests (no plugins)
- `keymaps_spec.lua` — 13 keymap tests
- `autocmds_spec.lua` — 3 autocmd tests, 7 option tests, 5 utils tests
- `env_spec.lua` — 4 environment detection tests
- `safe_spec.lua` — 8 module loading tests
- `safe_fatal_spec.lua` — 1 subprocess test of the `fatal` contract (`cq` + `startup.log`)
- `compiler_spec.lua` — 4 compiler tests
- `autosave_spec.lua` — 4 autosave tests
- `statusline_spec.lua` — 5 statusline tests
- `lsp_overrides_spec.lua` — 7 LSP registry and override tests

**Total: 61 tests.** CI runs them on Ubuntu, Windows, and macOS, on Neovim
`stable` (must be 0.12 or later) and `nightly`.

Run with `make test`. `make fmt-check` and `make lint` reproduce the CI lint job.

**Not covered by the suite:** the real `init.lua` startup path, `plugins/*`, and
`lsp/init.lua` (they need plugins and network). Check them manually with
`:checkhealth monprofil` after a change.
