# Journal des corrections (audit de la config)

Ce document résume les corrections apportées lors de l'audit. Les identifiants (B1, B2…) renvoient
au rapport d'audit.

## Bugs corrigés

| # | Problème | Correction | Fichiers |
|---|---|---|---|
| B1 | `setup` de gitsigns/quicker/tiny-diagnostic/blink appelé **avant** le chargement du plugin (`require` qui échoue ou qui est avalé silencieusement) | `core.on_demand` exécute le `setup` **après** `vim.pack.add` ; blink.cmp devient immédiat | `core/on_demand`, `plugins/*` |
| B2 | LSP : attente de 2 s sur blink puis capabilities par défaut **définitives** | Capabilities calculées de façon synchrone (blink chargé avant) | `lsp/init`, `plugins/blink` |
| B3 | LSP : une erreur « setup failure » parasite pour tout serveur installé sans fichier `lua/lsp/<nom>.lua` | Vérification de l'existence du fichier avant le `require` | `lsp/init` |
| B4 | Historique des dossiers : autocmd enregistré seulement à la 1re ouverture du picker | `setup()` appelé au démarrage | `utils/directory_history`, `init.lua` |
| B5 | `<leader>tt`/`<leader>q` en mode terminal : chaque espace tapé dans le shell attendait `timeoutlen` | Touches `<A-t>` / `<A-q>` en mode terminal + test anti-régression | `core/keymaps` |
| B6 | `startup.log` jamais écrit sur une machine neuve (dossier absent) | `mkdir -p` avant l'écriture | `utils/safe` |
| B7 | Statusline : `ic`/`ix` (complétion en insertion) affichés « NORMAL » | Mode normalisé sur son 1er caractère ; `nt` = T-NORMAL | `core/statusline` |
| B8 | Health « lazy loading » : ne trouvait jamais de déclencheur (`desc` absente) | Registre `on_demand.status()` | `core/on_demand`, `utils/health` |
| B9 | Compilateur : syntaxe PowerShell envoyée à tous les OS, `pwsh` codé en dur ; `python` forcé même si seul `python3` existe ; `\`n` littéral dans une chaîne PowerShell simple ; ASM natif Windows tentait d'exécuter un exe jamais lié | `plan()`/`compose()` purs, adaptés au shell ; tests dédiés | `tools/compiler` |
| B10 | Autosave : timer `vim.defer_fn` arrêté sans être fermé à chaque frappe | Un timer libuv persistant par buffer, fermé au nettoyage ; `:AutosaveToggle` | `tools/autosave` |
| B11 | `<leader>fR` : `find_command` (option Telescope) ignorée par Snacks → aucune exclusion ; `hidden`+`ignored` globaux ⇒ node_modules inclus | `exclude`, `hidden=false`/`ignored=false` pour la recherche disque et `ignored=false` pour files/grep | `utils/pickers`, `plugins/ui` |
| B12 | `<C-a>` en mode visuel : `ggVG` ne sélectionnait pas tout le fichier | `<Esc>ggVG` | `core/keymaps` |
| B13 | Esc simple remappé dans les terminaux Snacks (casse lazygit, fzf, vim imbriqué) | Mapping retiré : Snacks garde `Esc Esc` | `plugins/ui` |
| B14 | Pandoc écrivait un `.html` à côté du Markdown | Fichier temporaire + `vim.ui.open` + stderr affiché | `tools/pandoc` |
| B15 | `tempdir` toujours relocalisé sur Windows, même sans espace | Relocalisé uniquement si le chemin contient un espace | `utils/env` |

## Qualité / dette

- Logique extraite de `keymaps.lua` : `utils/pickers.lua`, `utils/theme.lua` (chemin du thème dupliqué avant).
- `safe.fail()` ajouté ; `safe.call()` renvoie le message d'erreur.
- `treesitter` : groupes d'autocmds, buffers spéciaux ignorés pour le folding.
- Options ajoutées : `undofile`, `splitright/splitbelow`, `signcolumn`, `inccommand`, `breakindent`, `timeoutlen`, `mouse`.
- Autocmds ajoutés : `checktime` (focus/terminal), rééquilibrage des splits.
- CI : stylua épinglé, luacheck sur **tous** les fichiers, liste des specs Windows générée, matrice `nightly`/`stable`
  (la config exige 0.12+), `permissions: contents: read`.
- Makefile : `fmt-check` (sans modification) utilisé par `check`.
- Docs : README, architecture et keymaps réalignés sur le code (plus de compteurs de tests figés).

## Ce qui n'a PAS pu être vérifié (à tester sur votre machine)

Neovim n'était pas disponible dans l'environnement d'audit. Ont été vérifiés : la syntaxe de tous les `.lua`,
la logique pure du compilateur, d'`env`, de la statusline et de `core.on_demand` (via un faux `vim`).
**Non exécutés** : le démarrage réel, Snacks/blink/gitsigns, `stylua --check`, `luacheck`, la CI.

1. Lancer `make fmt` une fois (le formatage a été écrit à la main, selon `.stylua.toml`).
2. `make check` puis `make test`.
3. Ouvrir `nvim` **sans argument**, puis `:CheckConfig` : aucune erreur « Setup failure », blink « chargé »,
   capabilities « de blink.cmp ».
4. Vérifier `<leader>fR` / `<leader>fD` sur vos disques (options `exclude`/`hidden`/`ignored` de Snacks).
5. Vérifier F5/F6 sur C, C++, Python (et ASM via WSL) ; l'apostrophe PowerShell du chemin WSL est le point à surveiller.
6. Les clés blink (`snippet_forward`, `fuzzy.implementation = 'rust'`) et `blink.lib` n'ont pas été modifiées :
   l'API de la version épinglée n'a pas pu être consultée.
