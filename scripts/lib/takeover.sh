# shellcheck shell=bash
# The takeover of a fresh session, forge.sh takeover: the command a session runs first when it
# wakes up in a managed repository — after a /clear of Soon's, or opened by the launcher.
# What lets a session go on alone is on the disk, and the command checks it by itself: the phase
# of the autonomous work and a valid approval. Without them it refuses, says why and writes
# nothing: nothing starts alone.
# Under them it gives the brief of the step to take — the one in progress, resumed, else the next
# one at the step boundary — built by handoff_brief (scripts/lib/handoff.sh) for a session whose
# context is fresh: that session does the step itself, marks it done and commits it. Then, under
# the launcher, it ends its turn — the launcher opens a fresh session for the next step; without
# the launcher it is the main session again, and each following step goes to a fresh subagent.
# That is while another step is left to do: after the last one no boundary follows, and the brief
# tells the session, launcher or not, to go on by itself — end conditions, delivery, report.
# The trace is one journal line per state — a step and its status — under « relève »: run again
# in the same state, the command prints the same brief and writes nothing more.

# takeover_from: where the fresh session comes from — `launcher` when the launcher opened it: it
# gives its sessions its run folder in PLUGIN_FORGE_ATELIER —, `clear` otherwise: a /clear of
# Soon's, or a resume.
takeover_from() { if [[ -n ${PLUGIN_FORGE_ATELIER:-} ]]; then echo launcher; else echo clear; fi; }

# takeover_origin <from>: the same, as the brief and the journal say it.
takeover_origin() { if [[ $1 == launcher ]]; then printf 'ouverte par le lanceur'; else printf 'après /clear ou une reprise'; fi; }

# taken_over <dir> <n> <status>: the journal already says, since the current plan was opened, that
# a fresh session took step n in that status: a state is journaled once.
taken_over() {
  awk -F ' [|] ' -v state="étape $2 $3, " '$2 == "plan" { seen = 0 }
    $2 == "relève" && index($5, state) == 1 { seen = 1 }
    END { exit !seen }' "$1/$MEMORY/JOURNAL.md" 2>/dev/null
}

# takeover_journal <dir> <n> <from>: the trace of a takeover — step n, left to do or in progress,
# taken by a fresh session, and where that session comes from —, written once per state.
takeover_journal() {
  local f=$1/$MEMORY/PLAN.md status verb=prise
  status=$(plan_field "$f" "$2" statut)
  [[ $status != 'en cours' ]] || verb=reprise
  taken_over "$1" "$2" "$status" \
    || journal_add "$1" relève "forge.sh takeover" - "étape $2 $status, $verb par une session neuve, $(takeover_origin "$3") : $(cut_bytes "$(plan_title "$f" "$2")" 120)"
}

# @cmd takeover <dir> — la relève d'une session neuve, après un /clear de Soon ou ouverte par le lanceur (PLUGIN_FORGE_ATELIER) : refusée hors de la phase travail et sans accord valide — rien n'est lancé, elle le dit ; sinon la consigne bornée de l'étape en cours, reprise, ou de la prochaine à faire, pour la session qui la fait elle-même, la marque faite et la commite ; journalisée une fois par état sous « relève » ; plus d'étape, renvoie au bilan
cmd_takeover() {
  local d f file phase n from
  d=$(mem_dir "${1:-}") || exit 2
  [[ $# == 1 ]] || die "usage : takeover <dir>"
  need git
  for file in PLAN.md CADRAGE.md; do
    [[ -f $d/$MEMORY/$file ]] || die "pas de $MEMORY/$file dans $d : sans plan ni cadrage, aucune étape à reprendre"
  done
  f=$d/$MEMORY/PLAN.md
  # The refusals, in this order: the phase, the approval, a plan without a step. Nothing is
  # written before them, and a refusal writes nothing.
  phase=$(state_get "$d" phase)
  [[ $phase == travail ]] \
    || die "phase « $(cut_bytes "$phase" 40) » : la relève ne lance une étape que pendant le travail autonome (phase travail) — hors de lui rien ne démarre seul ; forge.sh resume $d dit où reprendre"
  case $(accord_status "$d") in
    valide) ;;
    périmé) die "accord périmé : le cadrage de $d a changé depuis le « Oui » de Soon — représenter le plan et redemander « Approuver le plan ? » ; rien n'est lancé : une session neuve ne reprend seule que sous un accord valide" ;;
    *) die "accord en attente : une session neuve ne reprend seule qu'après le « Oui » de Soon sur le plan de $d — rien n'est lancé" ;;
  esac
  grep -q '^### ' "$f" || die "le plan de $d n'a aucune étape : rien à reprendre — forge.sh plan-add"
  from=$(takeover_from)
  # The step to take, read on the disk: the one in progress — the session resumes it —, else the
  # first one left to do.
  n=$(plan_first "$f" 'en cours')
  [[ -n $n ]] || n=$(plan_first "$f" 'à faire')
  if [[ -z $n ]]; then
    say "relève — session neuve, $(takeover_origin "$from") — $(plan_ending "$d")"
    return 0
  fi
  handoff_brief "$d" "$n" "$from"
  takeover_journal "$d" "$n" "$from"
  return 0
}
