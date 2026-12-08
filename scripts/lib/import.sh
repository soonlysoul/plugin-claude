# shellcheck shell=bash
# The memory a plugin kept in plugin-plugin's format goes into docs/memoire/. Nothing is lost:
# each original moves, byte for byte, under docs/memoire/import/<its path>; what the new files
# can carry is copied into them, with its source and its date.

# The fiche's keys, and the cadrage lines that take them.
declare -A FICHE_KEYS=(
  ['besoin']='besoin|Besoin' ['pour qui']='utilisateurs|Utilisateurs' ['hors périmètre']='hors périmètre|Hors-périmètre'
  ['critères de succès']='critères de succès|Critères de succès' ['nom']='nom|Contraintes'
  ['langue des identifiants']='langue des identifiants|Langue' ['évaluations payantes']='évals payantes|Composants')

IMPORT_NOTES=()
# import_cadrage <dir> <key> <source> <value> <section> <from>: the line is taken when the cadrage
# still asks it; an answer already written here stays, and the conflict is noted.
import_cadrage() {
  local f=$1/$MEMORY/CADRAGE.md key=$2 src=$3 value current
  value=$(one_line "$4")
  [[ -n $value && $key != *:* ]] || return 1
  current=$(K="- $key : " awk 'index($0, ENVIRON["K"]) == 1 { print substr($0, length(ENVIRON["K"]) + 1); exit }' "$f")
  if [[ -z $current || $current == 'à demander' ]]; then cadrage_put "$1" "$key" "$src" "$value" "$5"
  elif [[ ${current% — \[*} != "$value" ]]; then
    IMPORT_NOTES+=("- conflit : $key — la réponse déjà consignée dans CADRAGE.md est gardée ; celle de $6 reste dans l'original importé")
    return 1
  fi
}

# import_fiche <dir>: the lines of docs/FICHE.md that carry a source go to CADRAGE.md.
import_fiche() {
  local d=$1 file=$1/docs/FICHE.md line section='' component='' key src value target taken=0 open=0 all_said=1 status
  local -a components=()
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $line == '## '* ]]; then section=${line#'## '} component=''
    elif [[ $line =~ ^###\ ([0-9]+\.\ )?(.+)$ && $section == Composants ]]; then component=${BASH_REMATCH[2]}; components+=("$component")
    elif [[ $line =~ ^-\ ([^:]+)\ :\ …$ ]]; then open=$((open + 1))
    elif [[ $line =~ ^-\ ([^:]+)\ :\ \[(dit|ajouté|hypothèse)\]\ (.+)$ ]]; then
      key=${BASH_REMATCH[1]} src=${BASH_REMATCH[2]} value=${BASH_REMATCH[3]}
      [[ $src != ajouté ]] || src=proposé
      if [[ $section == Plugin ]]; then
        target=${FICHE_KEYS[$key]:-$key|Contraintes}
        import_cadrage "$d" "${target%|*}" "$src" "$value" "${target#*|}" docs/FICHE.md && taken=$((taken + 1))
      elif [[ $section == Composants && -n $component ]]; then
        [[ $src == dit ]] || all_said=0
        import_cadrage "$d" "$component, $key" "$src" "$value" Composants docs/FICHE.md && taken=$((taken + 1))
      fi
    fi
  done <"$file"
  if ((${#components[@]})); then
    value=$(printf '%s ; ' "${components[@]}")
    import_cadrage "$d" composants "$( ((all_said)) && echo dit || echo proposé)" "${value% ; }" Composants docs/FICHE.md && taken=$((taken + 1))
  fi
  status=$(sed -n -E 's/^\*\*Statut : (.*)\*\*$/\1/p' "$file" | head -n 1)
  IMPORT_NOTES+=("- docs/FICHE.md → $MEMORY/import/docs/FICHE.md — $taken ligne(s) reprise(s) dans CADRAGE.md, $open restée(s) à demander ; statut d'origine « ${status:-inconnu} » ; commits prévus et suivi : dans l'original")
}

# strip_dots <text>: without the periods plugin-plugin's line form added at the end.
strip_dots() {
  local v=$1
  while [[ $v == *. || $v == *' ' ]]; do v=${v%?}; done
  printf '%s' "$v"
}

# import_decisions <dir>: « - date — question → choix. Raison : … » lines go to DECISIONS.md, at
# their own date.
import_decisions() {
  local d=$1 file=$1/.plugin-plugin/decisions.md line reason by taken=0 unread=0
  while IFS= read -r line || [[ -n $line ]]; do
    [[ $line == '- '* ]] || continue
    if [[ $line =~ ^-\ ([0-9]{4}-[0-9]{2}-[0-9]{2})\ —\ (.+)\ →\ (.+)\.\ Raison\ :\ (.+)$ ]]; then
      reason=${BASH_REMATCH[4]} by="Soon ou Claude — non consigné par plugin-plugin"
      if [[ $reason == *'Décision déléguée, révisable.' ]]; then
        reason=${reason%'Décision déléguée, révisable.'} by="Claude, par délégation de Soon"
      fi
      printf '\n## %s — %s\n\n- choix : %s\n- alternatives écartées : non consignées par plugin-plugin\n- raison : %s\n- tranché par : %s\n- révisable : oui\n' \
        "${BASH_REMATCH[1]}" "$(one_line "${BASH_REMATCH[2]}")" "$(strip_dots "$(one_line "${BASH_REMATCH[3]}")")" \
        "$(strip_dots "$(one_line "$reason")")" "$by" >>"$d/$MEMORY/DECISIONS.md"
      taken=$((taken + 1))
    else unread=$((unread + 1)); fi
  done <"$file"
  IMPORT_NOTES+=("- .plugin-plugin/decisions.md → $MEMORY/import/.plugin-plugin/decisions.md — $taken décision(s) reprise(s) dans DECISIONS.md$( ((unread)) && echo ", $unread ligne(s) non reconnue(s) gardée(s) dans l'original")")
}

# import_approvals <dir>: each approval plugin-plugin recorded becomes a fact of the journal, at
# its date. A fact, never an approval of a plan of this format.
import_approvals() {
  local d=$1 file=$1/.plugin-plugin/approvals.log date doc hash quote taken=0
  while IFS=$'\t' read -r date doc hash quote || [[ -n $date ]]; do
    [[ -n $date ]] || continue
    [[ $date =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2} ]] || date=$(today)
    FORGE_TODAY=${date:0:10} journal_add "$d" import "approbation de ${doc:-document inconnu} (plugin-plugin)" - \
      "« ${quote:-sans citation} », empreinte ${hash:0:12} — un fait importé, qui ne vaut pas accord"
    taken=$((taken + 1))
  done <"$file"
  IMPORT_NOTES+=("- .plugin-plugin/approvals.log → $MEMORY/import/.plugin-plugin/approvals.log — $taken approbation(s) au JOURNAL.md, comme faits : aucune ne vaut accord")
}

# import_progress <dir>: PROGRESS.md is summed up in one line of the journal.
import_progress() {
  local d=$1 file=$1/PROGRESS.md phases finished
  phases=$(grep -cE '^## Phase ' "$file")
  finished=$(grep -cE '^## Phase .* — terminée$' "$file")
  journal_add "$d" import "PROGRESS.md (plugin-plugin)" - "$phases phase(s) dont $finished terminée(s) — le détail est dans $MEMORY/import/PROGRESS.md"
  IMPORT_NOTES+=("- PROGRESS.md → $MEMORY/import/PROGRESS.md — $phases phase(s) dont $finished terminée(s), résumées en une ligne au JOURNAL.md")
}

# import_move <dir> <path>: the original moves under docs/memoire/import/, never over a file.
import_move() {
  local from=$1/$2 to=$1/$MEMORY/import/$2 n=1
  while [[ -e $to ]]; do n=$((n + 1)); to=$1/$MEMORY/import/$2.$n; done
  mkdir -p "$(dirname "$to")" && mv "$from" "$to"
}

# import_memory <dir>: imports what foreign_memory finds; fails when there is nothing to import.
import_memory() {
  local d=$1 paths path file
  paths=$(foreign_memory "$d")
  [[ -n $paths ]] || return 1
  [[ -f $d/$MEMORY/AUDIT.md ]] || audit_write "$d"
  IMPORT_NOTES=()
  [[ ! -f $d/docs/FICHE.md ]] || import_fiche "$d"
  [[ ! -f $d/.plugin-plugin/decisions.md ]] || import_decisions "$d"
  [[ ! -f $d/.plugin-plugin/approvals.log ]] || import_approvals "$d"
  [[ ! -f $d/PROGRESS.md ]] || import_progress "$d"
  while IFS= read -r file; do
    [[ $file =~ ^\.plugin-plugin/(decisions\.md|approvals\.log)$ ]] \
      || IMPORT_NOTES+=("- $file → $MEMORY/import/$file — gardé tel quel, sans ligne reprise")
  done < <(cd "$d" && find .plugin-plugin -type f 2>/dev/null | sort)
  while IFS= read -r path; do import_move "$d" "$path"; done <<<"$paths"
  section_append "$d/$MEMORY/AUDIT.md" 'Mémoire importée' "${IMPORT_NOTES[@]}"
  state_write "$d"
  grep -rIlE -- "$MF_SECRETS" "$d/$MEMORY/import" >/dev/null 2>&1 \
    && warn "attention : un original importé porte un identifiant en clair — forge.sh memory-check dit où ; à retirer à la main, la mémoire n'en garde aucun"
  printf '%s\n' "${IMPORT_NOTES[@]}"
}

# @cmd import-memory <dir> — reprend dans docs/memoire/ la mémoire au format de plugin-plugin (docs/FICHE.md, PROGRESS.md, .plugin-plugin/) ; les originaux sont gardés, octet pour octet, sous docs/memoire/import/
cmd_import_memory() {
  local d
  d=$(abs_dir "${1:-}") || exit 2
  need jq git
  jq -e 'type == "object"' "$d/.claude-plugin/plugin.json" >/dev/null 2>&1 || die "pas de plugin dans $d : .claude-plugin/plugin.json absent ou illisible"
  import_memory "$d" || { say "rien à importer : ni docs/FICHE.md, ni PROGRESS.md, ni .plugin-plugin/"; return 0; }
  say "mémoire importée — les originaux sont sous $MEMORY/import/, le détail dans $MEMORY/AUDIT.md"
}
