# shellcheck shell=bash
# The gaps of a plugin to the model of docs/MODELE.md, for forge.sh check: one line per broken
# rule, « [catégorie] détail », nothing when the plugin follows the model. It reads, never writes.
# Each function names the rule it checks (M1…): docs/MODELE.md gives its reason and its source.
# The form of the components is checked by tests/components-form.sh, which every plugin carries.

# shellcheck source=/dev/null
. "$FORGE_ROOT/tests/components-form.sh"

SEMVER='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$'
NAME_FORM='^plugin-[a-z0-9]+(-[a-z0-9]+)*$'
# What a plugin keeps at its root: the platform's component folders, the model's own, root files.
ROOT_DIRS=' skills commands agents hooks output-styles themes monitors workflows bin evals scripts servers tests docs assets '
ROOT_FILES=' LICENSE NOTICE README.md CHANGELOG.md settings.json '
PARASITES='(^|/)(node_modules|\.DS_Store|Thumbs\.db|__pycache__)(/|$)|\.swp$'

# visible_files <dir>: the files a clone would carry, one relative path per line — tracked and
# untracked, never what .gitignore ignores; every file but .git/ outside of a repository.
visible_files() {
  local file top here
  top=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)
  here=$(cd "$1" && pwd -P)
  if [[ -n $top && $here == "$top" ]]; then
    while IFS= read -r file; do
      [[ -f $1/$file ]] && printf '%s\n' "$file"
    done < <(git -C "$1" -c core.quotepath=off ls-files -co --exclude-standard)
  else
    (cd "$1" && find . -path ./.git -prune -o -type f -print | sed 's#^\./##')
  fi
}

# name_error <name>: why a name is refused, nothing when it fits M1.
name_error() {
  if [[ ! $1 =~ $NAME_FORM ]]; then echo "« $1 » hors forme, plugin-<domaine> en minuscules et tirets attendu"
  elif [[ $1 =~ (^|-)(claude|anthropic)(-|$) ]]; then echo "« $1 » se lit comme un plugin d'Anthropic : la validation stricte le refuse"
  fi
}

# adopted <dir>: the audit says the plugin came from a third party; its licence and its
# attribution stay (M5).
adopted() { grep -qE '^- origine : tiers — ' "$1/$MEMORY/AUDIT.md" 2>/dev/null; }

# M1 name, M2 repository, M3 manifest, M4 local marketplace.
gaps_manifest() {
  local d=$1 pj="$1/.claude-plugin/plugin.json" mj="$1/.claude-plugin/marketplace.json" name error repo value key
  if ! jq -e 'type == "object"' "$pj" >/dev/null 2>&1; then
    echo "[manifeste] .claude-plugin/plugin.json absent ou illisible"
    return
  fi
  name=$(jq -r '.name // "" | tostring' "$pj")
  error=$(name_error "$name")
  [[ -z $error ]] || echo "[manifeste] nom $error"
  value=$(jq -r '.version // "" | tostring' "$pj")
  [[ $value =~ $SEMVER ]] || echo "[manifeste] version « $value » hors SemVer"
  jq -e '.description | type == "string" and length > 0' "$pj" >/dev/null || echo "[manifeste] description absente"
  jq -e '.author == {name: "Soon"}' "$pj" >/dev/null \
    || echo "[manifeste] author : {\"name\": \"Soon\"} attendu, sans e-mail ; trouvé $(jq -c '.author // null' "$pj" | cut -c1-80)"
  value=$(jq -r '.license // "" | tostring' "$pj")
  if adopted "$d"; then [[ -n $value ]] || echo "[manifeste] license absente : celle du plugin d'origine est gardée"
  else [[ $value == MIT ]] || echo "[manifeste] license « $value », MIT attendu (un plugin tiers garde la sienne : AUDIT.md le dit)"; fi
  repo="https://github.com/$OWNER/$name"
  for key in homepage repository; do
    jq -e --arg k "$key" --arg r "$repo" '.[$k] == $r' "$pj" >/dev/null \
      || echo "[manifeste] $key « $(jq -r --arg k "$key" '.[$k] // "" | tostring' "$pj") », le dépôt dédié $repo attendu"
  done
  jq -e 'has("hooks") or has("mcpServers") | not' "$pj" >/dev/null \
    || echo "[manifeste] hooks ou mcpServers déclarés dans plugin.json : hooks/hooks.json et .mcp.json attendus"

  if [[ ! -f $mj ]]; then
    echo "[manifeste] .claude-plugin/marketplace.json absent : la marketplace locale, une entrée « source : ./ »"
  elif ! jq -e '.plugins | type == "array"' "$mj" >/dev/null 2>&1; then
    echo "[manifeste] marketplace.json illisible, sans liste « plugins »"
  else
    jq -e '.owner.name == "Soon"' "$mj" >/dev/null || echo "[manifeste] marketplace.json : owner.name n'est pas Soon"
    jq -e '.plugins | length == 1' "$mj" >/dev/null || echo "[manifeste] marketplace.json : une seule entrée attendue"
    jq -e '.plugins[0].source == "./"' "$mj" >/dev/null || echo "[manifeste] marketplace.json : source de l'entrée autre que « ./ »"
    jq -e '.plugins[0] | has("version") | not' "$mj" >/dev/null || echo "[manifeste] marketplace.json : l'entrée répète la version, que seul plugin.json porte"
    jq -e --arg n "$name" '.plugins[0].name == $n' "$mj" >/dev/null || echo "[manifeste] marketplace.json : le nom de l'entrée n'est pas « $name »"
  fi
}

