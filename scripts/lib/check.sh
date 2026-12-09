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

# --- the context of a plugin: its usage memory, the hook that gives it back, the switch --------
# What forge.sh add usage-memory and add resume lay (scripts/lib/usage.sh), read back from the two
# markers. A plugin without a state script has none of these gaps, and a state without a resume
# hook has none either: both are choices of the interview.

# marked <dir> <files> <folder> <marker word>: the scripts of the folder whose second line starts
# as the marker does — in form or not —, one relative path per line, in a stable order.
marked() {
  local file
  while IFS= read -r file; do
    [[ $file == "$3"/*.sh && ${file#"$3"/} != */* ]] || continue
    [[ $(sed -n 2p "$1/$file" 2>/dev/null) == "# $4:"* ]] && printf '%s\n' "$file"
  done < <(LC_ALL=C sort <<<"$2")
  return 0
}
# assigned <script> <name>: the value the script gives <name> on its line of assignments, the
# first that starts with « PLUGIN= »; nothing when it gives none.
assigned() {
  local line
  line=$(grep -m 1 '^PLUGIN=' "$1" 2>/dev/null)
  [[ " $line " =~ \ $2=([^ ]*)\  ]] && printf '%s\n' "${BASH_REMATCH[1]}"
  return 0
}
# state_lines <script>: every line of the script that sets where the state lives.
state_lines() { grep -E '(^|[^A-Za-z0-9_${])STATE_FILE=' "$1" 2>/dev/null | grep -vE '^[[:space:]]*#'; }
# key_rules <SKILL.md>: the lines of the key rules of a skill, from their heading to the next
# one, outside the frontmatter and outside a code block — where forge.sh add resume writes.
key_rules() {
  awk 'NR == 1 && $0 == "---" { fm = 1; next } fm == 1 { if ($0 == "---") fm = 2; next }
       /^(```|~~~)/ { fence = !fence } fence { next }
       /^#+ / { inside = ($0 ~ /^##? (Key rules|Règles clés)/); next } inside' "$1" 2>/dev/null
}

# M24 usage memory: the marker of a state script, where its state lives, its bounds.
gaps_usage() {
  local d=$1 file second scope max plugin name want found detail value word
  local -a words
  plugin=$(jq -r '.name // "" | tostring' "$d/.claude-plugin/plugin.json" 2>/dev/null)
  while IFS= read -r file; do
    [[ -n $file ]] || continue
    second=$(sed -n 2p "$d/$file")
    if [[ ! $second =~ $USAGE_MARKER || ${BASH_REMATCH[2]} -gt $USAGE_MAX_LINES ]]; then
      # Why the marker is refused: its scope first, then its bound, then anything else.
      scope='-' max='-'
      read -ra words <<<"${second#'# usage-memory:'}"
      for word in ${words[@]+"${words[@]}"}; do
        case $word in scope=*) scope=${word#scope=} ;; max=*) max=${word#max=} ;; esac
      done
      if [[ $scope == - ]]; then detail="marqueur sans portée — ligne 2 : « # usage-memory: scope=<user|project> max=<n> »"
      elif [[ $scope != user && $scope != project ]]; then detail="portée « $scope » — user, le poste de l'utilisateur, ou project, son projet"
      elif [[ $max == - ]]; then detail="marqueur sans borne — ligne 2 : « # usage-memory: scope=<user|project> max=<n> »"
      elif [[ ! $max =~ ^[1-9][0-9]{0,2}$ ]] || ((max > USAGE_MAX_LINES)); then detail="borne « $max » — un nombre de lignes d'état, de 1 à $USAGE_MAX_LINES"
      else detail="marqueur hors forme — ligne 2 : « # usage-memory: scope=<user|project> max=<n> », rien d'autre"; fi
      echo "[mémoire à l'usage] $file : $detail"
      continue
    fi
    scope=${BASH_REMATCH[1]} max=${BASH_REMATCH[2]}
    name=${file##*/}
    name=${name%.sh}
    # Where the state lives: the one line of the rule (usage_state_file), in a folder named after
    # the plugin, in a file named after the script.
    want=$(usage_state_file "$scope")
    found=$(state_lines "$d/$file")
    if [[ $found != "$want" ]]; then
      detail="portée $scope : la ligne « $want » attendue, seule à dire où vit l'état"
      case $found in
        '') detail+=" ; aucune trouvée" ;;
        *CLAUDE_PLUGIN_DATA*) detail+=" — jamais \${CLAUDE_PLUGIN_DATA}, supprimé à la désinstallation" ;;
        *CLAUDE_PLUGIN_ROOT* | *BASH_SOURCE* | *dirname* | *'$0'*) detail+=" — jamais le dossier du plugin, qui change à chaque mise à jour" ;;
      esac
      echo "[mémoire à l'usage] $file : l'état n'est pas rangé là où le modèle le dit — $detail"
    else
      value=$(assigned "$d/$file" PLUGIN)
      [[ $value == "$plugin" ]] \
        || echo "[mémoire à l'usage] $file : l'état n'est pas rangé là où le modèle le dit — PLUGIN=« $value » : le dossier de l'état porte le nom du plugin, $plugin"
      value=$(assigned "$d/$file" NAME)
      [[ $value == "$name" ]] \
        || echo "[mémoire à l'usage] $file : l'état n'est pas rangé là où le modèle le dit — NAME=« $value » : le fichier d'état porte le nom du script, $name"
    fi
    # The bounds the script holds: the lines of its marker, the bytes every usage memory shares.
    value=$(assigned "$d/$file" MAX_LINES)
    [[ $value == "$max" ]] || echo "[mémoire à l'usage] $file : bornes — MAX_LINES=« $value », la borne du marqueur attendue, $max"
    value=$(assigned "$d/$file" MAX_LINE_BYTES)
    [[ $value =~ ^[1-9][0-9]{0,8}$ ]] && ((value <= USAGE_LINE_BYTES)) \
      || echo "[mémoire à l'usage] $file : bornes — MAX_LINE_BYTES=« $value », $USAGE_LINE_BYTES octets par ligne au plus"
    value=$(assigned "$d/$file" MAX_BYTES)
    [[ $value =~ ^[1-9][0-9]{0,8}$ ]] && ((value <= USAGE_BYTES)) \
      || echo "[mémoire à l'usage] $file : bornes — MAX_BYTES=« $value », $USAGE_BYTES octets en tout au plus"
  done < <(marked "$d" "$2" scripts usage-memory)
}

# M25 resume hook: the state it gives back exists and is read where its script writes it; the
# hook is wired on SessionStart for every source, once per state, and never exits otherwise than 0.
# That a hook on SessionStart is fail-open and tested is said by [hooks] and [harnais]. A wake-up
# hook — asyncRewake on SessionStart — carries no resume marker: it is held to [hooks] and
# [harnais] alone, and its exit code 2, the wake-up signal, is not a resume hook's exit.
# M26 switch: the rule stands in the key rules of the skill the hook names — it names the command
# of the state and the hook.
gaps_resume() {
  local d=$1 hooks_json="$1/hooks/hooks.json" file second memory skill state scope found matchers matcher source covered missing call
  local list='^[A-Za-z0-9_|, -]+$'
  local -A first=()
  while IFS= read -r file; do
    [[ -n $file ]] || continue
    second=$(sed -n 2p "$d/$file")
    if [[ ! $second =~ $USAGE_RESUME_MARKER ]]; then
      echo "[reprise] $file : marqueur hors forme — ligne 2 : « # usage-resume: memory=<état> skill=<skill> », rien d'autre"
      continue
    fi
    memory=${BASH_REMATCH[1]} skill=${BASH_REMATCH[2]}
    if [[ -n ${first[$memory]-} ]]; then echo "[reprise] $file : l'état « $memory » est déjà rendu par ${first[$memory]} — un seul hook de reprise par état"
    else first[$memory]=$file; fi
    state=scripts/$memory.sh scope=''
    if found=$(usage_marker "$d/$state"); then scope=${found% *}
    else echo "[reprise] $file : rend l'état « $memory », que $state ne tient pas — un script d'état avec son marqueur attendu (forge.sh add <dir> usage-memory)"; fi
    [[ -f $d/skills/$skill/SKILL.md ]] || echo "[reprise] $file : nomme le skill « $skill », que le plugin n'a pas — skills/$skill/SKILL.md attendu"
    # The hook reads where the script writes: the same line, the same plugin, the same name.
    if [[ -n $scope ]] && [[ $(state_lines "$d/$file") != "$(state_lines "$d/$state")" \
      || $(assigned "$d/$file" PLUGIN) != "$(assigned "$d/$state" PLUGIN)" || $(assigned "$d/$file" NAME) != "$(assigned "$d/$state" NAME)" ]]; then
      echo "[reprise] $file : ne lit pas l'état là où $state l'écrit — la même ligne STATE_FILE, le même PLUGIN et le même NAME attendus"
    fi
    # Its entries on SessionStart, and what their matchers let through: an absent or empty matcher
    # and « * » take every source, a list takes the sources it names, anything else is a regular
    # expression.
    if ! matchers=$(jq -r --arg a "\${CLAUDE_PLUGIN_ROOT}/$file" '
        [(.hooks.SessionStart // [])[] | select(any(.hooks[]?; (.args // [])[0] == $a)) | .matcher // ""]
        | if length == 0 then error("none") else .[] end' "$hooks_json" 2>/dev/null); then
      echo "[reprise] $file : non câblé sur SessionStart — l'événement qui rend l'état à une session neuve"
    else
      missing=''
      for source in ${USAGE_RESUME_SOURCES//|/ }; do
        covered=0
        while IFS= read -r matcher; do
          if [[ -z $matcher || $matcher == '*' ]]; then covered=1
          elif [[ $matcher =~ $list ]]; then
            matcher=${matcher//,/|}
            [[ "|${matcher// /}|" != *"|$source|"* ]] || covered=1
          elif [[ $source =~ $matcher ]]; then covered=1; fi
        done <<<"$matchers"
        ((covered)) || missing+="${missing:+, }$source"
      done
      [[ -z $missing ]] \
        || echo "[reprise] $file : SessionStart [${matchers//$'\n'/ ; }] ne couvre pas toutes les sources — sans le hook : $missing ; $USAGE_RESUME_SOURCES attendu"
    fi
    ! grep -vE '^[[:space:]]*#' "$d/$file" | grep -qE '(^|[^A-Za-z0-9_])exit[[:space:]]+[1-9]' \
      || echo "[reprise] $file : une sortie autre que 0 — un hook de reprise sort toujours 0, quoi qu'il lise"
    if [[ -n $scope && -f $d/skills/$skill/SKILL.md ]]; then
      call=$(usage_call "$memory" "$scope")
      key_rules "$d/skills/$skill/SKILL.md" | grep -F -- "$file" | grep -qF -- "$call" \
        || echo "[reprise] skills/$skill/SKILL.md : la règle de bascule de $file manque — sous les règles clés, une ligne qui nomme la commande de l'état, « $call », et le hook (forge.sh add <dir> resume)"
    fi
  done < <(marked "$d" "$2" hooks/scripts usage-resume)
}

# M16 harness; M24 the test of a state and the shared checker of its form.
gaps_harness() {
  local d=$1 files=$2 file name states=0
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
    elif [[ $file =~ ^scripts/([^/]+)\.sh$ && $(sed -n 2p "$d/$file" 2>/dev/null) == '# usage-memory:'* ]]; then
      name="tests/integration/test_usage_${BASH_REMATCH[1]//-/_}.sh" states=1
      [[ -f $d/$name ]] || echo "[harnais] $file sans le test de la forme de son état, $name"
    fi
  done <<<"$files"
  ((states == 0)) || [[ -f $d/tests/usage-form.sh ]] || echo "[harnais] tests/usage-form.sh absent : le contrôle de forme d'une mémoire à l'usage"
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
  gaps_usage "$1" "$files"
  gaps_resume "$1" "$files"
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
