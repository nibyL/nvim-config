-- ============================================================================
-- JDTLS : détection de la racine du projet
-- ============================================================================
-- Sans racine reconnue, jdtls travaille en « fichier isolé » : il ne connaît ni
-- le dossier source ni le JDK, d'où des erreurs trompeuses du genre
-- « declared package "" does not match the expected package "src" ».
--
-- Un projet Eclipse (.project / .classpath), Maven ou Gradle est reconnu ; le
-- marqueur le plus proche du fichier gagne. Sans aucun marqueur, le dossier du
-- fichier sert de racine (le serveur démarre quand même, en mode fichier isolé).
-- ============================================================================

local ROOT_MARKERS = {
  '.project',
  '.classpath',
  'pom.xml',
  'build.gradle',
  'build.gradle.kts',
  'settings.gradle',
  'settings.gradle.kts',
  'mvnw',
  'gradlew',
  '.git',
}

return {
  root_dir = function(bufnr, on_dir)
    local root = vim.fs.root(bufnr, ROOT_MARKERS)
    on_dir(root or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
  end,
}
