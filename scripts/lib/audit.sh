# shellcheck shell=bash
# The audit of an existing plugin, before any change: where it comes from, what it holds, its
# gaps to the model. Written to docs/memoire/AUDIT.md; nothing else of the plugin is touched.

# The memory another tool kept: plugin-plugin's fiche, progress log and private folder.
FOREIGN_MEMORY=(docs/FICHE.md PROGRESS.md .plugin-plugin)

# foreign_memory <dir>: the paths of another format's memory still in place, one per line.
foreign_memory() {
  local path
  for path in "${FOREIGN_MEMORY[@]}"; do [[ ! -e $1/$path ]] || printf '%s\n' "$path"; done
}

# audit_get <dir> <key>: the value of a header line of AUDIT.md.
audit_get() { sed -n -E "s/^- $2 : (.*)\$/\1/p" "$1/$MEMORY/AUDIT.md" 2>/dev/null | head -n 1; }

# no_userinfo: a URL without the credentials it may carry; no e-mail address either.
no_userinfo() { sed -E "s#://[^/@ ]*@#://#g; s/$MF_EMAIL/<adresse retirée>/g"; }

# audit_origin <dir>: « Soon », or « tiers — <auteur>, <source> ». A guess from the manifest and
# the remote: Soon's word wins (audit --origine).
audit_origin() {
  local pj=$1/.claude-plugin/plugin.json author source remote
  author=$(jq -r '.author | if type == "object" then (.name // "") else (. // "") end | tostring' "$pj" 2>/dev/null)
  source=$(jq -r '(.repository // .homepage // "") | if type == "object" then (.url // "") else tostring end' "$pj" 2>/dev/null)
  remote=$(git -C "$1" remote get-url origin 2>/dev/null | no_userinfo)
  if [[ ${author,,} =~ ^(soon|soonlysoul)$ ]]; then echo Soon
  elif [[ -z $author && "$source $remote" =~ github\.com[:/]$OWNER/ ]]; then echo Soon
  else one_line "tiers — ${author:-auteur inconnu}, ${source:-${remote:-source inconnue}}" | no_userinfo
  fi
}

# audit_licence <dir>: the licence the manifest declares, else the one the LICENSE file names.
audit_licence() {
  local value file
  value=$(jq -r '.license // "" | tostring' "$1/.claude-plugin/plugin.json" 2>/dev/null)
  if [[ -z $value ]]; then
    file=$(find "$1" -maxdepth 1 -type f \( -name 'LICENSE*' -o -name 'COPYING*' \) 2>/dev/null | sort | head -n 1)
    [[ -z $file ]] || value=$(grep -m 1 -oiE 'MIT License|Apache License|GNU (Affero |Lesser )?General Public License|BSD [0-9]-Clause|Mozilla Public License|ISC License|The Unlicense' "$file")
  fi
  one_line "${value:-non déclarée}"
}

# audit_components <dir>: what the plugin provides, counted from its files — « skills (2), hooks (1) ».
audit_components() {
  local d=$1 out='' kind n
  local -A count=()
  count[skills]=$(find "$d/skills" -mindepth 2 -maxdepth 2 -name SKILL.md 2>/dev/null | grep -c .)
  count[commands]=$(find "$d/commands" -name '*.md' 2>/dev/null | grep -c .)
  count[agents]=$(find "$d/agents" -name '*.md' 2>/dev/null | grep -c .)
  count[hooks]=$(jq '[(.hooks // {})[]?[]?.hooks[]?] | length' "$d/hooks/hooks.json" 2>/dev/null || echo 0)
  count[serveurs MCP]=$(jq '(.mcpServers // .) | length' "$d/.mcp.json" 2>/dev/null || echo 0)
  count[serveurs LSP]=$(jq 'length' "$d/.lsp.json" 2>/dev/null || echo 0)
  for kind in output-styles themes monitors workflows bin; do
    count[$kind]=$(find "$d/$kind" -type f 2>/dev/null | grep -c .)
  done
  for kind in skills commands agents hooks 'serveurs MCP' 'serveurs LSP' output-styles themes monitors workflows bin; do
    n=${count[$kind]:-0}
    [[ $n =~ ^[0-9]+$ ]] && ((n > 0)) && out+="${out:+, }$kind ($n)"
  done
  printf '%s' "${out:-aucun}"
}

# audit_git <dir>: the repository the plugin lives in.
audit_git() {
  local d=$1 top changed
  top=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || { echo "pas de dépôt git"; return; }
  changed=$(git -C "$d" status --porcelain -- . 2>/dev/null | grep -c .)
  printf 'branche %s, %s commit(s), %s' "$(git -C "$d" rev-parse --abbrev-ref HEAD 2>/dev/null)" \
    "$(git -C "$d" rev-list --count HEAD 2>/dev/null || echo 0)" "$( ((changed)) && echo "$changed fichier(s) non commité(s)" || echo "arbre propre")"
  [[ $top == "$d" ]] || printf ' — le dépôt est %s, le plugin en est un sous-dossier' "$top"
  echo
}

# audit_validation <dir>: the verdict of the strict validation, in one line.
audit_validation() {
  local out
  command -v claude >/dev/null 2>&1 || { echo "non lancée — claude introuvable"; return; }
  if out=$(claude plugin validate "$1" --strict 2>&1); then echo "verte (Claude Code $(claude_version))"
  else echo "rouge (Claude Code $(claude_version)) — $(one_line "$(grep -E '^[[:space:]]*(>|❯|✘|×)' <<<"$out" | head -n 1)" | cut -c1-200)"; fi
}

