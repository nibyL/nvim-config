# Neovim Config

Personal Neovim configuration optimized for **Windows + WSL** with focus on:
- **Modular architecture** (core, plugins, tools, utils)
- **Cross-platform portability** (Windows / Linux / macOS / WSL)
- **Native Neovim 0.12+ APIs** (no wrapper plugin)
- **Fail-fast contract on core modules** — tout module `core/` échouant déclenche un arrêt
  explicite (`cq`) avec log dans `stdpath('log')/startup.log`. Les `setup` de plugins
  (immédiats ou paresseux) passent par `safe.call()` et leurs échecs sont visibles dans
  `:CheckConfig`.
- **Quality tooling** (stylua, luacheck, plenary tests)

---

## Requirements

| Tool | Required | Install |
|---|---|---|
| **Neovim** ≥ 0.12 | ✅ | `choco install neovim` |
| **Git** | ✅ | `choco install git` |
| **ripgrep** | ✅ | `choco install ripgrep` |
| **fd** | ✅ | `choco install fd` |
| **make** | ✅ | `winget install GnuWin32.Make` |
| **stylua** | ✅ | `choco install stylua` |
| **LLVM (clang)** | 🟡 | `choco install llvm` |
| **PowerShell 7** | 🟡 | `choco install powershell-core` |
| **WSL** | 🟡 | `wsl --install` |
| **Pandoc** | 🟡 | `choco install pandoc` |
| **LazyGit** | 🟡 | `choco install lazygit` |
| **GCC / G++** | 🟡 | *Via WSL ou MinGW* |

---

## Installation

### 1. Backup your existing config

```powershell
Move-Item $env:LOCALAPPDATA\nvim $env:LOCALAPPDATA\nvim.bak
```

### 2. Clone this repository

```powershell
git clone https://github.com/nibyL/nvim-config $env:LOCALAPPDATA\nvim
```

### 3. Launch Neovim

```powershell
nvim
```

Plugins are installed automatically on first launch (no prompt: `confirm = false`);
the first start can take a moment.

### 4. Verify environment

In Neovim:

```
:CheckConfig
```

This opens the health check showing what's installed and what's missing. If a **core module** fails to load, Neovim will explicitly refuse to start and write to `stdpath('log')/startup.log`.

### 5. Install Treesitter parsers

```
:TSInstall! c cpp lua rust javascript typescript html css json markdown
```

---

## Structure

```
lua/
├── core/           Options, keymaps, autocmds, statusline
├── plugins/        Plugin configuration (snacks, blink, etc.)
├── lsp/            LSP servers configuration
├── tools/          Custom tools (compiler, autosave, leap, pandoc)
├── utils/          Reusable helpers (env, notify, safe, health)
└── monprofil/      Health check entry point

tests/              Plenary test suite
docs/               Additional documentation
```

For more details, see [docs/architecture.md](docs/architecture.md).

---

## Key Features

- **`<leader>tt`** / **`Alt+t`** — Bottom terminal (Snacks, uses the configured shell: PowerShell 7 on Windows)
- **`<leader>ff`** — Fuzzy file picker (project + history)
- **`<leader>sg`** — Live grep in project
- **`<leader>fD`** — Browse all disk roots (C:, D:, etc.)
- **`<leader>th`** — Theme selector (dark2026, tokyonight, etc.)
- **`<leader>lg`** — LazyGit integration
- **`<leader>mp`** — Markdown preview via Pandoc
- **`Alt+R` / `F6`** — Compile & run (C/C++/ASM/Python)
  - *C/C++:* Native `gcc`/`g++` if available, fallback to WSL on Windows.
  - *ASM:* `nasm -f elf64` + `ld` on Linux or through WSL.
  - *Python:* `python3`/`python` (F6 only byte-compiles).
  - *Java:* Maven / Gradle / plain javac, detected automatically.
  - The command syntax follows the terminal's shell (PowerShell, cmd.exe, POSIX).
- **`s` / `S`** — Leap motion (fast navigation)
- **`Alt+h/j/k/l`** — Window navigation (normal, insert, terminal)
- **`<A-1> … <A-9>`** - Go to tab N (number shown in the tabline)

---

## Development

```powershell
make help    # Show available targets
make fmt     # Format Lua files with stylua
make lint    # Lint Lua files with luacheck
make test    # Run plenary test suite
make check   # Verify formatting (no changes) + lint
```

### Test suite

The configuration ships with a **plenary test suite** (see `tests/`) verifying keymaps (including
"no `<leader>` mapping in terminal mode"), options, autocmds, utils, environment detection, the
safe loader (including the fatal path), lazy loading, the compiler's command building, autosave
and the statusline. CI runs formatting + lint, then the specs on Ubuntu, Windows and macOS
(Neovim nightly and stable).

`make check` verifies formatting (`stylua --check`) and lint without modifying files;
`make fmt` applies the formatting.

---

## License

MIT — see [LICENSE](LICENSE).

---

## Acknowledgements

Built with:
- [snacks.nvim](https://github.com/folke/snacks.nvim) — UI toolkit
- [blink.cmp](https://github.com/saghen/blink.cmp) — Completion
- [nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter) — Syntax
- [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig) — LSP
