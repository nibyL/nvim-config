# Keymaps Reference

Leader key: **`<Space>`**

---

## File & Project Navigation

| Keymap | Mode | Action |
|---|---|---|
| `<leader>ff` | n | Fuzzy find files (project + history) |
| `<leader>fR` | n | Search files across all disk roots |
| `<leader>fD` | n | Browse directories across all disk roots |
| `<leader>fd` | n | Directory history picker |
| `<leader>e` | n | File explorer toggle (Snacks) |
| `<leader>fb` | n | Open buffers picker |
| `<leader>sg` | n | Live grep in project |
| `L` | n | Next buffer |
| `H` | n | Previous buffer |
| `<leader>q` | n | Close buffer, window or terminal |
| `<A-q>` | t | Close the terminal |

---

## Terminal

| Keymap | Mode | Action |
|---|---|---|
| `<leader>tt` | n | Terminal: enter it if it is open elsewhere, otherwise toggle it |
| `<A-t>` | n, t | Same (inside the terminal it hides it) |
| `<Esc>` | t | Leave the terminal and go back to the code window in Normal mode (passed through to full-screen apps; `vim.g.terminal_esc_target = 'terminal'` keeps the old "stay in the terminal" behaviour) |
| `<C-\><C-n>` | t | Terminal Normal mode (scroll and copy the output) |

> No `<leader>` mapping exists in terminal mode: `<Space>` is the leader and would delay every space typed in the shell.

---

## Windows & Tabs

| Keymap | Mode | Action |
|---|---|---|
| `<A-h>` | n, i, t | Move to left window |
| `<A-j>` | n, i, t | Move to bottom window |
| `<A-k>` | n, i, t | Move to top window |
| `<A-l>` | n, i, t | Move to right window |

The tabline shows one tab per listed buffer (same order as `H` / `L`).

| Keymap | Mode | Action |
|---|---|---|
| `<A-1>` … `<A-9>` | n | Go to tab N (number shown in the tabline) |
| `<A-0>` | n | Go to the last tab (`:Tab N` for any number) |
| `<C-S-z>` / `<A-Q>` | n | Close all tabs (asks to save modified files); `<C-S-z>` only works if the terminal sends it |
| Left click | mouse | Select the tab |
| Middle click | mouse | Close the tab (asks first if modified) |

---

## LSP & Code

| Keymap | Mode | Action |
|---|---|---|
| `gd` | n | Go to definition |
| `gD` | n | Go to declaration |
| `gr` | n | Find references |
| `gi` | n | Go to implementation |
| `gt` | n | Go to type definition |
| `K` | n | Hover documentation |
| `<C-k>` | i | Signature help |
| `<leader>rn` | n | Rename symbol |
| `<leader>ca` | n, v | Code action |
| `<leader>cd` | n | Show diagnostic in float |
| `[d` | n | Previous diagnostic |
| `]d` | n | Next diagnostic |
| `<leader>fm` | n | Format buffer (LSP; warns if no server can format) |
| `<CR>` | n | Insert an empty line below (indentation applied on the next insert); native behaviour in special buffers |
| `<C-z>` | i | Undo (stays in insert mode) |
| `<C-y>` | i | Redo (stays in insert mode) |
---

## Compilation

| Keymap | Mode | Action |
|---|---|---|
| `<F6>` | n | Compile only |
| `<A-r>` | n, i | Compile & Run current file (from insert mode too) |


Maven projects without runtime dependencies are compiled directly with `javac` (fast path); set `vim.g.java_maven_fast = false` to always use Maven.
Supported: `.c`, `.cpp`, `.asm`, `.py`, `.java`. Native tools or WSL are detected automatically, Java projects (Maven, Gradle or plain `javac`) from the nearest build file, and the command matches the terminal's shell (PowerShell, cmd.exe or POSIX).
For Python, `<F6>` only byte-compiles (`py_compile`).
For Python, `<F6>` only byte-compiles (`py_compile`).

---

## Git

| Keymap | Mode | Action |
|---|---|---|
| `<leader>lg` | n | Open LazyGit |

---

## Themes

| Keymap | Mode | Action |
|---|---|---|
| `<leader>th` | n | Theme selector |

---

## Markdown

| Keymap | Mode | Action |
|---|---|---|
| `<leader>mp` | n | Preview markdown via Pandoc (browser) |

---

## User Commands

| Command | Action |
|---|---|
| `:CheckConfig` | Open custom health check |
| `:checkhealth monprofil` | Same as above (native command) |
| `:AutosaveToggle` | Enable/disable autosave |
| `:Tab N` | Go to tab number N |
| `:LspRescan` | Rescan installed language servers (clears the binary cache) |

---

## Multi-cursors

The plugin (multicursor.nvim) is installed on first use. Commands apply to every cursor.

| Keymap | Mode | Action |
|---|---|---|
| `<A-LeftMouse>` | n | Add / remove a cursor (Alt+click); `<A-LeftDrag>` adds a column of cursors |
| `<A-d>` | n, x | Add a cursor on the next match of the word / selection |
| `<A-D>` | n, x | Skip this match |
| `<leader>cm` | n, x | Cursors on all matches |
| `<leader>cj` / `<leader>ck` | n, x | Add a cursor below / above |
| `<Esc>` | n | With several cursors: disable, then clear them |
| `<leader>cx` | n, x | With several cursors: delete the main cursor |

---
