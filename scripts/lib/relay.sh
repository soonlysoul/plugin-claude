# shellcheck shell=bash
# The chain of fresh sessions, forge.sh relay: one `claude -p` session per step of the plan, after
# the approval. A session of the relay is a spend, and a spend is Soon's: the relay is refused
# without a valid approval, without the line « relais payant » that Soon gives in the cadrage, and
# without a cap, and it says the maximum cost before the first session. That cap is the one claude
# enforces on its own estimate of the cost (--max-budget-usd): the announcement says so.
# Everything is decided on the disk: the step a session gets, whether the session finished it,
# whether the session before had already failed to. A cut, or a new run of the relay, changes
# nothing to what comes next.
# The prompt of a session is the brief of forge.sh handoff (handoff_brief). The options after
# « -- » — permissions, model, plugin — are Soon's and reach claude as they are: a `claude -p` run
# starts in Manual mode, where a session writes nothing unless something allows it.
# No session identifier is read, kept or written: a session of the relay is never continued.
# Each session carries PLUGIN_FORGE_RELAY=1 in its environment: the wake-up hook
# (hooks/scripts/wake.sh) stays mute there — a session of the relay already has its brief.

# What an option after « -- » may not undo, as the CLI reference lists the options: the session is
# a new one, the relay sets its form and its cap, the hooks of the plugin — the guard — stay on.
RELAY_NEW_SESSION=' --continue -c --resume -r --fork-session --session-id --from-pr --teleport '
RELAY_SET_HERE=' --print -p --output-format --max-budget-usd '
RELAY_GUARD_OFF=' --bare --safe-mode '
# The options that can allow a session to write.
RELAY_PERMISSIONS=' --permission-mode --allowedTools --allowed-tools --dangerously-skip-permissions --permission-prompt-tool --settings '

# relay_money <number> [factor]: a sum in dollars, four decimals at most, no trailing zero.
relay_money() {
  LC_ALL=C awk -v a="$1" -v b="${2:-1}" 'BEGIN { s = sprintf("%.4f", a * b); sub(/0+$/, "", s); sub(/[.]$/, "", s); print s }'
}

# relay_option_error <option...>: why the first option that would undo a guarantee is refused;
# nothing when none does. `--option=value` is read as `--option`.
relay_option_error() {
  local arg key
  for arg in "$@"; do
    key=${arg%%=*}
    if [[ $RELAY_NEW_SESSION == *" $key "* ]]; then say "option « $key » refusée après « -- » : une session du relais est toujours une session neuve"
    elif [[ $RELAY_SET_HERE == *" $key "* ]]; then say "option « $key » refusée après « -- » : le relais la pose lui-même (claude -p, --output-format json, --max-budget-usd <budget>)"
    elif [[ $RELAY_GUARD_OFF == *" $key "* ]]; then say "option « $key » refusée après « -- » : elle couperait les hooks du plugin, donc la garde"
    else continue; fi
    return
  done
}

# relay_allows <option...>: one of the options can allow a session to write.
relay_allows() {
  local arg
  for arg in "$@"; do
    [[ $RELAY_PERMISSIONS != *" ${arg%%=*} "* ]] || return 0
  done
  return 1
}

# relay_shown <argument>: the argument as a shell would take it, for the command line of --dry-run.
relay_shown() {
  if [[ $1 =~ ^[A-Za-z0-9_@%+=:,./-]+$ ]]; then printf '%s' "$1"
  else printf "'%s'" "${1//\'/\'\\\'\'}"; fi
}

# relay_result <file>: the result object of a `claude -p --output-format json` run, on one line;
# nothing when the output holds none — a run that fails before any result prints plain text.
relay_result() {
  local result
  result=$(jq -c 'select(type == "object")' "$1" 2>/dev/null | tail -n 1)
  [[ -n $result ]] || result=$(grep '^{' "$1" | tail -n 1 | jq -c 'select(type == "object")' 2>/dev/null)
  printf '%s' "$result"
}

