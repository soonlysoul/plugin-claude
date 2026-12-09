# shellcheck shell=bash
# The switch to a fresh context, forge.sh handoff. The platform gives no measure of the fill of a
# context: the threshold is the step boundary, read on the disk. One context does one step of the
# plan; the next step goes to a fresh context — a subagent the main session briefs, or a fresh
# session — which receives the brief printed here and the disk, nothing else.
# The tool cannot tell a subagent from its session: it decides when — the boundary — and gives the
# brief; « one context, one step » is carried by the brief and the skills, never by a refusal.
# The same brief serves the fresh session that takes over after a /clear or under the launcher,
# forge.sh takeover (scripts/lib/takeover.sh): only its first line and its role differ.

# The bound of a brief: 60 lines at most, by construction — every list is capped and every value
# read from the disk is cut, between two characters. That is 12,000 bytes at most while the paths
# of the plugin's folder and of plugin-forge, which the instructions repeat and which are never
# cut, stay under 180 bytes each.
HANDOFF_FIELD=600 # bytes of a field of the step
HANDOFF_LINE=300  # bytes of a hypothesis, of a journal fact, of a list on one line
HANDOFF_HYPS=8    # hypotheses of the plan, the most recent
HANDOFF_FACTS=5   # facts of the journal, the last

