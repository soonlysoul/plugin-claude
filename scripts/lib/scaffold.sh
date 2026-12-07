# shellcheck shell=bash
# The frame of a plugin of the model: manifests, licence, README, CHANGELOG, harness, memory.
# It writes files and nothing else: no repository, no commit — those are steps of the plan.

# The oldest Claude Code on which the forms the model relies on exist (exec-form hooks,
# onFailure, validate --json): a plugin of the model declares it in `engines`.
MIN_CLAUDE_CODE=2.1.326
# The harness every plugin carries, copied from plugin-forge's own.
HARNESS_FILES=(tests/lib.sh tests/memory-form.sh tests/components-form.sh tests/static/test_manifest.sh
  tests/static/test_memory.sh tests/static/test_components.sh)

# copy_harness <dir> [--missing]: the shared test files, and a suite that alerts beyond the context
# budget instead of failing. With --missing, a file already there stays, and each file laid is named.
copy_harness() {
  local d=$1 file
  for file in "${HARNESS_FILES[@]}" tests/run-all.sh; do
    [[ ${2:-} == --missing && -e $d/$file ]] && continue
    mkdir -p "$(dirname "$d/$file")"
    if [[ $file == tests/run-all.sh ]]; then sed 's/^OVER_BUDGET=fail$/OVER_BUDGET=alert/' "$FORGE_ROOT/$file" >"$d/$file"
    else cp "$FORGE_ROOT/$file" "$d/$file"; fi
    [[ ${2:-} != --missing ]] || echo "$file posé"
  done
}

# changelog_entry <version> <label> <heading> <line>: one entry of CHANGELOG.md.
changelog_entry() { printf '## [%s] — %s\n\n### %s\n\n- %s\n' "$1" "$2" "$3" "$4"; }
# changelog_text <entry>: a CHANGELOG.md that holds one entry.
changelog_text() {
  printf '# Journal des versions\n\nFormat inspiré de [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) ; versionnage [SemVer](https://semver.org/lang/fr/).\n\n%s\n' "$1"
}
gitignore_text() {
  printf '# Claude Code\n.claude/settings.local.json\n\n# résultats d'"'"'évaluations payantes, jamais versionnés\nevals/**/results/\n'
}

# readme_text <name> <description> <lang> [licence]
readme_text() {
  if [[ $3 == anglais || $3 == en ]]; then
    cat <<README
# $1

$2

## Installation

\`\`\`
/plugin marketplace add $MARKET_REPO
/plugin install $1@$MARKET_NAME
\`\`\`

## Usage

To be completed: what the plugin does, and the phrases that trigger it.

## Dependencies

bash, git and jq. Nothing else is installed.

## Security

To be completed: what the hooks and scripts read, write and refuse.

## Troubleshooting

\`bash tests/run-all.sh\` runs the plugin's suite; \`claude plugin validate . --strict\` validates its manifests.

## License

${4:-MIT}.
README
  else
    cat <<README
# $1

$2

## Installation

\`\`\`
/plugin marketplace add $MARKET_REPO
/plugin install $1@$MARKET_NAME
\`\`\`

## Usage

À compléter : ce que fait le plugin, et les phrases qui le déclenchent.

## Dépendances

bash, git et jq. Rien d'autre n'est installé.

## Sécurité

À compléter : ce que les hooks et les scripts lisent, écrivent et refusent.

## Dépannage

\`bash tests/run-all.sh\` lance la suite du plugin ; \`claude plugin validate . --strict\` valide ses manifestes.

## Licence

${4:-MIT}.
README
  fi
}

# @cmd scaffold <dir> <nom> <description> [--lang français|anglais] — pose la charpente d'un plugin du modèle, sans dépôt ni commit ; garde la mémoire et le README déjà là
cmd_scaffold() {
  local d name=${2:-} description lang=français error repo
  description=$(one_line "${3:-}")
  [[ -n ${1:-} && -n $name && -n $description ]] || die "usage : scaffold <dir> <nom> <description> [--lang français|anglais]"
  [[ ${4:-} != --lang ]] || lang=${5:-français}
  need jq
  error=$(name_error "$name")
  [[ -z $error ]] || die "nom $error"
  [[ ! -e $1/.claude-plugin/plugin.json ]] || die "$1 porte déjà un plugin : forge.sh check pour ses écarts, le skill change pour le modifier"
  mkdir -p "$1/.claude-plugin" || die "dossier impossible à créer : $1"
  d=$(abs_dir "$1") || exit 2
  repo="https://github.com/$OWNER/$name"
  jq -n --arg n "$name" --arg d "$description" --arg r "$repo" --arg v ">=$MIN_CLAUDE_CODE" \
    '{name: $n, version: "0.1.0", description: $d, author: {name: "Soon"}, homepage: $r, repository: $r,
      license: "MIT", keywords: ["claude-code"], engines: {"claude-code": $v}}' >"$d/.claude-plugin/plugin.json"
  jq -n --arg n "$name" --arg d "$description" \
    '{name: $n, description: ("Marketplace locale du plugin Claude Code " + $n + "."), owner: {name: "Soon"},
      plugins: [{name: $n, source: "./", description: $d}]}' >"$d/.claude-plugin/marketplace.json"
  sed "s/^Copyright (c) [0-9]* Soon\$/Copyright (c) $(today | cut -c1-4) Soon/" "$FORGE_ROOT/LICENSE" >"$d/LICENSE"
  # A README of more than its title was written by Soon: it stays.
  [[ $(grep -c . "$d/README.md" 2>/dev/null) -gt 1 ]] || readme_text "$name" "$description" "$lang" >"$d/README.md"
  [[ -e $d/CHANGELOG.md ]] || changelog_text "$(changelog_entry 0.1.0 "non publiée" Ajouté "Charpente du plugin.")" >"$d/CHANGELOG.md"
  [[ -e $d/.gitignore ]] || gitignore_text >"$d/.gitignore"
  copy_harness "$d"
  [[ -e $d/$MEMORY/ETAT.md ]] || cmd_memory_init "$d" créer "$name" >/dev/null
  say "charpente de $name posée dans $d — rien n'est commité"
}