# M5 root files, M7 layout.
gaps_root() {
  local d=$1 files=$2 version entry
  if adopted "$d"; then
    [[ -n $(find "$d" -maxdepth 1 -type f \( -name 'LICENSE*' -o -name 'COPYING*' \) -size +0 2>/dev/null) ]] \
      || echo "[racine] LICENSE absente : la licence du plugin d'origine est gardée telle quelle"
    grep -qE '^## Origine?$' "$d/README.md" 2>/dev/null \
      || echo "[racine] README.md sans section « ## Origine » : l'auteur, la source et la licence du plugin d'origine"
  else
    { [[ -f $d/LICENSE ]] && grep -q '^MIT License' "$d/LICENSE" && grep -qE 'Copyright \(c\) [0-9]{4} Soon$' "$d/LICENSE"; } \
      || echo "[racine] LICENSE MIT au nom de Soon absente"
  fi
  [[ -s $d/README.md ]] || echo "[racine] README.md absent"
  ! grep -qE '(À compléter|To be completed)' "$d/README.md" 2>/dev/null || echo "[racine] README.md : une section reste « À compléter »"
  version=$(jq -r '.version // "" | tostring' "$d/.claude-plugin/plugin.json" 2>/dev/null)
  if [[ ! -f $d/CHANGELOG.md ]]; then echo "[racine] CHANGELOG.md absent"
  elif ! grep -qF "## [$version]" "$d/CHANGELOG.md"; then echo "[racine] CHANGELOG.md sans entrée pour la version $version de plugin.json"
  fi
  [[ -f $d/.gitignore ]] || echo "[racine] .gitignore absent"
  [[ ! -e $d/CLAUDE.md ]] || echo "[racine] CLAUDE.md à la racine : un plugin ne le charge pas"
  while IFS= read -r entry; do
    [[ -z $entry || $entry == .* || " ${FOREIGN_MEMORY[*]} " == *" $entry "* ]] && continue
    if [[ -d $d/$entry ]]; then [[ $ROOT_DIRS == *" $entry "* ]] && continue
    else [[ $ROOT_FILES == *" $entry "* || $entry == LICENSE.* || $entry == COPYING* ]] && continue; fi
    echo "[arborescence] $entry hors modèle — à la racine : les dossiers de composants de la plateforme, scripts, servers, tests, docs, assets et les fichiers du modèle"
  done < <(cut -d/ -f1 <<<"$files" | sort -u)
}

