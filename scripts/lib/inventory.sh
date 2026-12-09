# shellcheck shell=bash
# The inventory: everything that can be read before the first question — the target folder, its
# memory, the lessons, the launcher of the machine, the tools on the machine, the names already
# taken. It reads, never writes, and asks nothing: what it finds is not asked again.

# market_dir: the local copy of the marketplace soon that Claude Code keeps.
market_dir() { printf '%s' "${PLUGIN_FORGE_MARKETPLACE:-$HOME/.claude/plugins/marketplaces/$MARKET_NAME}"; }
# market_names: the plugins the marketplace soon lists, one per line; fails when no copy is found.
market_names() {
  local file
  file=$(market_dir)/.claude-plugin/marketplace.json
  [[ -f $file ]] || return 1
  jq -r '.plugins[]?.name // empty' "$file" 2>/dev/null
}
# installed_ids: the plugins installed on the machine, « name@marketplace », one per line; fails
# when they cannot be listed. PLUGIN_FORGE_INSTALLED stands for `claude plugin list --json`.
installed_ids() {
  if [[ -n ${PLUGIN_FORGE_INSTALLED:-} ]]; then
    [[ -f $PLUGIN_FORGE_INSTALLED ]] || return 1
    jq -r '.[]?.id // empty' "$PLUGIN_FORGE_INSTALLED" 2>/dev/null
  else
    command -v claude >/dev/null 2>&1 || return 1
    claude plugin list --json 2>/dev/null | jq -r '.[]?.id // empty' 2>/dev/null
  fi
}
# joined: stdin lines on one line, « a, b, c ».
joined() { tr '\n' ',' | sed 's/,$//; s/,/, /g'; }

# @cmd inventory <dir> — avant toute question : le dossier visé, sa mémoire (reprise), la mémoire d'un autre format, les leçons, le lanceur du poste (absent, à jour ou périmé), les outils, les noms pris dans la marketplace soon, les plugins installés ; lecture seule
cmd_inventory() {
  local target=${1:-} d name n tool present='' missing='' names ids
  [[ -n $target ]] || die "usage : inventory <dir>"
  need jq git
  if [[ ! -e $target ]]; then
    say "dossier : $target — absent, à créer"
    say "mémoire : aucune — rien à reprendre"
  elif [[ ! -d $target ]]; then die "$target n'est pas un dossier"
  else
    d=$(abs_dir "$target") || exit 2
    name=$(plugin_name "$d")
    n=$(find "$d" -path "$d/.git" -prune -o -type f -print 2>/dev/null | grep -c .)
    if [[ -n $name ]]; then say "dossier : $d — plugin $name $(jq -r '.version // "sans version" | tostring' "$d/.claude-plugin/plugin.json"), $n fichier(s)"
    elif ((n == 0)); then say "dossier : $d — vide, à créer"
    else say "dossier : $d — $n fichier(s), sans plugin (.claude-plugin/plugin.json absent)"; fi
    say "dépôt : $(audit_git "$d")"
    if [[ -f $d/$MEMORY/ETAT.md ]]; then
      say "mémoire : $MEMORY/ — mode $(state_get "$d" mode), phase $(state_get "$d" phase) : reprendre là où le disque le dit (forge.sh resume), sans rien redemander"
      [[ ! -f $d/$MEMORY/AUDIT.md ]] || say "audit : $(audit_get "$d" date) — origine $(audit_get "$d" origine)"
    else
      say "mémoire : aucune — rien à reprendre"
    fi
    names=$(foreign_memory "$d" | joined)
    [[ -z $names ]] || say "mémoire d'un autre format : $names — forge.sh import-memory la reprend sans rien perdre"
    if [[ -n $name ]]; then
      say "composants : $(audit_components "$d")"
      n=$(check_gaps "$d" | grep -c .)
      say "écarts au modèle : $n$( ((n)) && echo " — forge.sh check les liste")"
    fi
  fi
  say "leçons — $(lessons_count) — dans $(lessons_file) : forge.sh lessons show, à relire avant de proposer"
  # The machine's launcher (scripts/lib/atelier.sh): absent, up to date, or left by another version.
  atelier_line
  for tool in bash git jq gh claude; do
    if command -v "$tool" >/dev/null 2>&1; then present+="${present:+, }$tool"; else missing+="${missing:+, }$tool"; fi
  done
  [[ -z $missing ]] || missing=" ; introuvable : $missing — à signaler, rien n'est installé"
  say "outils : $present$missing"
  say "Claude Code : $(claude_version || true)$(command -v claude >/dev/null 2>&1 || echo "introuvable — validation stricte et coût non mesurables")"
  if names=$(market_names); then say "noms pris dans la marketplace $MARKET_NAME : $(joined <<<"$names")"
  else say "marketplace $MARKET_NAME : copie locale introuvable ($(market_dir)) — noms pris inconnus, à vérifier avant de publier"; fi
  if ids=$(installed_ids); then say "plugins installés : $(joined <<<"${ids:-aucun}")"
  else say "plugins installés : inconnus (claude introuvable)"; fi
}

# @cmd name-check <nom> [--github] — un nom de plugin : sa forme, puis s'il est déjà pris dans la marketplace soon ou installé ; avec --github, si le dépôt soonlysoul/<nom> existe ; sortie 0 quand il est libre
cmd_name_check() {
  local name=${1:-} error taken=0 out
  [[ -n $name ]] || die "usage : name-check <nom> [--github]"
  need jq
  error=$(name_error "$name")
  if [[ -n $error ]]; then say "nom $error"; return 1; fi
  if market_names | grep -qxF -- "$name"; then say "pris : $name est déjà dans la marketplace $MARKET_NAME"; taken=1; fi
  if installed_ids | grep -qE "^$name(@|\$)"; then say "pris : un plugin $name est déjà installé ($(installed_ids | grep -E "^$name(@|\$)" | joined))"; taken=1; fi
  if [[ ${2:-} == --github ]]; then
    if ! command -v gh >/dev/null 2>&1; then say "dépôt $OWNER/$name : non vérifié — gh introuvable"
    elif out=$(gh api "repos/$OWNER/$name" --jq .full_name 2>&1); then say "pris : le dépôt $out existe déjà"; taken=1
    elif [[ $out == *404* ]]; then say "dépôt $OWNER/$name : libre"
    else say "dépôt $OWNER/$name : non vérifié — $(one_line "$out" | cut -c1-120)"; fi
  fi
  ((taken)) && return 1
  say "libre : $name — en forme, absent de la marketplace $MARKET_NAME et des plugins installés"
}
