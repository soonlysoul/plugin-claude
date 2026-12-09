# shellcheck shell=bash
# Form of a plugin's components. Standalone (bash, jq, grep, sed, awk): every plugin of the model
# carries this file, so its suite checks its components without plugin-forge.
# components_form_errors <plugin dir> [file list]: one line per error, « [catégorie] détail »,
# nothing when every component keeps the form of docs/MODELE.md.

# shellcheck source=/dev/null
. "$(dirname "${BASH_SOURCE[0]}")/memory-form.sh"

# Frontmatter fields the platform ignores in a plugin's agent.
AGENT_IGNORED='permissionMode|hooks|mcpServers|initialPrompt'

# frontmatter <file>: the YAML block between the first two « --- » lines; fails without one.
frontmatter() {
  awk 'NR == 1 && $0 != "---" { exit 1 } NR > 1 && $0 == "---" { found = 1; exit } NR > 1 { print } END { exit !found }' "$1"
}
# fm_value <file> <key>: the value of a top-level key, a folded or literal block joined on one line.
fm_value() {
  frontmatter "$1" 2>/dev/null | K="$2:" awk '
    index($0, ENVIRON["K"]) == 1 {
      value = substr($0, length(ENVIRON["K"]) + 1); sub(/^[ \t]+/, "", value)
      if (value ~ /^[>|][+-]?$/) value = ""
      inside = 1; next
    }
    inside && /^[ \t]+[^ \t]/ { line = $0; sub(/^[ \t]+/, "", line); value = value (value == "" ? "" : " ") line; next }
    inside { inside = 0 }
    END { gsub(/^["'\'']|["'\'']$/, "", value); print value }'
}
fm_has() { frontmatter "$1" 2>/dev/null | grep -qE "^$2:"; }