# M6 memory.
gaps_memory() {
  local foreign
  memory_form_errors "$1" | sed 's/^/[mémoire] /'
  foreign=$(foreign_memory "$1" | tr '\n' ' ')
  [[ -z $foreign ]] || echo "[mémoire] mémoire d'un autre format, à reprendre sans rien perdre (forge.sh import-memory) : ${foreign% }"
}

# M16 harness.
gaps_harness() {
  local d=$1 files=$2 file name
  [[ -f $d/tests/run-all.sh ]] || echo "[harnais] tests/run-all.sh absent : la suite déterministe, sortie 0, 1 ou 2"
  [[ -f $d/tests/lib.sh ]] || echo "[harnais] tests/lib.sh absent : les aides partagées des tests"
  [[ -f $d/tests/memory-form.sh ]] || echo "[harnais] tests/memory-form.sh absent : le contrôle de forme de la mémoire"
  [[ -f $d/tests/components-form.sh ]] || echo "[harnais] tests/components-form.sh absent : le contrôle de forme des composants"
  grep -qE '^tests/static/test_[^/]+\.sh$' <<<"$files" || echo "[harnais] tests/static/ sans test"
  while IFS= read -r file; do
    if [[ $file =~ ^hooks/scripts/([^/]+)\.sh$ ]]; then
      name="tests/hooks/test_${BASH_REMATCH[1]//-/_}.sh"
      [[ -f $d/$name ]] || echo "[harnais] $file sans son test sur entrées simulées, $name"
    elif [[ $file =~ ^skills/([^/]+)/SKILL\.md$ ]]; then
      name=${BASH_REMATCH[1]}
      [[ $(fm_value "$d/$file" disable-model-invocation) == true || -f $d/tests/triggers/$name.txt ]] \
        || echo "[harnais] skills/$name sans ses phrases de déclenchement, tests/triggers/$name.txt"
    elif [[ $file =~ ^servers/([^/]+)\.sh$ ]]; then
      name="tests/integration/test_server_${BASH_REMATCH[1]//-/_}.sh"
      [[ -f $d/$name ]] || echo "[harnais] $file sans son test de protocole, $name"
    fi
  done <<<"$files"
}

# placeholder <match>: a documented example (…EXAMPLE) or a filler that repeats one character.
placeholder() {
  local tail=${1: -16}
  [[ $1 == *EXAMPLE* || -z ${tail//"${tail:0:1}"/} ]]
}

# M21 hygiene.
gaps_hygiene() {
  local d=$1 files=$2 file line match
  grep -E "$PARASITES" <<<"$files" | sed -E 's#^((.*/)?node_modules)/.*#\1/#' | sort -u | sed 's#^#[hygiène] fichier parasite : #'
  while IFS= read -r file; do
    [[ -n $file && $file != docs/memoire/* ]] || continue
    # The line number only: the credential itself is never copied.
    grep -noIE -- "$MF_SECRETS" "$d/$file" 2>/dev/null | while IFS=: read -r line match; do
      placeholder "$match" && [[ $file == tests/* ]] || printf '[hygiène] identifiant en clair : %s:%s\n' "$file" "$line"
    done | sort -u
  done <<<"$files"
}

# check_gaps <dir>: every gap of the plugin to the model.
check_gaps() {
  local files
  files=$(visible_files "$1")
  gaps_manifest "$1"
  gaps_root "$1" "$files"
  gaps_memory "$1"
  components_form_errors "$1" "$files"
  gaps_harness "$1" "$files"
  gaps_hygiene "$1" "$files"
}

# @cmd check <dir> — les écarts du plugin au modèle docs/MODELE.md, un par ligne ; lecture seule ; sortie 0 sans écart, 1 sinon
cmd_check() {
  local d gaps
  d=$(abs_dir "${1:-.}") || exit 2
  need jq git
  gaps=$(check_gaps "$d")
  if [[ -z $gaps ]]; then say "aucun écart au modèle"; return 0; fi
  say "$gaps"
  say "$(grep -c . <<<"$gaps") écart(s) au modèle"
  return 1
}
