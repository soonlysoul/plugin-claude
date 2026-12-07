# shellcheck shell=bash
# The context cost of a plugin, as `claude plugin details` projects it: what every session pays
# (always-on) and what a call pays (on-invoke).

COST_BUDGET=1000        # always-on tokens of a whole plugin
COST_COMPONENT=150      # always-on tokens of one component
COST_INVOKE=5000        # tokens a skill re-attaches after a compaction

# tokens <text>: « ~841 », « ~1,126 », « ~1.2k », « < 20 » as a number.
tokens() {
  awk -v t="$1" 'BEGIN { gsub(/[~<, ]/, "", t); if (t == "") exit; n = t + 0; if (t ~ /k$/) n *= 1000; printf "%d", n }'
}

# cost_report <details output> <fail|alert>: the report; 1 when the cost is unreadable, or beyond
# the budget in fail mode.
cost_report() {
  local details=$1 mode=$2 total name on invoke status=0
  total=$(tokens "$(sed -n 's/.*Always-on:[[:space:]]*\([~<0-9.,k ]*\) tok.*/\1/p' <<<"$details" | head -n 1)")
  if [[ -z $total ]]; then say "coût permanent illisible dans la sortie de claude plugin details"; return 1; fi
  if ((total <= COST_BUDGET)); then say "coût permanent : $total tokens (seuil $COST_BUDGET)"
  elif [[ $mode == alert ]]; then say "alerte : coût permanent de $total tokens, au-delà du seuil de $COST_BUDGET"
  else say "ÉCART : coût permanent de $total tokens, au-delà du seuil de $COST_BUDGET"; status=1; fi
  while read -r name on invoke; do
    [[ -n $name ]] || continue
    on=$(tokens "$on") invoke=$(tokens "$invoke")
    say "  $name : ${on:-?} en permanence, ${invoke:-?} à l'appel"
    ((${on:-0} <= COST_COMPONENT)) || say "  alerte : $name pèse $on tokens en permanence, au-delà de $COST_COMPONENT — raccourcir sa description"
    ((${invoke:-0} <= COST_INVOKE)) || say "  alerte : $name pèse $invoke tokens à l'appel, au-delà de $COST_INVOKE — déplacer le détail dans un fichier de référence"
  done < <(awk '/^[[:space:]]*component[[:space:]]+always-on/ { inside = 1; next } inside && NF == 0 { exit }
                inside { gsub(/< +/, "<"); print $1, $2, $3 }' <<<"$details")
  return "$status"
}

# @cmd cost <dir> [--alert] — le coût en contexte du plugin, mesuré par claude plugin details ; échec au-delà de 1 000 tokens permanents, simple alerte avec --alert
cmd_cost() {
  local d name details mode=fail
  d=$(abs_dir "${1:-.}") || exit 2
  [[ ${2:-} != --alert ]] || mode=alert
  name=$(plugin_name "$d")
  [[ -n $name ]] || die "pas de plugin dans $d : .claude-plugin/plugin.json absent ou sans nom"
  need claude
  details=$(claude --plugin-dir "$d" plugin details "$name" 2>&1) || { say "$details"; die "claude plugin details a échoué sur $d"; }
  cost_report "$details" "$mode"
}
