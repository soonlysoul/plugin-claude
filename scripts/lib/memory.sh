# shellcheck shell=bash
# The memory of a managed plugin, docs/memoire/: written as the work goes, read first on resume.
# After a compaction or a cut, the disk is the authority.

# shellcheck source=/dev/null
. "$FORGE_ROOT/tests/memory-form.sh"

MODES=$MF_MODES
PHASES='inventaire|interview|plan|accord|travail|bilan|terminé'

# mem_dir <dir>: the absolute plugin directory, whose memory must exist.
mem_dir() {
  local d
  d=$(abs_dir "${1:-}") || exit 2
  [[ -f $d/$MEMORY/ETAT.md ]] || die "pas de mémoire dans $d/$MEMORY — forge.sh memory-init, ou rien à reprendre"
  printf '%s' "$d"
}

# has_prefix <file> <prefix>: a line of the file starts with the prefix.
has_prefix() { P=$2 awk 'index($0, ENVIRON["P"]) == 1 { found = 1; exit } END { exit !found }' "$1"; }

# replace_line <file> <prefix> <new line>: the first line starting with the prefix is replaced.
replace_line() {
  local file=$1 prefix=$2 new=$3 line replaced=0 tmp
  tmp=$(mktemp)
  while IFS= read -r line || [[ -n $line ]]; do
    if ((!replaced)) && [[ $line == "$prefix"* ]]; then printf '%s\n' "$new"; replaced=1
    else printf '%s\n' "$line"; fi
  done <"$file" >"$tmp"
  cat "$tmp" >"$file"
  rm -f "$tmp"
}

