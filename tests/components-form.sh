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

# M8 hook form, M9 hook scope.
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
    label="$event${matcher:+ [$matcher]} ${arg0##*/}"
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
    elif grep -q '^# Fail-closed' "$script" && [[ $on_failure == continue ]]; then
      echo "[hooks] $label : script dit fail-closed, onFailure « continue » ; block attendu"
    elif grep -q '^# Fail-open' "$script" && [[ $on_failure == block ]]; then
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

# M15 the other kinds of components.
gaps_kinds() { :; }

components_form_errors() {
  local files=${2:-}
  [[ -n $files ]] || files=$(cd "$1" && find . \( -path ./.git -o -name node_modules \) -prune -o -type f -print | sed 's#^\./##')
  gaps_hooks "$1" "$files"
  gaps_scripts "$1" "$files"
  gaps_components "$1"
  gaps_mcp "$1"
  gaps_kinds "$1" "$files"
}
