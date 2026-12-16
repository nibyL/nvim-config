# Journal des modifications

Ce document résume l'audit de la config, puis les évolutions qui ont suivi. Les identifiants
(B1, B2…) renvoient au rapport d'audit.

| Version | Contenu |
|---|---|
| v1.3.0 | Corrections de l'audit (B1 à B16) |
| v1.4.0 | Compilation Java et serveur LSP `jdtls` |
| v1.5.0 | `Alt+R`, détection de PowerShell du Store, formatage stylua |
| v1.5.1 | Correctif lint : `luacheck` (ligne trop longue) |
| v1.6.0 | Tabline native cliquable, démarrage allégé |
| v1.7.1 | `Esc` quitte le mode terminal ; cache des binaires LSP ; correctifs de tests |
| v1.8.0 | Maven rapide (javac direct), `Alt+R`/`F6` en insertion, `Esc` terminal fiabilisé |
| v1.8.1 | `Esc` ramène dans le code en mode Normal ; formatage stylua |
| v1.9.0 | `Alt+t` / `<leader>tt` : entrer dans le terminal s'il est visible, sinon le basculer |
| v1.10.0 | Multi-curseurs (Alt+clic) |
| v1.10.1 | Complétion en mode replace |
| v1.11.0 | Projets Eclipse : Alt+R et jdtls |

---

## v1.3.0 — Corrections de l'audit