# relay_stalled <dir> <n>: the last session of a relay, since the current plan was opened, was
# already for step n and left it unfinished — read in the journal, where each session leaves the
# status of its step. A step that was blocked since then starts a new count when Soon takes it again.
relay_stalled() {
  awk -F ' [|] ' -v step="; étape $2 : " '$2 == "plan" { last = "" } $2 == "relais" { last = $5 }
    END { at = index(last, step); if (!at) exit 1
          left = substr(last, at + length(step)); exit !(left == "à faire" || left == "en cours") }' "$1/$MEMORY/JOURNAL.md" 2>/dev/null
}

# @cmd relay <dir> --budget <dollars par session> [--max <sessions>] [--dry-run] [-- <options passées à claude>] — une dépense, sur demande de Soon seulement : enchaîne une session claude -p neuve par étape du plan, la consigne de handoff pour prompt ; refusée sans accord valide, sans la ligne « relais payant : « Oui »… » du cadrage, sans plafond ; annonce le coût maximal avant de lancer ; deux sessions de suite sans finir la même étape la bloquent et arrêtent la chaîne ; les options après « -- » (permissions, modèle, plugin) passent telles quelles ; --dry-run annonce et ne lance rien
cmd_relay() {
  local usage='usage : relay <dir> --budget <dollars par session> [--max <sessions>] [--dry-run] [-- <options passées à claude>]'
  local cap_form='plafond[^0-9]{0,24}([0-9]+([.,][0-9]+)?) ?([$]|dollars?|USD)'
  local d f file budget='' max='' dry=0 value said cap error left list n title status brief shown='' arg
  local rank=0 stalled out code result cost paid spent=0 unknown=0 rc=0 ended=0 blocked_here
  local -a opts=()
  d=$(mem_dir "${1:-}") || exit 2
  shift
  while (($#)); do
    case $1 in
      --budget) budget=${2:-}; shift; (($# == 0)) || shift ;;
      --budget=*) budget=${1#*=}; shift ;;
      --max) (($# >= 2)) || die "$usage"; max=$2; shift 2 ;;
      --max=*) max=${1#*=}; shift ;;
      --dry-run) dry=1; shift ;;
      --) shift; opts=("$@"); break ;;
      *) die "$usage" ;;
    esac
  done
  need git jq
  for file in PLAN.md CADRAGE.md; do
    [[ -f $d/$MEMORY/$file ]] || die "pas de $MEMORY/$file dans $d : sans plan ni cadrage, aucune étape à enchaîner"
  done
  f=$d/$MEMORY/PLAN.md

  # The refusals, in this order: the approval, the paid line, the cap, the options, claude.
  case $(accord_status "$d") in
    valide) ;;
    périmé) die "accord périmé : le cadrage de $d a changé depuis le « Oui » de Soon — représenter le plan et redemander « Approuver le plan ? » ; aucune session ne part sans accord valide" ;;
    *) die "accord en attente : une chaîne de sessions ne part qu'après le « Oui » de Soon sur le plan de $d" ;;
  esac
  grep -q '^### ' "$f" || die "le plan de $d n'a aucune étape : rien à enchaîner — forge.sh plan-add"
  value=$(sed -n -E 's/^- relais payant : (.*) — \[(dit|proposé|hypothèse)\] [0-9-]+$/\1/p' "$d/$MEMORY/CADRAGE.md" | head -n 1)
  said=${value:+elle dit : $(cut_bytes "$value" 120)}
  [[ $value == '« Oui »'* ]] \
    || die "relais payant : le cadrage de $d ne porte pas la ligne « relais payant : « Oui », plafond … » (${said:-absente}) — une chaîne de sessions claude -p est une dépense, « Non » par défaut ; Soon donne cette ligne à l'interview, avec son plafond, et son accord porte sur elle"
  [[ -n $budget ]] || die "plafond absent : --budget <dollars par session> est requis — chaque session part sous ce plafond, et le coût maximal est annoncé avant de lancer"
  [[ $budget =~ ^(0|[1-9][0-9]*)([.][0-9]+)?$ && $budget =~ [1-9] ]] \
    || die "--budget « $budget » n'est pas un nombre positif de dollars — des chiffres, un point pour les décimales : 2 ou 0.50"
  # The cap Soon gave with the line, when the line names one, bounds the cap of a session.
  if [[ $value =~ $cap_form ]]; then
    cap=${BASH_REMATCH[1]/,/.}
    LC_ALL=C awk -v b="$budget" -v c="$cap" 'BEGIN { exit !(b + 0 <= c + 0) }' \
      || die "--budget $budget dépasse le plafond du cadrage ($(cut_bytes "$value" 120)) — un plafond plus haut est une réponse de Soon : un cadrage changé, donc un nouvel accord"
  fi
  left=$(grep -cE '^- statut : (à faire|en cours)$' "$f")
  # Two sessions at most per step left: the second one that does not finish its step blocks it.
  if [[ -z $max ]]; then max=$((2 * left))
  else [[ $max =~ ^[1-9][0-9]*$ ]] || die "--max « $max » n'est pas un nombre de sessions — un entier, 1 au moins"; fi
  error=$(relay_option_error ${opts[@]+"${opts[@]}"})
  [[ -z $error ]] || die "$error"
  need claude

  n=$(plan_first "$f" 'en cours')
  [[ -n $n ]] || n=$(plan_first "$f" 'à faire')
  if [[ -n $n ]]; then
    say "relais : $(cut_bytes "$(sed -n '1s/^# Plan — //p' "$f")" 120) — $left étape(s) à faire, une session claude -p neuve par étape, depuis $d"
    say "relais : au plus $max session(s) × $budget \$ = $(relay_money "$max" "$budget") \$"
    say "relais : ce maximum tient au plafond de chaque session, --max-budget-usd $budget : claude l'applique à sa propre estimation du coût, qu'une session peut dépasser et qui peut différer de la facture"
    say "relais : relais payant, au cadrage : $(cut_bytes "$value" 200)"
    list=$(blocked_steps "$f")
    [[ -z $list ]] || say "relais : étape(s) bloquée(s), laissée(s) de côté : $(cut_bytes "$list" "$HANDOFF_LINE")"
    relay_allows ${opts[@]+"${opts[@]}"} \
      || say "relais : aucune option de permission après « -- » : une session claude -p démarre en mode Manuel, où rien ne s'écrit sans une règle qui l'autorise — sans elle les sessions n'avanceront pas ; ces options (--permission-mode, --allowedTools…) viennent de Soon, le relais n'en ajoute aucune"
  fi
  if ((dry)) && [[ -n $n ]]; then
    brief=$(handoff_brief "$d" "$n")
    for arg in ${opts[@]+"${opts[@]}"}; do shown+=" $(relay_shown "$arg")"; done
    say "relais : à blanc (--dry-run) — rien n'est lancé, rien n'est écrit ; la première session serait, depuis $d :"
    say "  PLUGIN_FORGE_RELAY=1 claude -p <consigne de l'étape $n : $(cut_bytes "$(plan_title "$f" "$n")" 120) — $(grep -c '' <<<"$brief") lignes> --output-format json --max-budget-usd $budget$shown"
    return 0
  fi

  out=$(mktemp) || die "fichier temporaire impossible à créer"
  # The output of a session carries its identifier: the file goes with the relay, whatever ends it.
  trap "rm -f '$out'" EXIT
  while :; do
    # The target, read on the disk: the step in progress — a fresh session resumes it —, else the
    # first one left to do.
    n=$(plan_first "$f" 'en cours')
    [[ -n $n ]] || n=$(plan_first "$f" 'à faire')
    [[ -n $n ]] || { ended=1; break; }
    if ((rank >= max)); then
      say "relais : arrêt — plafond de $max session(s) atteint (--max) ; étape $n encore à faire — relancer forge.sh relay est une nouvelle dépense, qui reste à Soon"
      rc=1
      break
    fi
    status=$(plan_field "$f" "$n" statut)
    title=$(cut_bytes "$(plan_title "$f" "$n")" 120)
    brief=$(handoff_brief "$d" "$n")
    # A step left to do is a boundary, journaled as handoff does; a step in progress is not.
    [[ $status == 'en cours' ]] || handoff_journal "$d" "$n" "forge.sh relay"
    # Read before this session leaves its own line.
    stalled=0
    ! relay_stalled "$d" "$n" || stalled=1
    rank=$((rank + 1))
    if [[ $status == 'en cours' ]]; then say "relais : session $rank sur $max au plus — étape $n, déjà en cours, reprise : $title"
    else say "relais : session $rank sur $max au plus — étape $n : $title"; fi
    # One fresh session, from the plugin's folder, nobody at its input, marked as a session of the
    # relay for the hooks. Its output is read here and kept nowhere: it carries the identifier of
    # the session.
    (cd "$d" && PLUGIN_FORGE_RELAY=1 claude -p "$brief" --output-format json --max-budget-usd "$budget" ${opts[@]+"${opts[@]}"}) >"$out" </dev/null
    code=$?
    result=$(relay_result "$out")
    cost=$(jq -r '.total_cost_usd | select(type == "number")' <<<"${result:-null}" 2>/dev/null)
    if [[ -n $cost ]]; then
      spent=$(LC_ALL=C awk -v a="$spent" -v b="$cost" 'BEGIN { printf "%.6f", a + b }')
      paid="coût $(relay_money "$cost") \$"
    else
      unknown=$((unknown + 1))
      paid="coût inconnu, sortie illisible"
    fi
    [[ $(jq -r '.is_error == true' <<<"${result:-null}" 2>/dev/null) != true ]] || paid+=", erreur dite par la session"
    # What the session left on the disk decides what follows.
    status=$(plan_field "$f" "$n" statut)
    blocked_here=0
    if [[ $status != fait && $status != 'bloqué — '* ]] && ((stalled)); then
      cmd_step "$d" block "$n" "relais : deux sessions sans finir l'étape" >/dev/null
      status=$(plan_field "$f" "$n" statut)
      blocked_here=1
    fi
    journal_add "$d" relais "claude -p — session $rank, étape $n" "$code" "$paid ; étape $n : $status"
    say "relais : session $rank — sortie $code, $paid ; étape $n : $(cut_bytes "$status" 200)"
    [[ -n $result || ! -s $out ]] || say "relais : dernière ligne de la session $rank : $(cut_bytes "$(one_line "$(tail -n 1 "$out")")" "$HANDOFF_LINE")"
    case $status in
      fait) ;;
      'bloqué — '*)
        if ((blocked_here)); then
          say "relais : arrêt — deux sessions de suite sans finir l'étape $n : elle est bloquée ; la reprendre (forge.sh step $d start $n) ou passer à la suite revient à Soon"
        else
          say "relais : arrêt — étape $n bloquée : $(cut_bytes "${status#bloqué — }" 200) ; quelle autre étape en est indépendante, l'outil ne le sait pas : la suite revient à Soon"
        fi
        rc=1
        break
        ;;
      *) say "relais : la session $rank n'a pas fini l'étape $n — une session neuve la reprend ; une seconde de suite sans la finir la bloque" ;;
    esac
  done
  rm -f "$out"
  if ((ended)); then
    list=$(blocked_steps "$f")
    if [[ -z $list ]]; then
      say "relais : plan terminé — $(grep -c '^### ' "$f") étape(s), toutes faites ; la suite est le bilan ($FORGE_ROOT/docs/PARCOURS.md, section 5)"
    else
      say "relais : plus d'étape à faire — bloquée(s) : $(cut_bytes "$list" "$HANDOFF_LINE") ; la suite est le bilan ($FORGE_ROOT/docs/PARCOURS.md, section 5)"
      rc=1
    fi
  fi
  if ((unknown)); then say "relais : $rank session(s), coût total $(relay_money "$spent") \$ — $unknown au coût inconnu (sortie illisible)"
  else say "relais : $rank session(s), coût total $(relay_money "$spent") \$"; fi
  return "$rc"
}