# section_append <file> <section> <line...>: the lines become the last of the section; a lone
# « - aucun » placeholder gives way.
section_append() {
  local file=$1 section=$2 i start=-1 end last
  local -a lines
  shift 2
  mapfile -t lines <"$file"
  end=${#lines[@]}
  for i in "${!lines[@]}"; do
    if ((start < 0)); then
      [[ ${lines[i]} == "## $section" ]] && start=$i
    elif [[ ${lines[i]} == '## '* ]]; then
      end=$i
      break
    fi
  done
  ((start >= 0)) || die "section « ## $section » absente de ${file##*/}"
  last=$((end - 1))
  while ((last > start)) && [[ -z ${lines[last]} ]]; do last=$((last - 1)); done
  {
    if [[ ${lines[last]} =~ ^-\ aucune?$ ]]; then printf '%s\n' "${lines[@]:0:last}"
    elif ((last == start)); then printf '%s\n' "${lines[@]:0:last+1}" ""
    else printf '%s\n' "${lines[@]:0:last+1}"; fi
    printf '%s\n' "$@"
    if ((end < ${#lines[@]})); then printf '\n'; printf '%s\n' "${lines[@]:end}"; fi
  } >"$file"
}

# --- ETAT.md ---------------------------------------------------------------------------------

state_get() { sed -n -E "s/^- $2 : (.*)\$/\1/p" "$1/$MEMORY/ETAT.md" 2>/dev/null | head -n 1; }
# state_field <state text> <key>: the same value, read in the text of a state.
state_field() { sed -n -E "s/^- $2 : (.*)\$/\1/p" <<<"$1" | head -n 1; }

# capped <max> <more>: stdin lines, the first <max> kept, the rest counted.
capped() {
  awk -v max="$1" -v more="$2" 'NR <= max { print } END { if (NR > max) printf "- … et %d autres, %s\n", NR - max, more }'
}

# state_text <dir> [mode] [phase] [last green]: the whole of ETAT.md, 40 lines at most, on stdout.
# The next step and the blockers come from PLAN.md, the hypotheses from CADRAGE.md.
state_text() {
  local d=$1 m=$1/$MEMORY mode phase green name next blockers hyps pending
  mode=${2:-$(state_get "$d" mode)} phase=${3:-$(state_get "$d" phase)}
  green=${4:-$(state_get "$d" 'dernière vérification verte')}
  name=$(sed -n '1s/^# État — //p' "$m/ETAT.md" 2>/dev/null)
  [[ -n $name ]] || name=${STATE_NAME:-$(basename "$d")}
  pending=$(grep -cE '^- [^:]+ : à demander$' "$m/CADRAGE.md" 2>/dev/null)
  case $phase in
    inventaire) next="inventaire, sans question" ;;
    interview) next="interview — $pending ligne(s) du cadrage à demander" ;;
    plan) next="écrire PLAN.md" ;;
    accord) next="présenter le cadrage et le plan, demander « Approuver le plan ? »" ;;
    travail)
      next=$(awk 'index($0, "### ") == 1 { title = substr($0, 5) } /^- statut : (à faire|en cours)$/ { print title; exit }' "$m/PLAN.md")
      [[ -n $next ]] || next="bilan — plus d'étape à faire" ;;
    bilan) next="bilan" ;;
    *) next="aucune" ;;
  esac
  blockers=$(
    awk 'index($0, "### ") == 1 { n = $2; sub(/\.$/, "", n) }
         index($0, "- statut : bloqué — ") == 1 { sub(/^- statut : bloqué — /, ""); printf "- étape %s : %s\n", n, $0 }' "$m/PLAN.md"
    # Blockers that belong to no step are kept from the previous state.
    awk '/^## / { inside = ($0 == "## Blocages ouverts") } inside && /^- / && !/^- (aucun|étape [0-9]+ : |… et )/' "$m/ETAT.md" 2>/dev/null
    [[ -z ${STATE_BLOCK:-} ]] || printf -- '- %s\n' "$STATE_BLOCK"
  )
  [[ -z ${STATE_UNBLOCK:-} ]] || blockers=$(grep -vF -- "$STATE_UNBLOCK" <<<"$blockers")
  hyps=$(sed -n -E 's/^- ([^:]+) : (.*) — \[hypothèse\] [0-9-]+$/- \1 : \2/p' "$m/CADRAGE.md" 2>/dev/null | cut -c1-160)
  printf '# État — %s\n\n' "$name"
  printf -- '- mode : %s\n- phase : %s\n- étape suivante : %s\n- dernière vérification verte : %s\n- mis à jour : %s\n' \
    "$mode" "$phase" "$next" "${green:-aucune}" "$(today)"
  printf '\n## Blocages ouverts\n\n'
  if [[ -n $blockers ]]; then capped 10 "dans PLAN.md" <<<"$blockers"; else echo "- aucun"; fi
  printf '\n## Hypothèses à confirmer\n\n'
  if [[ -n $hyps ]]; then capped 10 "dans CADRAGE.md" <<<"$hyps"; else echo "- aucune"; fi
}

# state_write <dir> [mode] [phase] [last green]: ETAT.md rewritten whole, from state_text.
state_write() {
  state_text "$@" >"$1/$MEMORY/ETAT.md.tmp"
  mv "$1/$MEMORY/ETAT.md.tmp" "$1/$MEMORY/ETAT.md"
}

# @cmd state <dir> [mode=…] [phase=…] [verte=…] [block=…] [unblock=…] — réécrit ETAT.md (40 lignes au plus) depuis le plan et le cadrage
cmd_state() {
  local d mode='' phase='' green='' pair
  d=$(mem_dir "${1:-}") || exit 2
  shift
  for pair in "$@"; do
    case $pair in
      mode=*) mode=${pair#*=}; [[ $mode =~ ^($MODES)$ ]] || die "mode « $mode » inconnu — ${MODES//|/, }" ;;
      phase=*) phase=${pair#*=}; [[ $phase =~ ^($PHASES)$ ]] || die "phase « $phase » inconnue — ${PHASES//|/, }" ;;
      verte=*) green=$(one_line "${pair#*=}") ;;
      block=*) STATE_BLOCK=$(one_line "${pair#*=}") ;;
      unblock=*) STATE_UNBLOCK=${pair#*=} ;;
      *) die "usage : state <dir> [mode=…] [phase=…] [verte=…] [block=…] [unblock=…]" ;;
    esac
  done
  state_write "$d" "$mode" "$phase" "$green"
  say "ETAT.md : phase $(state_get "$d" phase), étape suivante : $(state_get "$d" 'étape suivante')"
}