# audit_write <dir> [origin]: AUDIT.md written whole. The memory is laid first when the plugin has
# none. A second audit refreshes the state and the gaps; where the plugin comes from and what was
# imported stay as first written — after a move to the model they can no longer be read back.
audit_write() {
  local d=$1 origin=${2:-} m=$1/$MEMORY f name licence first imported gaps intro repo
  f=$m/AUDIT.md
  name=$(plugin_name "$d")
  # The repository as found, before the memory is laid.
  repo=$(audit_git "$d")
  [[ -f $m/ETAT.md ]] || cmd_memory_init "$d" modifier "${name:-$(basename "$d")}" >/dev/null
  [[ -n $origin ]] || origin=$(audit_get "$d" origine)
  [[ -n $origin ]] || origin=$(audit_origin "$d")
  licence=$(audit_get "$d" "licence d'origine")
  [[ -n $licence ]] || licence=$(audit_licence "$d")
  first=$(audit_get "$d" "nom d'origine")
  [[ -n $first ]] || first=${name:-$(basename "$d")}
  imported=$(awk '/^## / { inside = ($0 == "## Mémoire importée"); next } inside && /^- /' "$f" 2>/dev/null)
  intro=$(
    printf '# Audit — %s\n\nL'"'"'état du plugin avant modification. L'"'"'origine et la mémoire importée ne se réécrivent pas.\n\n' "${name:-$(basename "$d")}"
    printf -- "- date : %s\n- origine : %s\n- licence d'origine : %s\n- nom d'origine : %s\n" "$(today)" "$origin" "$licence" "$first"
  )
  # The gaps are judged with the origin already written: a third-party plugin keeps its licence.
  printf '%s\n\n## État trouvé\n\n## Écarts au modèle\n\n## Mémoire importée\n' "$intro" >"$f"
  gaps=$(check_gaps "$d" | no_userinfo)
  {
    printf '%s\n\n## État trouvé\n\n' "$intro"
    printf -- '- manifeste : %s\n' "$(one_line "$(jq -r '"\(.name // "sans nom") \(.version // "sans version") — « \((.description // "sans description") | tostring | .[0:160]) »"' "$d/.claude-plugin/plugin.json" 2>/dev/null || echo "absent ou illisible")" | no_userinfo)"
    printf -- '- dépôt : %s\n' "$repo"
    printf -- '- composants : %s\n' "$(audit_components "$d")"
    printf -- '- tests : %s\n' "$([[ -f $d/tests/run-all.sh ]] && echo "tests/run-all.sh" || echo "pas de suite tests/run-all.sh — $(find "$d/tests" "$d/test" -type f 2>/dev/null | grep -c .) fichier(s) de test")"
    printf -- '- validation stricte : %s\n' "$(audit_validation "$d")"
    printf -- "- mémoire d'un autre format : %s\n" "$(foreign_memory "$d" | tr '\n' ' ' | sed 's/ $//; s/ /, /g; s/^$/aucune/')"
    printf '\n## Écarts au modèle\n\n'
    if [[ -n $gaps ]]; then sed 's/^/- /' <<<"$gaps"; else echo "- aucun"; fi
    printf '\n## Mémoire importée\n\n'
    if [[ -n $imported ]]; then printf '%s\n' "$imported"; else echo "- aucune"; fi
  } >"$f.tmp"
  mv "$f.tmp" "$f"
  journal_add "$d" audit "forge.sh audit" 0 "origine : $origin ; $(grep -c . <<<"$gaps") écart(s) au modèle"
}

# @cmd audit <dir> [--origine <Soon|tiers — auteur, source>] — avant de modifier : écrit docs/memoire/AUDIT.md (origine, état trouvé, écarts au modèle) et pose la mémoire si elle manque ; ne touche à rien d'autre
cmd_audit() {
  local d origin=''
  d=$(abs_dir "${1:-}") || exit 2
  need jq git
  if [[ ${2:-} == --origine ]]; then
    origin=$(one_line "${3:-}")
    [[ $origin == Soon || $origin =~ ^tiers\ —\ .+,\ .+$ ]] || die "origine « $origin » hors forme — « Soon » ou « tiers — <auteur>, <source> »"
  fi
  jq -e 'type == "object"' "$d/.claude-plugin/plugin.json" >/dev/null 2>&1 \
    || die "pas de plugin dans $d : .claude-plugin/plugin.json absent ou illisible — pour un plugin neuf, le skill new"
  audit_write "$d" "$origin"
  say "audit écrit : $MEMORY/AUDIT.md"
  say "origine : $(audit_get "$d" origine) — licence d'origine : $(audit_get "$d" "licence d'origine")"
  say "$(awk '/^## / { inside = ($0 == "## Écarts au modèle"); next } inside && /^- \[/ { n++ } END { print n + 0 }' "$d/$MEMORY/AUDIT.md") écart(s) au modèle — forge.sh check les liste, forge.sh conform corrige ce qui est mécanique"
  [[ -z $(foreign_memory "$d") ]] || say "mémoire d'un autre format trouvée : forge.sh import-memory la reprend sans rien perdre"
}