# cut_bytes <text> <max>: the text, cut to <max> bytes at most — never inside a UTF-8 character —
# an ellipsis in place of what is cut.
cut_bytes() {
  local LC_ALL=C text=$1 max=$(($2 - 3))
  if ((${#text} <= $2)); then printf '%s' "$text"; return; fi
  while ((max > 0)) && [[ ${text:max:1} == [$'\x80'-$'\xbf'] ]]; do max=$((max - 1)); done
  printf '%s…' "${text:0:max}"
}

# cut_bullets <max>: stdin, each line a bullet cut to <max> bytes.
cut_bullets() {
  local line
  while IFS= read -r line; do
    [[ -z $line ]] || printf -- '- %s\n' "$(cut_bytes "${line#- }" "$1")"
  done
}

# boundary_step <dir>: at a step boundary — no step in progress, one left to do — the number of
# the step a fresh context takes next; nothing otherwise.
boundary_step() {
  local f=$1/$MEMORY/PLAN.md
  [[ -f $f && -z $(plan_first "$f" 'en cours') ]] || return 0
  plan_first "$f" 'à faire'
}

# step_left <dir> <n>: a step other than step n is left to do — closing step n reaches a step
# boundary. A blocked step and a done one do not count: no context takes them next.
step_left() {
  N=$2 awk 'index($0, "### ") == 1 { n = $2; sub(/\.$/, "", n) }
    $0 == "- statut : à faire" && n != ENVIRON["N"] { left = 1; exit }
    END { exit !left }' "$1/$MEMORY/PLAN.md"
}

# Under the launcher one session does one step: at the step boundary, its step committed, the
# session ends its turn and the launcher replaces it with a fresh one. The launcher gives its
# sessions its run folder — an existing directory, private to that run — in PLUGIN_FORGE_ATELIER,
# and reads there a mark that the Stop hook lays (hooks/scripts/yield.sh) when the session that
# stops is the one that reached the boundary. That is what `forge.sh step <dir> done <n>` notes,
# in the file `frontiere` of the run folder — three lines: the plugin's folder, the session, the
# next step. It is the state of a run, not of the plugin: nothing of it goes to docs/memoire/,
# and without the launcher nothing is written anywhere.

# under_launcher: this command runs in a session of the launcher.
under_launcher() { [[ -n ${PLUGIN_FORGE_ATELIER:-} && -d $PLUGIN_FORGE_ATELIER ]]; }

# frontier_session: the session this command runs in, as the platform names it for the commands a
# session runs — CLAUDE_CODE_SESSION_ID, the `session_id` of the hook inputs —; nothing when the
# platform gives none, or one that would not hold on a line.
frontier_session() {
  local id=${CLAUDE_CODE_SESSION_ID:-}
  [[ $id != *[[:cntrl:]]* ]] || id=""
  printf '%s' "$id"
}

# frontier_note <dir> <action>: under the launcher, the note follows the status that just changed.
# A step that closes on a boundary: the boundary this session reached is noted — the session line
# empty when the platform names none —, written whole or not at all: a temporary file in the same
# folder, then a rename. A change that leaves the plan without a boundary — a step that starts,
# the last step that closes — removes the note of the run: a stale one never triggers a switch.
# A blocked step notes nothing; where it leaves the plan at another boundary than the one noted,
# the Stop hook finds the note stale, and removes it.
frontier_note() {
  local d=$1 file tmp n
  under_launcher || return 0
  file=$PLUGIN_FORGE_ATELIER/frontiere
  n=$(boundary_step "$d")
  if [[ $2 != done || -z $n ]]; then
    [[ -n $n ]] || rm -f "$file" 2>/dev/null
    return 0
  fi
  tmp=$PLUGIN_FORGE_ATELIER/.frontiere.$$
  if [[ $d != *[[:cntrl:]]* ]] && { printf '%s\n%s\n%s\n' "$d" "$(frontier_session)" "$n" >"$tmp"; } 2>/dev/null \
    && mv -f "$tmp" "$file" 2>/dev/null; then return 0; fi
  # A note that cannot be written leaves none behind: an older one would name another boundary.
  rm -f "$tmp" "$file" 2>/dev/null
  return 0
}

# frontier_mine <dir> <n>: the note of this run says that this session reached the boundary
# before step n of this plugin. Read only: `step done` alone declares it.
frontier_mine() {
  local file id dir="" session="" step=""
  under_launcher || return 1
  id=$(frontier_session)
  file=$PLUGIN_FORGE_ATELIER/frontiere
  [[ -n $id && -f $file ]] || return 1
  { IFS= read -r dir; IFS= read -r session; IFS= read -r step; } 2>/dev/null <"$file"
  [[ $dir == "$1" && $session == "$id" && $step == "$2" ]]
}

# boundary_line <dir>: at a step boundary, the line that sends the next step to a fresh context.
# Under a valid approval it says how the work goes on without a gesture: for the session whose
# boundary the launcher's run folder notes — commit, end the turn, the launcher does the rest —,
# and for any other, that a /clear of Soon's is enough. Without a valid approval nothing is
# committed and nothing goes on alone: the line says the boundary and the brief, nothing more.
boundary_line() {
  local n line
  n=$(boundary_step "$1")
  [[ -n $n ]] || return 0
  line="frontière d'étape : l'étape $n revient à un contexte neuf — forge.sh handoff $1"
  if [[ $(accord_status "$1") != valide ]]; then say "$line"
  elif frontier_mine "$1" "$n"; then
    say "frontière d'étape : sous le lanceur, commiter l'étape, puis finir le tour — le lanceur ferme cette session et en ouvre une neuve, qui prend l'étape $n (forge.sh takeover $1)"
  else say "$line ; après un /clear de Soon, à tout moment, le travail continue seul : une session neuve prend la relève (forge.sh takeover)"; fi
}

# blocked_steps <plan>: the blocked steps and their reasons, on one line.
blocked_steps() {
  awk 'index($0, "### ") == 1 { n = $2; sub(/\.$/, "", n) }
       index($0, "- statut : bloqué — ") == 1 { sub(/^- statut : bloqué — /, ""); printf "%sétape %s : %s", sep, n, $0; sep = " ; " }' "$1"
}

# plan_ending <dir>: no step is left to do — the line that says so and points to the report: the
# plan is finished, or the steps left are blocked.
plan_ending() {
  local f=$1/$MEMORY/PLAN.md list
  list=$(blocked_steps "$f")
  if [[ -z $list ]]; then say "plan fini : $(grep -c '^### ' "$f") étape(s), toutes faites — aucune consigne à donner ; la suite est le bilan ($FORGE_ROOT/docs/PARCOURS.md, section 5)"
  else say "plus d'étape à faire — bloquée(s) : $(cut_bytes "$list" "$HANDOFF_LINE") — aucune consigne à donner ; la suite est le bilan ($FORGE_ROOT/docs/PARCOURS.md, section 5)"; fi
}

# handed_off <dir> <n>: the journal already says, since the current plan was opened, that the
# brief of step n was given: a boundary is journaled once.
handed_off() {
  awk -F ' [|] ' -v given="consigne de l'étape $2 donnée" '$2 == "plan" { seen = 0 }
    $2 == "bascule" && index($5, given) == 1 { seen = 1 }
    END { exit !seen }' "$1/$MEMORY/JOURNAL.md" 2>/dev/null
}

# handoff_journal <dir> <n> <command>: the trace of a switch — the brief of step n given to a
# fresh context by that command —, written once per boundary.
handoff_journal() {
  handed_off "$1" "$2" \
    || journal_add "$1" bascule "$3" - "consigne de l'étape $2 donnée à un contexte neuf : $(cut_bytes "$(plan_title "$1/$MEMORY/PLAN.md" "$2")" 120)"
}

# handoff_brief <dir> <n> [from]: the brief of step n for a fresh context, built from the disk
# alone: what the plan, the cadrage, the state and the journal say, then the instructions.
# For a step already in progress — a context opened it and did not close it — the same brief says
# so: the step is resumed, not started again. forge.sh handoff never gives that one, it refuses in
# the middle of a step; forge.sh relay does, to the fresh session that follows one that did not
# finish (scripts/lib/relay.sh).
# With <from> the brief addresses a fresh session that takes over — forge.sh takeover, which has
# checked the approval: `launcher` when the launcher opened that session, `clear` otherwise. The
# first line says so, and the instructions give the role of such a session instead of the one of
# a subagent; what is read on the disk is the same, and so is the bound.
# What such a session does after its commit is read on the plan. Another step left to do: closing
# this one reaches a boundary — under the launcher `step done` notes it and the Stop hook lays the
# mark, so the session ends its turn; without the launcher the following steps go to subagents.
# None left: nothing is noted and no mark is laid, so a session that ended its turn there would
# sit idle before the report — the brief tells it to go on by itself, launcher or not.
handoff_brief() {
  local d=$1 n=$2 from=${3:-} m=$1/$MEMORY f=$1/$MEMORY/PLAN.md state accord keys list total decisions key resumed=0 already=''
  state=$(state_text "$d")
  accord=$(accord_status "$d")
  [[ $(plan_field "$f" "$n" statut) != 'en cours' ]] || { resumed=1; already=', déjà en cours,'; }
  if [[ -n $from ]]; then say "relève — consigne de l'étape $n$already pour une session neuve, $(takeover_origin "$from"), lue sur le disque par forge.sh takeover"
  elif ((resumed)); then say "reprise — consigne de l'étape $n, déjà en cours, pour un contexte neuf, lue sur le disque par forge.sh relay"
  else say "bascule — consigne de l'étape $n pour un contexte neuf, lue sur le disque par forge.sh handoff"; fi
  say "plugin : $(cut_bytes "$(sed -n '1s/^# État — //p' <<<"$state")" 120) — dossier $d"
  say "mode : $(cut_bytes "$(state_field "$state" mode)" 40) — phase : $(cut_bytes "$(state_field "$state" phase)" 40)"
  say "étape $n : $(cut_bytes "$(plan_title "$f" "$n")" 200)"
  for key in but fichiers test vérification commit; do
    say "- $key : $(cut_bytes "$(plan_field "$f" "$n" "$key")" "$HANDOFF_FIELD")"
  done
  case $accord in
    valide) say "accord : valide — le « Oui » de Soon porte sur le cadrage actuel" ;;
    périmé) say "accord : périmé — le cadrage a changé depuis le « Oui » ; mode hypothèses : rien n'est commité, rien n'est poussé, jusqu'à un nouvel accord de Soon" ;;
    *) say "accord : en attente — mode hypothèses : rien n'est commité, rien n'est poussé" ;;
  esac
  keys=$(cadrage_pending "$d")
  if [[ -z $keys ]]; then say "à demander : rien à redemander — chaque réponse est consignée dans $MEMORY/CADRAGE.md"
  else say "à demander : $(cut_bytes "$(grep -c . <<<"$keys") ligne(s) du cadrage — $(tr '\n' ';' <<<"$keys" | sed 's/;$//; s/;/ ; /g')" "$HANDOFF_LINE")"; fi
  list=$(awk '/^## / { inside = ($0 == "## Blocages ouverts") }
    inside && /^- / && $0 != "- aucun" { sub(/^- /, ""); printf "%s%s", sep, $0; sep = " ; " }' <<<"$state")
  say "blocages : $(cut_bytes "${list:-aucun}" "$HANDOFF_LINE")"
  list=$(awk '/^## / { inside = ($0 == "## Hypothèses et risques") } inside && index($0, "- hypothèse : ") == 1' "$f")
  total=$(grep -c . <<<"$list")
  if ((total == 0)); then say "hypothèses du plan : aucune"
  else
    say "dernières hypothèses du plan ($((total < HANDOFF_HYPS ? total : HANDOFF_HYPS)) sur $total) :"
    tail -n "$HANDOFF_HYPS" <<<"$list" | cut_bullets "$HANDOFF_LINE"
  fi
  # The switches and the takeovers themselves are left out: a brief does not change with its own trace.
  list=$(grep -E '^[0-9]' "$m/JOURNAL.md" 2>/dev/null | awk -F ' [|] ' '$2 != "bascule" && $2 != "relève"')
  total=$(grep -c . <<<"$list")
  if ((total == 0)); then say "faits du journal : aucun"
  else
    say "derniers faits du journal ($((total < HANDOFF_FACTS ? total : HANDOFF_FACTS)) sur $total) :"
    tail -n "$HANDOFF_FACTS" <<<"$list" | cut_bullets "$HANDOFF_LINE"
  fi
  decisions=$(grep -c '^## ' "$m/DECISIONS.md" 2>/dev/null)
  say "le reste est sur le disque, sous $m/ : JOURNAL.md, DECISIONS.md (${decisions:-0} décision(s)), PLAN.md, CADRAGE.md"
  say ""
  say "Instructions for the context that receives this brief:"
  [[ -z $from ]] || say "- First, a word to Soon, in French, two lines at most: where the work stands and what starts. No confirmation is asked: the approval is on the disk, and \`forge.sh takeover\` has just checked it."
  say "- This context is fresh: it knows this brief and the disk, and the disk is the authority. \`forge.sh\` stands for \`bash $FORGE_ROOT/scripts/forge.sh\`; \`forge.sh resume $d\` says the state again."
  say "- Nothing recorded is asked again: \`forge.sh cadrage-pending $d\` lists the only questions left. A context that cannot ask takes the recommended value as a hypothesis and notes it with \`forge.sh plan-note\`."
  say "- Read $FORGE_ROOT/docs/PARCOURS.md, section 4, then the files the step names."
  if ((resumed)); then
    say "- The step is already under way: a context before this one opened it and did not close it. Do not start it again; the journal and \`git status\` say what is already done."
    say "- The test first: when the journal shows no red run of the step's test, see it red before going on — \`forge.sh run $d $n -- <the step's test>\`."
  else
    say "- Start the step: \`forge.sh step $d start $n\`."
    say "- The test first, seen red: \`forge.sh run $d $n -- <the step's test>\` fails before the work."
  fi
  say "- Do the work. Never weaken a test to get green; each fact is written as it falls (forge.sh run, journal, decide, plan-note)."
  say "- Green: the same run passes, then the whole suite — \`forge.sh run $d $n -- bash tests/run-all.sh\` — and the step's verification."
  if [[ -n $from ]]; then
    say "- This session is fresh: it does this one step itself, marks it done — \`forge.sh step $d done $n\` — and commits with the step's message, under the valid approval."
    if ! step_left "$d" "$n"; then say "- Then it goes on by itself: this step is the last one left to do. After the commit come the end conditions, the delivery and the report — $FORGE_ROOT/docs/PARCOURS.md, sections 4 and 5 — and it does not end its turn before them: no step is left to hand over, to the launcher or to a subagent."
    elif [[ $from == launcher ]]; then say "- Then it ends its turn, right after the commit: the launcher closes this session and opens a fresh one for the next step."
    else say "- Then it is the main session again: each following step goes to a fresh subagent, one at a time, on the brief of \`forge.sh handoff $d\`."; fi
    return 0
  fi
  say "- A subagent commits nothing and reports: the main session reads its work again, runs the suite, marks the step done and commits."
  if [[ $accord == valide ]]; then
    say "- A fresh session, under the valid approval, marks the step done — \`forge.sh step $d done $n\` — and commits with the step's message."
  else
    say "- A fresh session has no valid approval — hypotheses mode: it marks the step done — \`forge.sh step $d done $n\` — and commits nothing, pushes nothing."
  fi
  say "- This context does this one step, then stops: the next step belongs to another fresh context — \`forge.sh handoff $d\`."
}

# @cmd handoff <dir> — la bascule vers un contexte neuf, décidée sur le disque à la frontière d'étape : refusée tant qu'une étape est en cours ; sinon la consigne bornée de la prochaine étape à faire, journalisée une fois sous « bascule » ; plan fini, renvoie au bilan
cmd_handoff() {
  local d f file n
  d=$(mem_dir "${1:-}") || exit 2
  [[ $# == 1 ]] || die "usage : handoff <dir>"
  need git
  for file in PLAN.md CADRAGE.md; do
    [[ -f $d/$MEMORY/$file ]] || die "pas de $MEMORY/$file dans $d : sans plan ni cadrage, aucune étape à confier"
  done
  f=$d/$MEMORY/PLAN.md
  grep -q '^### ' "$f" || die "le plan de $d n'a aucune étape : rien à confier — forge.sh plan-add"
  n=$(plan_first "$f" 'en cours')
  [[ -z $n ]] || die "étape $n en cours — la bascule se fait à la frontière d'étape ; un contexte neuf qui arrive ici reprend l'étape (forge.sh resume $d)"
  n=$(plan_first "$f" 'à faire')
  if [[ -z $n ]]; then
    plan_ending "$d"
    return 0
  fi
  handoff_brief "$d" "$n"
  handoff_journal "$d" "$n" "forge.sh handoff"
  return 0
}