# plan_template <name>: a plan without step, its approval pending.
plan_template() {
  cat <<EOF
# Plan — $1

## Accord

- en attente

## Étapes

## Hypothèses et risques

- aucun

## Gestes sortants

- aucun

## Écarts après l'accord

- aucun
EOF
}

# @cmd memory-init <dir> <créer|modifier|catalogue> <nom> — pose docs/memoire/ : ETAT, CADRAGE, PLAN, DECISIONS, JOURNAL
cmd_memory_init() {
  local d mode=${2:-} name=${3:-} m
  [[ $mode =~ ^($MODES)$ ]] || die "mode « $mode » inconnu — ${MODES//|/, }"
  [[ -n $name ]] || die "usage : memory-init <dir> <mode> <nom>"
  d=$(abs_dir "${1:-}") || exit 2
  m=$d/$MEMORY
  [[ ! -e $m/ETAT.md ]] || die "$MEMORY/ETAT.md existe déjà : la reprise part de lui (forge.sh resume)"
  mkdir -p "$m"
  [[ -e $m/CADRAGE.md ]] || cat >"$m/CADRAGE.md" <<EOF
# Cadrage — $name

Chaque ligne porte sa source — \`[dit]\` Soon l'a dit, \`[proposé]\` Claude l'a proposé, \`[hypothèse]\` valeur prise sans Soon, à confirmer — et sa date. \`à demander\` : question encore ouverte.

## Besoin

- besoin : à demander

## Utilisateurs

- utilisateurs : à demander

## Périmètre

- phrases déclencheuses : à demander
- phrases proches à ne pas déclencher : à demander

## Hors-périmètre

- hors périmètre : à demander

## Critères de succès

- critères de succès : à demander

## Composants

- composants : à demander
- mémoire à l'usage : à demander
- évals payantes : à demander

## Langue

- langue du plugin : à demander

## Contraintes

- nom : à demander
- visibilité du dépôt : à demander
EOF
  [[ -e $m/PLAN.md ]] || plan_template "$name" >"$m/PLAN.md"
  [[ -e $m/DECISIONS.md ]] || cat >"$m/DECISIONS.md" <<EOF
# Décisions — $name

Ajouts seulement. Chaque décision : date, question, choix, alternatives écartées, raison, qui a tranché, révisable ou non.
EOF
  [[ -e $m/JOURNAL.md ]] || cat >"$m/JOURNAL.md" <<EOF
# Journal — $name

Une ligne par fait : date | étape | commande | code de sortie | ligne décisive. Ajouts seulement ; au-delà de 300 lignes, compacté en un résumé daté.

EOF
  STATE_NAME=$name state_write "$d" "$mode" inventaire aucune
  say "mémoire posée dans $MEMORY/ — mode $mode"
}

# @cmd memory-check <dir> — les erreurs de forme de docs/memoire/ ; sortie 0 quand la mémoire est en forme
cmd_memory_check() {
  local d errors
  d=$(abs_dir "${1:-}") || exit 2
  errors=$(memory_form_errors "$d")
  [[ -n $errors ]] || { say "mémoire en forme"; return 0; }
  say "$errors"
  return 1
}

# --- CADRAGE.md ------------------------------------------------------------------------------

# cadrage_put <dir> <key> <source> <value> [section]: the line is written, with its source and date.
cadrage_put() {
  local f=$1/$MEMORY/CADRAGE.md key=$2 line
  line="- $key : $(one_line "$4") — [$3] $(today)"
  if has_prefix "$f" "- $key : "; then replace_line "$f" "- $key : " "$line"
  elif [[ -n ${5:-} ]]; then section_append "$f" "$5" "$line"
  else die "clé « $key » absente du cadrage — ajoute-la avec --section <titre de section>"; fi
}

# @cmd cadrage-set <dir> <clé> <dit|proposé|hypothèse> <valeur> [--section <titre>] — consigne une réponse dès qu'elle tombe
cmd_cadrage_set() {
  local d key=${2:-} src=${3:-} value=${4:-} section=''
  d=$(mem_dir "${1:-}") || exit 2
  [[ $src =~ ^(dit|proposé|hypothèse)$ ]] || die "source « $src » inconnue — dit, proposé ou hypothèse"
  [[ -n $key && $key != *:* ]] || die "clé vide, ou qui contient « : »"
  [[ -n $(one_line "$value") ]] || die "valeur vide"
  [[ ${5:-} != --section ]] || section=${6:-}
  cadrage_put "$d" "$key" "$src" "$value" "$section"
  state_write "$d"
  say "cadrage : $key — [$src]"
}

# cadrage_pending <dir>: the keys still to ask, one per line.
cadrage_pending() { sed -n -E 's/^- ([^:]+) : à demander$/\1/p' "$1/$MEMORY/CADRAGE.md"; }

# @cmd cadrage-pending <dir> — les lignes du cadrage encore « à demander » ; une ligne consignée n'est jamais redemandée
cmd_cadrage_pending() {
  local d keys
  d=$(mem_dir "${1:-}") || exit 2
  keys=$(cadrage_pending "$d")
  say "$(grep -c . <<<"$keys") ligne(s) à demander"
  [[ -z $keys ]] || sed 's/^/- /' <<<"$keys"
}

# @cmd cadrage-assume <dir> [clé=valeur...] — « ça suffit, génère » : chaque ligne à demander prend sa valeur recommandée, marquée [hypothèse]
cmd_cadrage_assume() {
  local d pair key value
  local -a missing=()
  local -A given=() recommended=(
    ['évals payantes']='« Non »' ["mémoire à l'usage"]='aucune' ['langue du plugin']='français'
    ['visibilité du dépôt']='privé' ['utilisateurs']='Soon'
    ['hors périmètre']='tout ce que le besoin ne nomme pas')
  d=$(mem_dir "${1:-}") || exit 2
  shift
  for pair in "$@"; do
    [[ $pair == ?*=?* ]] || die "valeur recommandée « $pair » hors forme — clé=valeur"
    given[${pair%%=*}]=${pair#*=}
  done
  while IFS= read -r key; do
    [[ -n $key ]] || continue
    value=${given[$key]-${recommended[$key]-}}
    if [[ -n $value ]]; then cadrage_put "$d" "$key" hypothèse "$value"; else missing+=("$key"); fi
  done < <(cadrage_pending "$d")
  state_write "$d"
  ((${#missing[@]} == 0)) || { say "sans valeur recommandée, à passer en clé=valeur : $(printf '%s ; ' "${missing[@]}" | sed 's/ ; $//')"; return 1; }
  say "cadrage complet : les lignes restantes sont des hypothèses, à confirmer au bilan"
}

# --- PLAN.md ---------------------------------------------------------------------------------

# @cmd plan-add <dir> <titre> <but> <fichiers> <test> <vérification> <commit> — ajoute une étape au plan, statut « à faire »
cmd_plan_add() {
  local d f n
  d=$(mem_dir "${1:-}") || exit 2
  [[ $# == 7 ]] || die "usage : plan-add <dir> <titre> <but> <fichiers> <test> <vérification> <commit>"
  f=$d/$MEMORY/PLAN.md
  n=$(($(grep -c '^### ' "$f") + 1))
  ((n == 1)) || set -- "$1" "$2" "$3" "$4" "$5" "$6" "$7" spaced
  section_append "$f" Étapes ${8:+""} "### $n. $(one_line "$2")" "" "- but : $(one_line "$3")" "- fichiers : $(one_line "$4")" \
    "- test : $(one_line "$5")" "- vérification : $(one_line "$6")" "- commit : $(one_line "$7")" "- statut : à faire"
  state_write "$d"
  say "plan : étape $n ajoutée"
}

# @cmd plan-note <dir> <hypothèse|risque|geste|écart> <texte> — note une hypothèse, un risque, un geste sortant ou un écart après l'accord
cmd_plan_note() {
  local d kind=${2:-} text
  d=$(mem_dir "${1:-}") || exit 2
  text=$(one_line "${3:-}")
  [[ -n $text ]] || die "usage : plan-note <dir> <hypothèse|risque|geste|écart> <texte>"
  case $kind in
    hypothèse | risque) section_append "$d/$MEMORY/PLAN.md" 'Hypothèses et risques' "- $kind : $text" ;;
    geste) section_append "$d/$MEMORY/PLAN.md" 'Gestes sortants' "- $text" ;;
    écart) section_append "$d/$MEMORY/PLAN.md" "Écarts après l'accord" "- $(today) : $text" ;;
    *) die "sorte « $kind » inconnue — hypothèse, risque, geste ou écart" ;;
  esac
  say "plan : $kind noté"
}

# @cmd plan-new <dir> <mode> [--abandon] — ouvre un nouveau plan sur un plugin déjà géré : l'ancien est gardé sous docs/memoire/plans/, l'accord revient en attente ; refuse si l'ancien garde des étapes à faire, sauf --abandon quand Soon le demande
cmd_plan_new() {
  local d mode=${2:-} f to n=1 open steps
  d=$(mem_dir "${1:-}") || exit 2
  [[ $mode =~ ^($MODES)$ ]] || die "mode « $mode » inconnu — ${MODES//|/, }"
  [[ -z ${3:-} || $3 == --abandon ]] || die "usage : plan-new <dir> <mode> [--abandon]"
  f=$d/$MEMORY/PLAN.md
  open=$(grep -cE '^- statut : (à faire|en cours)$' "$f")
  steps=$(grep -c '^### ' "$f")
  ((open == 0)) || [[ ${3:-} == --abandon ]] \
    || die "le plan en cours garde $open étape(s) à faire : forge.sh resume le reprend ; --abandon seulement si Soon demande de le laisser"
  to=$d/$MEMORY/plans/PLAN-$(today).md
  while [[ -e $to ]]; do n=$((n + 1)); to=$d/$MEMORY/plans/PLAN-$(today)-$n.md; done
  mkdir -p "$d/$MEMORY/plans" && mv "$f" "$to" || die "ancien plan impossible à garder sous $MEMORY/plans/"
  plan_template "$(sed -n '1s/^# Plan — //p' "$to")" >"$f"
  journal_add "$d" plan "forge.sh plan-new" - "nouveau plan en mode $mode ; l'ancien, $steps étape(s)$( ((open)) && echo " dont $open abandonnée(s)"), est gardé dans $MEMORY/plans/${to##*/}"
  state_write "$d" "$mode" inventaire
  say "nouveau plan ouvert — l'ancien est dans $MEMORY/plans/${to##*/} ; l'accord est en attente"
}

# plan_field <file> <n> <key>: the value of a key of step n.
plan_field() {
  H="### $2. " K="- $3 : " awk 'index($0, "### ") == 1 { inside = (index($0, ENVIRON["H"]) == 1) }
    inside && index($0, ENVIRON["K"]) == 1 { print substr($0, length(ENVIRON["K"]) + 1); exit }' "$1"
}

# plan_title <file> <n>: the title of step n.
plan_title() {
  H="### $2. " awk 'index($0, ENVIRON["H"]) == 1 { print substr($0, length(ENVIRON["H"]) + 1); exit }' "$1"
}

# plan_first <file> <status>: the number of the first step of that status — « à faire »,
# « en cours », « fait » —, nothing when no step has it.
plan_first() {
  S="- statut : $2" awk 'index($0, "### ") == 1 { n = $2; sub(/\.$/, "", n) } $0 == ENVIRON["S"] { print n; exit }' "$1"
}

cadrage_hash() { git hash-object "$1/$MEMORY/CADRAGE.md" 2>/dev/null; }

# accord_status <dir>: valide, attente, or périmé when CADRAGE.md changed since the approval.
accord_status() {
  local line
  line=$(awk '/^## / { inside = ($0 == "## Accord") } inside && /^- / { print; exit }' "$1/$MEMORY/PLAN.md")
  if [[ $line != '- accord : « Oui » — '*' — cadrage '* ]]; then echo attente
  elif [[ ${line##* — cadrage } == "$(cadrage_hash "$1")" ]]; then echo valide
  else echo périmé; fi
}

# @cmd accord <dir> — l'état de l'accord : valide (0), en attente ou périmé parce que le cadrage a changé (1)
cmd_accord() {
  local d
  d=$(mem_dir "${1:-}") || exit 2
  need git
  case $(accord_status "$d") in
    valide) say "accord valide : le « Oui » de Soon porte sur le cadrage actuel" ;;
    périmé) say "accord périmé : CADRAGE.md a changé depuis le « Oui » — représenter le plan et redemander « Approuver le plan ? »"; return 1 ;;
    *) say "accord en attente : aucun geste sortant avant le « Oui » de Soon"; return 1 ;;
  esac
}

# @cmd accord-line <dir> — la ligne d'accord, que Soon colle lui-même dans PLAN.md si le hook ne l'a pas inscrite
cmd_accord_line() {
  local d
  d=$(mem_dir "${1:-}") || exit 2
  need git
  say "- accord : « Oui » — $(now_iso) — cadrage $(cadrage_hash "$d")"
}

# red_then_green <dir> <n>: the journal shows, for the step, a failing run then a passing one —
# since the current plan was opened: the proofs of an earlier plan do not count.
red_then_green() {
  awk -F ' [|] ' -v n="$2" '$2 == "plan" { red = 0; green = 0 }
    $2 == n && $4 ~ /^[0-9]+$/ { if ($4 != 0) red = 1; else if (red) green = 1 }
    END { exit !green }' "$1/$MEMORY/JOURNAL.md"
}

# @cmd step <dir> <start|done|block> <n> [raison] — change le statut d'une étape ; « done » exige un test vu rouge puis vert au journal, et annonce la frontière d'étape quand il en reste une à faire (forge.sh handoff) ; sous le lanceur (PLUGIN_FORGE_ATELIER) il y note la frontière que cette session atteint, et dit de commiter puis de finir le tour
cmd_step() {
  local d action=${2:-} n=${3:-} reason f status line current=0 tmp green=''
  d=$(mem_dir "${1:-}") || exit 2
  reason=$(one_line "${4:-}")
  f=$d/$MEMORY/PLAN.md
  [[ $n =~ ^[0-9]+$ ]] && has_prefix "$f" "### $n. " || die "étape « $n » absente du plan"
  case $action in
    start) status='en cours' ;;
    block) [[ -n $reason ]] || die "un blocage se consigne avec sa raison"; status="bloqué — $reason" ;;
    done)
      [[ $(plan_field "$f" "$n" test) == aucun* ]] || red_then_green "$d" "$n" \
        || die "étape $n : aucun test vu rouge puis vert au journal — forge.sh run <dir> $n -- <commande>, avant puis après le travail"
      status=fait green="$(today), étape $n" ;;
    *) die "usage : step <dir> <start|done|block> <n> [raison]" ;;
  esac
  tmp=$(mktemp)
  while IFS= read -r line || [[ -n $line ]]; do
    [[ $line != '### '* ]] || { current=${line#'### '}; current=${current%%.*}; }
    if [[ $current == "$n" && $line == '- statut : '* ]]; then printf -- '- statut : %s\n' "$status"; else printf '%s\n' "$line"; fi
  done <"$f" >"$tmp"
  cat "$tmp" >"$f"
  rm -f "$tmp"
  state_write "$d" "" travail "$green"
  say "étape $n : $status — étape suivante : $(state_get "$d" 'étape suivante')"
  # A step that closes is a boundary: the next one belongs to a fresh context. A blocked step
  # announces nothing: whether the next step depends on it is not the tool's to tell.
  # Under the launcher the boundary this session reaches is noted in its run folder, where the
  # Stop hook reads it — and a note the plan has left behind is removed (scripts/lib/handoff.sh).
  frontier_note "$d" "$action"
  [[ $action != done ]] || boundary_line "$d"
}

# --- JOURNAL.md, DECISIONS.md ----------------------------------------------------------------

# journal_field <text>: one line, 200 characters at most, without the field separator.
journal_field() {
  local v
  v=$(one_line "$1")
  v=${v// | / ¦ }
  printf '%s' "${v:0:200}"
}

# journal_compact <file>: the oldest facts become a dated summary, one line per step; the last
# hundred facts stay. Git keeps the detail.
journal_compact() {
  local f=$1 tmp facts keep=100 total
  tmp=$(mktemp) facts=$(mktemp)
  grep -E '^[0-9]' "$f" >"$facts"
  total=$(wc -l <"$facts")
  {
    sed -n '1,4p' "$f"
    grep -E '^(## Résumé au |- )' "$f" | tail -n 120 | awk '/^## / && NR > 1 { print "" } { print }'
    printf '\n## Résumé au %s\n' "$(today)"
    head -n "$((total - keep))" "$facts" | awk -F ' [|] ' '
      { n[$2]++; if ($4 != 0 && $4 != "-") bad[$2]++
        if (!($2 in first)) { first[$2] = $1; order[++k] = $2 }
        last[$2] = $1; cmd[$2] = $3; code[$2] = $4 }
      END { for (i = 1; i <= k; i++) { e = order[i]
              printf "- étape %s : %d faits, %d en échec, du %s au %s ; dernier : %s → %s\n", e, n[e], bad[e] + 0, first[e], last[e], cmd[e], code[e] } }'
    printf '\n'
    tail -n "$keep" "$facts"
  } >"$tmp"
  cat "$tmp" >"$f"
  rm -f "$tmp" "$facts"
}

# journal_add <dir> <step> <command> <exit code> <decisive line>
journal_add() {
  local f=$1/$MEMORY/JOURNAL.md code=$4
  [[ $code =~ ^[0-9]+$ ]] || code=-
  printf '%s | %s | %s | %s | %s\n' "$(today)" "$(journal_field "${2:--}")" "$(journal_field "${3:--}")" "$code" "$(journal_field "${5:--}")" >>"$f"
  (($(wc -l <"$f") <= 300)) || journal_compact "$f"
}

# @cmd journal <dir> <étape> <commande> <code> <ligne décisive> — ajoute un fait au journal, compacté au-delà de 300 lignes
cmd_journal() {
  local d
  d=$(mem_dir "${1:-}") || exit 2
  [[ $# == 5 ]] || die "usage : journal <dir> <étape> <commande> <code> <ligne décisive>"
  journal_add "$d" "$2" "$3" "$4" "$5"
}

# @cmd run <dir> <étape> -- <commande...> — lance la commande dans le dossier, journalise son code de sortie et sa ligne décisive, rend son code
cmd_run() {
  local d step=${2:-} out code line
  d=$(mem_dir "${1:-}") || exit 2
  [[ ${3:-} == -- && $# -ge 4 ]] || die "usage : run <dir> <étape> -- <commande...>"
  shift 3
  out=$(mktemp)
  (cd "$d" && "$@") >"$out" 2>&1
  code=$?
  cat "$out"
  line=$(sed 's/\x1b\[[0-9;]*m//g' "$out" | grep -v '^[[:space:]]*$' | tail -n 1)
  rm -f "$out"
  journal_add "$d" "$step" "$*" "$code" "${line:-(aucune sortie)}"
  return "$code"
}

# @cmd decide <dir> <question> <choix> <alternatives écartées> <raison> <tranché par> <révisable> — ajoute une décision, sans réécrire les précédentes
cmd_decide() {
  local d
  d=$(mem_dir "${1:-}") || exit 2
  [[ $# == 7 ]] || die "usage : decide <dir> <question> <choix> <alternatives écartées> <raison> <tranché par> <révisable>"
  printf '\n## %s — %s\n\n- choix : %s\n- alternatives écartées : %s\n- raison : %s\n- tranché par : %s\n- révisable : %s\n' \
    "$(today)" "$(one_line "$2")" "$(one_line "$3")" "$(one_line "$4")" "$(one_line "$5")" "$(one_line "$6")" "$(one_line "$7")" \
    >>"$d/$MEMORY/DECISIONS.md"
  say "décision consignée"
}

# @cmd resume <dir> [--read-only] — où reprendre, depuis le disque : mode, phase, étape suivante, frontière d'étape s'il y en a une, accord, lignes encore à demander, blocages ; remet ETAT.md d'accord avec le plan et le cadrage — sauf --read-only, qui dit la même chose sans rien écrire
cmd_resume() {
  local d m state keys errors last
  d=$(abs_dir "${1:-}") || exit 2
  m=$d/$MEMORY
  [[ $# -le 2 && ${2:---read-only} == --read-only ]] || die "usage : resume <dir> [--read-only]"
  [[ -f $m/ETAT.md ]] || die "pas de $MEMORY/ETAT.md dans $d : rien à reprendre"
  # A cut may fall between two writes: the plan and the cadrage are the authority, ETAT.md follows
  # — on the disk, or with --read-only (the resume hook writes nothing) in what is said alone.
  if [[ ! -f $m/PLAN.md || ! -f $m/CADRAGE.md ]]; then state=$(<"$m/ETAT.md")
  elif [[ ${2:-} == --read-only ]]; then state=$(state_text "$d")
  else state_write "$d"; state=$(<"$m/ETAT.md"); fi
  say "reprise de $(sed -n '1s/^# État — //p' <<<"$state") — mode $(state_field "$state" mode), phase $(state_field "$state" phase)"
  say "étape suivante : $(state_field "$state" 'étape suivante')"
  # During the work, with no step in progress and one left: the boundary, where a fresh context takes over.
  [[ $(state_field "$state" phase) != travail ]] || boundary_line "$d"
  say "accord : $(accord_status "$d")"
  keys=$(cadrage_pending "$d" | tr '\n' ';' | sed 's/;$//; s/;/ ; /g')
  say "à demander : ${keys:-rien — aucune question à reposer}"
  say "blocages : $(awk '/^## / { inside = ($0 == "## Blocages ouverts") } inside && /^- / { sub(/^- /, ""); printf "%s%s", sep, $0; sep = " ; " }' <<<"$state")"
  say "hypothèses à confirmer : $(grep -cE ' — \[hypothèse\] [0-9-]+$' "$m/CADRAGE.md")"
  say "dernière vérification verte : $(state_field "$state" 'dernière vérification verte')"
  last=$(grep -E '^[0-9]' "$m/JOURNAL.md" 2>/dev/null | tail -n 1)
  say "dernier fait du journal : ${last:-aucun}"
  errors=$(memory_form_errors "$d")
  [[ -z $errors ]] || say "mémoire hors forme : $(grep -c . <<<"$errors") erreur(s) — forge.sh memory-check"
}