# M8 hook form, M9 hook scope; on SessionStart every hook is fail-open (M25).
gaps_hooks() {
  local d=$1 files=$2 hooks_json="$1/hooks/hooks.json" file hooks event matcher type command arg0 on_failure argc timeout label script module
  if [[ ! -e $hooks_json ]]; then
    ! grep -qE '^hooks/scripts/[^/]+\.sh$' <<<"$files" || echo "[hooks] scripts sous hooks/scripts/ sans hooks/hooks.json"
    return
  fi
  if ! jq -e '(.hooks // {}) | type == "object"' "$hooks_json" >/dev/null 2>&1; then
    echo "[hooks] hooks/hooks.json illisible"
    return
  fi
  while IFS= read -r module; do
    [[ -z $module || -f $d/hooks/${module#./} ]] || echo "[hooks] module de hooks absent : hooks/${module#./}"
  done < <(jq -r '.modules[]? // empty' "$hooks_json")
  # One line per hook. Fields are joined by \x1f: read merges consecutive tabs.
  hooks=$(jq -r '(.hooks // {}) | to_entries[] | .key as $event | .value[] | (.matcher // "") as $m
                 | .hooks[] | [$event, $m, (.type // ""), (.command // ""), (.args[0] // ""),
                               (.onFailure // ""), ((.args // []) | length), (.timeout // "")]
                 | map(tostring) | join("\u001f")' "$hooks_json")
  while IFS=$'\x1f' read -r event matcher type command arg0 on_failure argc timeout; do
    [[ -n $event ]] || continue
    label="$event${matcher:+ [$matcher]}${arg0:+ ${arg0##*/}}"
    # Nothing blocks a session at its start — exit code 2 and onFailure « block » block nothing
    # there (fact hook-sessionstart-exit-2-proceeds), and on a hook that sets asyncRewake exit
    # code 2 is the wake-up signal, not a block (M25): whatever its type, a hook on SessionStart is
    # fail-open, and its entry says so — a wake-up hook like any other.
    [[ $event != SessionStart || $on_failure != block ]] \
      || echo "[hooks] $label : un hook SessionStart est fail-open — rien n'y bloque une session : onFailure « continue » attendu"
    # http, mcp_tool, prompt and agent hooks carry no script: the platform checks their form.
    [[ $type == command ]] || continue
    if [[ $command != bash || $argc != 1 ]]; then
      echo "[hooks] $label : forme exec attendue, command « bash » et le script seul dans args ; trouvé command « ${command:0:60} »"
      continue
    fi
    [[ $timeout =~ ^[0-9]+$ ]] || echo "[hooks] $label : timeout non déclaré"
    [[ $event =~ ^(Stop|SubagentStop|TaskCompleted|TeammateIdle)$ || $on_failure == block || $on_failure == continue ]] \
      || echo "[hooks] $label : onFailure non déclaré — block en fail-closed, continue en fail-open"
    if [[ $arg0 != '${CLAUDE_PLUGIN_ROOT}/hooks/scripts/'*.sh ]]; then
      echo "[hooks] $label : script hors de \${CLAUDE_PLUGIN_ROOT}/hooks/scripts/ : $arg0"
      continue
    fi
    script=$d/${arg0#'${CLAUDE_PLUGIN_ROOT}/'}
    if [[ ! -f $script ]]; then echo "[hooks] $label : script absent : $arg0"
    elif [[ $event == SessionStart ]] && grep -q '^# Fail-closed' "$script"; then
      echo "[hooks] $label : un hook SessionStart est fail-open — rien n'y bloque une session : « # Fail-open » attendu en tête du script"
    elif grep -q '^# Fail-closed' "$script" && [[ $on_failure == continue ]]; then
      echo "[hooks] $label : script dit fail-closed, onFailure « continue » ; block attendu"
    elif grep -q '^# Fail-open' "$script" && [[ $on_failure == block && $event != SessionStart ]]; then
      echo "[hooks] $label : script dit fail-open, onFailure « block » ; continue attendu"
    elif ! grep -qE '^# Fail-(closed|open)' "$script"; then
      echo "[hooks] $label : le script ne dit pas « # Fail-closed » ou « # Fail-open » en tête"
    fi
  done <<<"$hooks"
  while IFS= read -r file; do
    [[ $file =~ ^hooks/scripts/[^/]+\.sh$ ]] || continue
    grep -qF "/$file" "$hooks_json" || echo "[hooks] non câblé dans hooks.json : $file"
  done <<<"$files"
}

# M10 scripts, M12 paths.
gaps_scripts() {
  local d=$1 files=$2 file line
  while IFS= read -r file; do
    [[ $file =~ ^(scripts|hooks/scripts|servers|bin|tests)/ ]] || continue
    if [[ $file == *.sh ]] || { [[ $file == bin/* ]] && [[ $(head -c 2 "$d/$file" 2>/dev/null) == '#!' ]] && head -n 1 "$d/$file" | grep -q 'bash'; }; then
      bash -n "$d/$file" 2>/dev/null || echo "[scripts] $file : bash -n échoue"
      line=$(head -n 1 "$d/$file")
      [[ $line != '#!'* || $line == '#!/usr/bin/env bash' ]] || echo "[scripts] $file : première ligne « $line », #!/usr/bin/env bash attendu (chemin fixe absent sous NixOS)"
    fi
  done <<<"$files"
  while IFS= read -r file; do
    [[ $file =~ ^(agents|skills|commands|hooks|scripts|servers|bin|monitors|workflows|output-styles)/|^\.(mcp|lsp)\.json$ ]] || continue
    [[ $file != scripts/facts/* ]] && grep -qI . "$d/$file" 2>/dev/null || continue
    line=$(grep -nE '/(home|Users)/[A-Za-z0-9_.-]+/|/nix/[s]tore/[a-z0-9]{32}-' "$d/$file" | head -n 1 | cut -d: -f1)
    [[ -z $line ]] || echo "[chemins] chemin personnel ou du store : $file:$line"
  done <<<"$files"
}

# cited_paths <dir> <file>: every ${CLAUDE_PLUGIN_ROOT}/… path a file cites must exist.
cited_paths() {
  local path
  while IFS= read -r path; do
    [[ -z $path || -e $1/${path#'${CLAUDE_PLUGIN_ROOT}/'} ]] || echo "[chemins] ${2#"$1"/} cite un chemin absent : $path"
  done < <(grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[A-Za-z0-9_./-]*[A-Za-z0-9_/-]' "$2" 2>/dev/null | sort -u)
}

# M11 skills, M12 commands, M13 agents.
gaps_components() {
  local d=$1 dir file name value rel
  shopt -s nullglob
  for dir in "$d"/skills/*/; do
    name=$(basename "$dir") file=${dir}SKILL.md rel="skills/$name/SKILL.md"
    if [[ ! -f $file ]]; then echo "[skills] skills/$name sans SKILL.md"; continue; fi
    if ! frontmatter "$file" >/dev/null 2>&1; then echo "[skills] $rel sans en-tête YAML"; continue; fi
    value=$(fm_value "$file" name)
    [[ $value == "$name" ]] || echo "[skills] $rel : name « $value », le nom du dossier « $name » attendu"
    value="$(fm_value "$file" description) $(fm_value "$file" when_to_use)"
    if [[ -z ${value// /} ]]; then echo "[skills] $rel : description absente"
    else
      ((${#value} <= 1536)) || echo "[skills] $rel : description et when_to_use de ${#value} caractères, tronqués au-delà de 1 536"
      [[ $(fm_value "$file" disable-model-invocation) == true ]] || grep -qiE '(not for|pas pour|ne pas |do not use)' <<<"$value" \
        || echo "[skills] $rel : description sans frontière — ce que le skill ne fait pas (« Not for … »)"
    fi
    value=$(awk 'f < 2 && $0 == "---" { f++; next } f == 2 && /^#+ / { print; exit }' "$file")
    [[ $value =~ ^##?\ (Key\ rules|Règles\ clés) ]] || echo "[skills] $rel : les règles clés ne sont pas en tête — première section « ## Key rules » attendue"
    cited_paths "$d" "$file"
  done
  for file in "$d"/commands/*.md; do
    [[ -n $(fm_value "$file" description) ]] || echo "[commandes] ${file#"$d"/} : description absente de l'en-tête"
    cited_paths "$d" "$file"
  done
  for file in "$d"/agents/*.md; do
    rel=${file#"$d"/} name=$(basename "$file" .md)
    if ! frontmatter "$file" >/dev/null 2>&1; then echo "[agents] $rel sans en-tête YAML"; continue; fi
    value=$(fm_value "$file" name)
    [[ $value == "$name" ]] || echo "[agents] $rel : name « $value », le nom du fichier « $name » attendu"
    [[ -n $(fm_value "$file" description) ]] || echo "[agents] $rel : description absente"
    fm_has "$file" tools || echo "[agents] $rel : tools non déclaré — sans lui l'agent hérite de tous les outils"
    value=$(frontmatter "$file" | grep -oE "^($AGENT_IGNORED):" | tr -d ':' | tr '\n' ' ')
    [[ -z $value ]] || echo "[agents] $rel : champ que la plateforme ignore dans un agent de plugin : $value"
    cited_paths "$d" "$file"
  done
  shopt -u nullglob
}

# M14 MCP servers.
gaps_mcp() {
  local d=$1 file=$1/.mcp.json server entry path
  [[ -f $file ]] || return 0
  if ! jq -e 'type == "object"' "$file" >/dev/null 2>&1; then echo "[MCP] .mcp.json illisible"; return; fi
  while IFS= read -r server; do
    entry=$(jq -c --arg s "$server" '(.mcpServers // .)[$s]' "$file")
    if jq -e 'has("command")' <<<"$entry" >/dev/null; then
      while IFS= read -r path; do
        [[ -z $path || -e $d/${path#'${CLAUDE_PLUGIN_ROOT}/'} ]] || echo "[MCP] serveur $server : lanceur absent : $path"
      done < <(jq -r '[.command, (.args // [])[]] | .[] | select(type == "string" and startswith("${CLAUDE_PLUGIN_ROOT}/"))' <<<"$entry")
    elif jq -e '(.url // "") | startswith("https://") or startswith("http://localhost") or startswith("http://127.0.0.1") | not' <<<"$entry" >/dev/null; then
      echo "[MCP] serveur $server : ni command ni url en https"
    fi
    ! grep -qE -- "$MF_SECRETS" <<<"$entry" || echo "[MCP] serveur $server : identifiant en clair — une option userConfig sensible ou une variable d'environnement attendue"
  done < <(jq -r '(.mcpServers // .) | keys_unsorted[]' "$file")
}

# M15 the other kinds of components, in the form the documentation gives them. `claude plugin
# validate` reads none of .lsp.json, monitors, themes, workflows, output styles, eval cases, nor
# what a channel is bound to; what it does read (hooks without a script, the hooks module,
# userConfig, dependencies) is checked here too, so a plugin's suite sees it without Claude Code.
LSP_FIELDS='["command","extensionToLanguage","args","transport","env","initializationOptions","settings","workspaceFolder","startupTimeout","shutdownTimeout","requestTimeout","restartOnCrash","maxRestarts","diagnostics"]'
OPTION_FIELDS='["type","title","description","required","default","options","multiple","sensitive","min","max"]'
GRADER_TYPES='regex|tool_used|tool_order|file_exists|llm|baseline'
EVAL_PROMPT_FIELDS='schema_version|name|description|tags|plugins|runs|expected_outcome|model|max_turns|timeout_seconds|allowed_tools|disallowed_tools|append_system_prompt|env'

# _kinds_say <file>: stdin, one defect per line, as « [composants] <file> : <defect> ».
_kinds_say() { sed "s#^#[composants] $1 : #"; }
# _kinds_body <file>: fails when nothing but blank lines follows the frontmatter, if there is one.
_kinds_body() {
  awk 'NR == 1 && $0 == "---" { fm = 1; next } fm == 1 { if ($0 == "---") fm = 2; next } /[^ \t\r]/ { found = 1 } END { exit !found }' "$1" 2>/dev/null
}

# Hooks that carry no script, and the hooks module.
_kinds_hooks() {
  local d=$1 f=hooks/hooks.json module plugin
  [[ -f $d/$f ]] && jq -e '(.hooks // {}) | type == "object"' "$d/$f" >/dev/null 2>&1 || return 0
  plugin=$(jq -r '.name // "" | tostring' "$d/.claude-plugin/plugin.json" 2>/dev/null)
  jq -r --arg p "plugin:$plugin:" --argjson own "$(jq -c '(.mcpServers // .) | keys' "$d/.mcp.json" 2>/dev/null || echo '[]')" '
    ((.hooks // {}) | to_entries[] | .key as $event | .value[]? | (.matcher // "") as $m | .hooks[]?
      | ($event + (if $m == "" then "" else " [" + $m + "]" end)) as $at
      | if .type == "command" then empty
        elif .type == "http" then
          (if (.url | type) == "string" and (.url | test("^https://|^http://(localhost|127\\.0\\.0\\.1)")) then empty
           else $at + " : hook http sans url en https" end)
        elif .type == "mcp_tool" then
          (if (.server | type) != "string" or (.tool | type) != "string" then $at + " : hook mcp_tool sans server ou sans tool"
           elif (.server as $s | $own | index($s)) != null then
             $at + " : hook mcp_tool, serveur « " + .server + " » nommé nu — pour un serveur du plugin, " + $p + .server + " attendu"
           elif (.server | startswith($p)) and ((.server[($p | length):]) as $s | $own | index($s)) == null then
             $at + " : hook mcp_tool, serveur « " + .server + " » absent de .mcp.json"
           else empty end)
        elif .type == "prompt" or .type == "agent" then
          (if (.prompt | type) == "string" and (.prompt | length) > 0 then empty else $at + " : hook " + .type + " sans prompt" end)
        else $at + " : type de hook « " + (.type // "" | tostring) + " » inconnu — command, http, mcp_tool, prompt ou agent" end),
    (if (.modules // [] | type) != "array" then "modules : une liste d’un chemin attendue"
     elif (.modules // [] | length) > 1 then "modules : " + (.modules | length | tostring) + " modules de hooks listés, la plateforme en accepte un seul par plugin"
     else empty end)' "$d/$f" | _kinds_say "$f"
  while IFS= read -r module; do
    module=hooks/${module#./}
    [[ ! -f $d/$module ]] || grep -qE 'export[[:space:]]+(async[[:space:]]+)?function[[:space:]]+register[^A-Za-z0-9_]|export[[:space:]]+(const|let|var)[[:space:]]+register[^A-Za-z0-9_]|export[[:space:]]*\{[^}]*register' "$d/$module" \
      || echo "[composants] $module : module de hooks sans export de register(on) — la plateforme ne le charge pas"
  done < <(jq -r '.modules[]? // empty | strings' "$d/$f" 2>/dev/null)
}

_kinds_lsp() {
  local d=$1 f=.lsp.json
  [[ -f $d/$f ]] || return 0
  if ! jq -e 'type == "object"' "$d/$f" >/dev/null 2>&1; then
    echo "[composants] $f : illisible — un objet JSON, un serveur de langage par clé"
    return
  fi
  jq -r --argjson known "$LSP_FIELDS" 'to_entries[] | ("serveur " + .key + " : ") as $at | .value
    | if type != "object" then $at + "un objet attendu"
      else
        (if (.command | type) != "string" or .command == "" then $at + "command absent — le binaire du serveur de langage"
         elif (.command | test(" ")) and (.command | startswith("/") | not) then $at + "command avec des espaces — le binaire seul, ses arguments dans args"
         else empty end),
        (if (.extensionToLanguage | type) != "object" or (.extensionToLanguage | length) == 0 then
           $at + "extensionToLanguage absent — au moins une extension, comme {\".go\": \"go\"}"
         else (.extensionToLanguage | keys[] | select(startswith(".") | not) | $at + "extension « " + . + " » sans point en tête") end),
        (keys[] | select(. as $k | $known | index($k) == null) | $at + "champ « " + . + " » inconnu de la plateforme")
      end' "$d/$f" | _kinds_say "$f"
}

_kinds_styles_themes() {
  local d=$1 file rel
  for file in "$d"/output-styles/*.md; do
    rel=${file#"$d"/}
    # The platform takes a style without frontmatter; the model wants what the /config picker shows.
    [[ -n $(fm_value "$file" name) && -n $(fm_value "$file" description) ]] \
      || echo "[composants] $rel : en-tête sans name ou sans description — ce que le sélecteur /config affiche"
    _kinds_body "$file" || echo "[composants] $rel : style sans consigne sous l'en-tête"
  done
  for file in "$d"/themes/*.json; do
    rel=${file#"$d"/}
    if ! jq -e 'type == "object"' "$file" >/dev/null 2>&1; then echo "[composants] $rel : illisible — un objet JSON avec name, base et overrides"; continue; fi
    jq -r '(if (.name | type) != "string" or .name == "" then "name absent" else empty end),
           (if (.base | type) != "string" or .base == "" then "base absent — le thème intégré dont il part, comme dark ou light" else empty end),
           (if has("overrides") and (.overrides | type) != "object" then "overrides n’est pas un objet de couleurs" else empty end)' "$file" | _kinds_say "$rel"
  done
}

_kinds_monitors() {
  local d=$1 f=monitors/monitors.json name skill
  [[ -f $d/$f ]] || return 0
  if ! jq -e 'type == "array"' "$d/$f" >/dev/null 2>&1; then
    echo "[composants] $f : illisible — une liste JSON de moniteurs"
    return
  fi
  jq -r 'to_entries[] | ("moniteur " + (.value.name? // (.key + 1) | tostring) + " : ") as $at | .value
    | if type != "object" then $at + "un objet attendu"
      else
        (("name", "command", "description") as $k | select((.[$k] | type) != "string" or .[$k] == "") | $at + $k + " absent"),
        (keys[] | select(. != "name" and . != "command" and . != "description" and . != "when") | $at + "champ « " + . + " » inconnu de la plateforme"),
        (select(has("when") and ((.when | type) != "string" or (.when | test("^(always|on-skill-invoke:.+)$") | not)))
          | $at + "when hors forme — always ou on-skill-invoke:<skill>"),
        (select((.command | type) == "string" and (.command | contains("${user_config.")))
          | $at + "la commande lit ${user_config.…}, qu’un moniteur ne reçoit pas : il ne démarre pas")
      end' "$d/$f" | _kinds_say "$f"
  jq -r '[.[] | objects | .name | strings] | group_by(.)[] | select(length > 1) | "moniteur " + .[0] + " : nom en double"' "$d/$f" | _kinds_say "$f"
  while IFS=$'\t' read -r name skill; do
    [[ -z $skill || -f $d/skills/$skill/SKILL.md ]] || echo "[composants] $f : moniteur $name : when nomme le skill « $skill », absent du plugin"
  done < <(jq -r '.[] | objects | select((.when | type) == "string" and (.when | startswith("on-skill-invoke:"))) | [(.name // "" | tostring), .when[16:]] | @tsv' "$d/$f")
}

_kinds_workflows() {
  local d=$1 file
  for file in "$d"/workflows/*.js; do
    # meta is the first statement, a plain literal: comments and blank lines may come before it.
    awk '
      state == 0 {
        if (comment) { if ($0 ~ /\*\//) comment = 0; next }
        if ($0 ~ /^[ \t\r]*$/ || $0 ~ /^[ \t]*\/\//) next
        if ($0 ~ /^[ \t]*\/\*/) { if ($0 !~ /\*\//) comment = 1; next }
        if ($0 !~ /^export const meta = \{/) { exit }
        state = 1; first = NR
      }
      state == 1 {
        line = " " $0
        if (line ~ /[^A-Za-z0-9_]name[ \t]*:/) name = 1
        if (line ~ /[^A-Za-z0-9_]description[ \t]*:/) description = 1
        if ($0 ~ /^\}/ || (NR == first && $0 ~ /\}[ \t;\r]*$/)) state = 2
      }
      END {
        if (state == 0) { print "la première instruction n’est pas « export const meta = { … } »"; exit }
        if (!name) print "meta sans name"
        if (!description) print "meta sans description"
      }' "$file" | _kinds_say "${file#"$d"/}"
  done
}

# The manifest fields that declare components: channels, userConfig, dependencies.
_kinds_manifest() {
  local d=$1 f=.claude-plugin/plugin.json
  jq -e 'type == "object"' "$d/$f" >/dev/null 2>&1 || return 0
  jq -r --argjson known "$OPTION_FIELDS" --argjson servers "$(jq -c '(.mcpServers // .) | keys' "$d/.mcp.json" 2>/dev/null || echo '[]')" '
    (if has("channels") | not then empty
     elif (.channels | type) != "array" then "channels : une liste attendue"
     else (.channels | to_entries[] | ("channels, entrée " + (.key + 1 | tostring) + " : ") as $at | .value
       | if type != "object" or ((.server | type) != "string") then $at + "server absent — le serveur MCP du plugin qui porte le channel"
         elif (.server as $s | $servers | index($s)) == null then $at + "serveur « " + .server + " » absent de .mcp.json"
         else empty end) end),
    (if has("userConfig") | not then empty
     elif (.userConfig | type) != "object" then "userConfig : un objet attendu, une option par clé"
     else (.userConfig | to_entries[] | ("userConfig, option " + .key + " : ") as $at
       | (select(.key | test("^[A-Za-z_][A-Za-z0-9_]*$") | not) | $at + "clé hors forme — lettres, chiffres et _, sans chiffre en tête"),
         (.value | if type != "object" then $at + "un objet attendu"
           else
             (select((.type | type) != "string" or (.type | test("^(string|number|boolean|directory|file)$") | not))
               | $at + "type « " + (.type // "" | tostring) + " » inconnu — string, number, boolean, directory ou file"),
             (("title", "description") as $k | select((.[$k] | type) != "string" or .[$k] == "") | $at + $k + " absent"),
             (keys[] | select(. as $k | $known | index($k) == null) | $at + "champ « " + . + " » inconnu de la plateforme")
           end)) end),
    (if has("dependencies") | not then empty
     elif (.dependencies | type) != "array" then "dependencies : une liste attendue"
     else (.dependencies | to_entries[] | ("dependencies, entrée " + (.key + 1 | tostring) + " : ") as $at | .value
       | if type == "string" then (select(test("^[A-Za-z0-9][A-Za-z0-9._-]*(@[A-Za-z0-9][A-Za-z0-9._-]*)?$") | not) | $at + "« " + . + " » hors forme — nom ou nom@marketplace")
         elif type == "object" then (select((.name | type) != "string" or .name == "") | $at + "name absent")
         else $at + "un nom de plugin ou un objet {name, marketplace} attendu" end) end)' "$d/$f" | _kinds_say "$f"
}

# Eval cases: a directory under evals/ that holds a prompt.md or a case.yaml.
_kinds_evals() {
  local d=$1 files=$2 file case_dir graders value
  while IFS= read -r case_dir; do
    [[ -n $case_dir ]] || continue
    graders=0
    while IFS= read -r file; do
      [[ $file == "$case_dir"/graders/*.md && $file != "$case_dir"/graders/*/* ]] || continue
      graders=$((graders + 1))
      value=$(fm_value "$d/$file" type)
      [[ $value =~ ^($GRADER_TYPES)$ ]] || echo "[composants] $file : type de grader « $value » inconnu — ${GRADER_TYPES//|/, }"
    done <<<"$files"
    ((graders)) || grep -qE '^graders:' "$d/$case_dir/case.yaml" 2>/dev/null \
      || echo "[composants] $case_dir : cas sans grader — il ne se charge pas ; au moins un graders/<nom>.md"
    if [[ -f $d/$case_dir/prompt.md ]]; then
      _kinds_body "$d/$case_dir/prompt.md" || echo "[composants] $case_dir/prompt.md : prompt vide — le corps est la demande envoyée à Claude"
      value=$(frontmatter "$d/$case_dir/prompt.md" 2>/dev/null | grep -oE '^[A-Za-z_][A-Za-z0-9_-]*:' | tr -d ':' | grep -vxE "$EVAL_PROMPT_FIELDS" | tr '\n' ' ')
      [[ -z $value ]] || echo "[composants] $case_dir/prompt.md : clé d'en-tête inconnue de la plateforme, le cas ne se charge pas : $value"
    else
      grep -qE '^[[:space:]]+prompt:' "$d/$case_dir/case.yaml" 2>/dev/null \
        || echo "[composants] $case_dir : cas sans prompt — prompt.md, ou execution.prompt dans case.yaml"
    fi
  done < <(grep -E '^evals/.+/(prompt\.md|case\.yaml)$' <<<"$files" | grep -vE '^evals/results/|/graders/' | sed -E 's#/[^/]+$##' | sort -u)
}

gaps_kinds() {
  local d=$1 files=$2
  shopt -s nullglob
  _kinds_hooks "$d"
  _kinds_lsp "$d"
  _kinds_styles_themes "$d"
  _kinds_monitors "$d"
  _kinds_workflows "$d"
  _kinds_manifest "$d"
  _kinds_evals "$d" "$files"
  shopt -u nullglob
  # bin/ is accepted by Claude Code and makes the strict validation fail.
  ! grep -qE '^bin/' <<<"$files" \
    || echo "[composants] bin/ : la validation stricte échoue dès que ce dossier existe (claude.ai et Cowork refusent un tel plugin) — un exécutable se range sous scripts/"
}

components_form_errors() {
  local files=${2:-}
  [[ -n $files ]] || files=$(cd "$1" && find . \( -path ./.git -o -name node_modules \) -prune -o -type f -print | sed 's#^\./##')
  gaps_hooks "$1" "$files"
  gaps_scripts "$1" "$files"
  gaps_components "$1"
  gaps_mcp "$1"
  gaps_kinds "$1" "$files"
}