### Bugs corrigés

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
| B9 | Compilateur : syntaxe PowerShell envoyée à tous les OS, `pwsh` codé en dur ; `python` forcé même si seul `python3` existe ; `` `n `` littéral dans une chaîne PowerShell simple ; ASM natif Windows tentait d'exécuter un exe jamais lié | `plan()`/`compose()` purs, adaptés au shell ; tests dédiés | `tools/compiler` |
| B10 | Autosave : timer `vim.defer_fn` arrêté sans être fermé à chaque frappe | Un timer libuv persistant par buffer, fermé au nettoyage ; `:AutosaveToggle` | `tools/autosave` |
| B11 | `<leader>fR` : `find_command` (option Telescope) ignorée par Snacks → aucune exclusion ; `hidden`+`ignored` globaux ⇒ node_modules inclus | `exclude`, `hidden=false`/`ignored=false` pour la recherche disque et `ignored=false` pour files/grep | `utils/pickers`, `plugins/ui` |
| B12 | `<C-a>` en mode visuel : `ggVG` ne sélectionnait pas tout le fichier | `<Esc>ggVG` | `core/keymaps` |
| B13 | Esc simple remappé dans les terminaux Snacks (casse lazygit, fzf, vim imbriqué) | Mapping retiré : Snacks garde `Esc Esc` | `plugins/ui` |
| B14 | Pandoc écrivait un `.html` à côté du Markdown | Fichier temporaire + `vim.ui.open` + stderr affiché | `tools/pandoc` |
| B15 | `tempdir` toujours relocalisé sur Windows, même sans espace | Relocalisé uniquement si le chemin contient un espace | `utils/env` |
| B16 | `<leader>fm` sans serveur LSP compatible : erreur brute « Format request failed, no matching language servers » | Vérification préalable des clients ; message clair en français | `core/keymaps` |
| C1 | Accepter une suggestion en milieu de mot conservait le reste du mot (mode `insert`) | Mode `replace` (équivalent de `editor.suggest.insertMode`), réglable par `vim.g.suggest_insert_mode` ; pas appliqué aux snippets | `utils/completion`, `plugins/blink` |


## v1.11.0 — Projets Eclipse

| # | Problème | Correction | Fichiers |
|---|---|---|---|
| E1 | `Alt+R` créait `out/` dans un projet Eclipse dont le `.classpath` déclare `bin` : le fichier n'était pas lu, `bin/` n'était choisi que s'il existait déjà | `.classpath` lu : dossiers `src`, sortie (`output`/`out`, défaut `bin`, créée si besoin), bibliothèques `lib` ; Maven/Gradle restent prioritaires | `tools/compiler` |
| E2 | jdtls : « non-project file », « declared package "" does not match "src" », « Implicit super constructor Object() is undefined » sur un projet Eclipse | Racine reconnue par `.project`/`.classpath` (puis Maven/Gradle/`.git`) ; marqueur le plus proche | `lsp/jdtls` |


### Qualité / dette

- Logique extraite de `keymaps.lua` : `utils/pickers.lua`, `utils/theme.lua` (chemin du thème dupliqué avant).
- `safe.fail()` ajouté ; `safe.call()` renvoie le message d'erreur.
- `treesitter` : groupes d'autocmds, buffers spéciaux ignorés pour le folding.
- Options ajoutées : `undofile`, `splitright/splitbelow`, `signcolumn`, `inccommand`, `breakindent`, `timeoutlen`, `mouse`.
- Autocmds ajoutés : `checktime` (focus/terminal), rééquilibrage des splits.
- CI : stylua épinglé (v2.0.2), luacheck sur **tous** les fichiers, liste des specs Windows générée, matrice
  `nightly`/`stable` (la config exige 0.12+), `permissions: contents: read`.
- Makefile : `fmt-check` (sans modification) utilisé par `check`.
- Docs : README, architecture et keymaps réalignés sur le code (plus de compteurs de tests figés).

---

## v1.4.0 — Java

| # | Évolution | Détail | Fichiers |
|---|---|---|---|
| J1 | Compilation Java automatique | Le dossier le plus proche du fichier décide : `pom.xml` → Maven (`mvnw` sinon `mvn`, `exec:java`), `build.gradle[.kts]` / `settings.gradle[.kts]` → Gradle (`gradlew` sinon `gradle`), sinon `javac` standard. | `tools/compiler` |
| J2 | Mode `javac` standard | Racine des sources déduite de la ligne `package` (`src/`, sortie `bin/` si présent, sinon `out/`) ; si le package ne correspond pas au dossier, tous les `.java` du dossier sont compilés avec un avertissement ; BOM UTF-8 toléré. | `tools/compiler` |
| J3 | Classe sans `main` | F6 / Alt+R compilent seulement et préviennent, au lieu d'échouer à l'exécution. | `tools/compiler` |
| J4 | Serveur LSP Java | `jdtls` ajouté au registre ; le health vérifie `javac`, `java`, `mvn`, `gradle`. | `lsp/registry`, `utils/health` |
| J5 | Tests | 17 tests Java (système de fichiers simulé) dans `compiler_spec.lua`. | `tests/compiler_spec` |

### Installer `jdtls` sous Windows

Prérequis : un JDK 21 ou plus, et Python 3 dans le PATH. L'archive fournit déjà `jdtls.bat`
(inutile de créer un wrapper) :

```powershell
$dest = "C:\Tools\jdtls"
New-Item -ItemType Directory -Force $dest | Out-Null
curl.exe -L --retry 5 --retry-delay 3 -C - -o "$env:TEMP\jdtls.tar.gz" "https://download.eclipse.org/jdtls/snapshots/jdt-language-server-latest.tar.gz"
tar -xzf "$env:TEMP\jdtls.tar.gz" -C $dest
# Puis ajouter C:\Tools\jdtls\bin au PATH utilisateur et rouvrir TOUS les terminaux
```

Notes :
- Le `jdtls.bat` fourni se termine par `pause`. Il est recommandé de retirer cette ligne : Neovim lance
  jdtls en arrière-plan, sans console.
- Sans marqueur de projet (`pom.xml`, `build.gradle`, `.git`…), jdtls répond
  « *is a non-project file, only syntax errors are reported* » : le formatage et la compilation
  fonctionnent, mais pas les diagnostics complets. Un `git init` à la racine des sources suffit.

---

## v1.5.0 — Raccourci, shell et formatage

| # | Problème / évolution | Correction | Fichiers |
|---|---|---|---|
| B17 | Sous Windows, `pwsh` installé via le Store (alias MSIX, `…\WindowsApps\…`) échappe à `executable()` : le shell retombait sur `cmd.exe`. Régression **révélée** par le passage de `'pwsh'` codé en dur à `vim.o.shell` (B9). | Repli sur `where.exe pwsh` quand `executable()` échoue | `utils/env` |
| K1 | Raccourci de compilation | `<F5>` → `<A-r>` (compiler et exécuter) ; `<F6>` inchangé (compiler seulement) | `tools/compiler`, tests, docs |
| K2 | CI « lint » en échec | Formatage `stylua --check` : appliquer `make fmt` (stylua v2.0.2), puis `make check` | tout le code Lua |
| K3 | Fins de ligne CRLF/LF sous Windows (changements fantômes dans `.editorconfig`, `.luacheckrc`, …) | `.gitattributes` (`* text=auto`) ; `git restore` des fichiers concernés | `.gitattributes` |

---


## v1.5.1 — Correctif lint

| # | Problème | Correction | Fichiers |
|---|---|---|---|
| K4 | La CI « lint » échouait : `luacheck` limite aussi les **commentaires** à 120 colonnes (`core/on_demand.lua`, 124). `v1.5.0` a été posé avant que la CI soit verte. | Commentaire `@param` réparti sur plusieurs lignes | `core/on_demand` |
| K5 | La CI Windows échouait à « Install Neovim » (`unzip` absent du PATH PowerShell des runners récents) | Téléchargement et décompression par PowerShell sous Windows ; l'action reste utilisée sur Linux et macOS | `.github/workflows/ci.yml` |


## v1.7.1 — Terminal, démarrage et tests

| # | Problème / évolution | Correction | Fichiers |
|---|---|---|---|
| T1 | `Esc` ne quittait plus le mode terminal : le retrait de l'override (B13) avait rendu le comportement par défaut de Snacks (deux `Esc` en 200 ms). | `Esc` simple → mode Normal, **sauf** pour les applications plein écran lancées par Snacks (lazygit, fzf, nvim…) | `utils/terminal`, `plugins/ui`, `core/keymaps` |
| T2 | 12 appels `executable()` ≈ 160 ms (10 à 15 ms chacun sous Windows) à chaque démarrage | Cache persistant des binaires LSP (invalidé si PATH/registre changent, 24 h) ; `:LspRescan` ; `lsp/overrides.lua` enfin utilisé | `lsp/availability`, `lsp/init` |
| T3 | `blank_line_spec` : le curseur est ramené en colonne 3 en mode Normal | Assertion corrigée | `tests/blank_line_spec` |
| T4 | `safe_fatal_spec` : chemin Windows non échappé dans le script enfant (`\U`, `\a`…) → enfant bloqué | `%q` + garde-fou `cq 97` | `tests/safe_fatal_spec` |

## v1.8.0 — Maven rapide, Alt+R en insertion, Esc

| # | Problème / évolution | Correction | Fichiers |
|---|---|---|---|
| M1 | `Alt+R` sur un projet Maven : plusieurs secondes (démarrage de Maven à chaque fois) | Voie rapide `javac` → `target/classes` si le pom n'a que des dépendances `test` ; sinon Maven (`mvnd` prioritaire) ; interrupteur `vim.g.java_maven_fast` | `tools/compiler` |
| M2 | `Alt+R` / `F6` ne marchaient pas en mode Insertion | Sortie d'Insertion puis mapping Normal | `tools/compiler` |
| T5 | `Esc` ne ramenait pas dans le code : il restait dans le mode Normal du terminal (T-NORMAL) | `Esc` → fenêtre de code en mode Normal ; mapping posé à chaque `TermEnter` (indépendant de Snacks) ; `vim.g.terminal_esc_target = 'terminal'` pour l'ancien comportement | `utils/terminal`, `core/keymaps` |


## v1.9.0 — Touche terminal « focaliser puis basculer »

| # | Évolution | Détail | Fichiers |
|---|---|---|---|
| U1 | `Alt+t` / `<leader>tt` fermaient le terminal même quand on n'y était pas | Terminal visible mais inactif → on y entre ; actif → on le masque ; absent → on l'ouvre. Les applications plein écran (lazygit…) sont ignorées ; un compteur (`2<A-t>`) garde le comportement Snacks | `utils/terminal`, `core/keymaps` |

## v1.10.0 — Multi-curseurs

| # | Évolution | Détail | Fichiers |
|---|---|---|---|
| X1 | Multi-curseurs façon VS Code | multicursor.nvim, installé à la première utilisation (aucun coût au démarrage) ; `Alt+clic`, `Alt+glisser`, `Alt+d`, `<leader>cm/cj/ck` ; appels protégés (message clair si l'API diffère) | `utils/multicursor`, `core/keymaps` |

## Vérifié sur la machine de l'auteur



Windows, Neovim 0.12.5, PowerShell 7.7.0-rc.1 :

- `:checkhealth monprofil` : aucun échec de chargement ni « Setup failure » ; blink chargé ; LSP avec les
  capabilities de blink.cmp ; `jdtls`, `javac`, `java` détectés.
- Compilation et exécution d'un fichier Java avec package (`metier.TestCompte`) dans un terminal PowerShell.
- CI verte (lint + tests Ubuntu, Windows, macOS ; Neovim nightly et stable).
- Tabline native et raccourcis `Alt+N` en usage réel.

## Reste à vérifier

Neovim n'était pas disponible dans l'environnement d'audit : le code a été validé par analyse
syntaxique et par des tests de la logique pure (faux `vim`), pas exécuté de bout en bout.

1. Temps de démarrage après les correctifs P1 et P2 (`NVIM_PROFILE=1`, puis `:messages`).
2. Clic gauche et clic molette sur la tabline ; `Alt+Shift+Q` ; `Ctrl+Shift+Z` (dépend du terminal).
3. Java avec un vrai `pom.xml` ou `build.gradle` (Maven/Gradle ne sont pas installés sur la machine de
   test). Pour Gradle, seules les classes du projet sont sur le classpath : utiliser `gradle run` pour une
   application avec bibliothèques.
4. `<leader>fR` / `<leader>fD` sur vos disques (options `exclude`/`hidden`/`ignored` de Snacks).
5. ASM via WSL (l'apostrophe PowerShell du chemin WSL est le point à surveiller).
6. Les clés blink (`snippet_forward`, `fuzzy.implementation = 'rust'`) et `blink.lib` n'ont pas été
   modifiées : l'API de la version épinglée n'a pas pu être consultée.
