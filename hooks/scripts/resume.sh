#!/usr/bin/env bash
# resume — SessionStart hook (every source: startup, resume, clear, compact, fork) and PreCompact
# hook (manual, auto). In a managed repository — the nearest folder at or above the session's
# folder that holds docs/memoire/ETAT.md — a session that starts, starts again or comes out of a
# compaction receives the resume point read from the disk: what `forge.sh resume --read-only`
# says (mode, phase, next step, approval, lines still to ask, blockers, hypotheses, last green
# run, last journal fact), framed by a few instructions. Before a compaction, the summary is told
# what it must keep. Both are plain text on stdout: the platform adds the stdout of a SessionStart
# hook to the context, and takes that of a PreCompact hook as instructions for the summary.
# The output is bounded: 60 lines and 4,000 bytes at most, cut between two characters — well
# under the 10,000 characters the platform keeps.
# It writes nothing, anywhere: the disk is read, never put right from here.
# Installed for the account, it runs in every session: outside a managed repository, and once the
# phase is « terminé », it prints nothing, on bash builtins alone (no jq, no subprocess).
# Fail-open: it blocks neither a session nor a compaction. An unreadable input, a folder that is
# gone, an unreadable ETAT.md, a tool that cannot run: at worst nothing is printed, and the exit
# code is 0; hooks.json sets "onFailure": "continue". Without the tool, the content of ETAT.md
# stands for the resume point.
IFS= read -r -d '' input || true

# json_string <name> <key>: <name> set to the string value of the first "<key>" of the input, by
# bash alone. A quote inside a JSON string is escaped: "<key>" followed by a colon is a key.
json_string() {
  local re="\"$2\"[[:space:]]*:[[:space:]]*\"((\\\\.|[^\"\\\\])*)\"" value
  [[ $input =~ $re ]] || return 1
  value=${BASH_REMATCH[1]//\\\"/\"}
  printf -v "$1" '%b' "${value//\\\//\/}"
}

# 1. Fast path, bash builtins only: another event, no managed repository, a finished work.
# An input without an event is read as a session that starts.
json_string event hook_event_name || event=SessionStart
case $event in
  SessionStart | PreCompact) ;;
  *) exit 0 ;;
esac
# The session's folder: the cwd of the input, else the project's folder, else the hook's own.
json_string dir cwd && [[ $dir == /* ]] || dir=${CLAUDE_PROJECT_DIR:-}
[[ $dir == /* ]] || dir=$PWD
while [[ $dir == ?*/ ]]; do dir=${dir%/}; done
root=""
while [[ -n $dir ]]; do
  [[ -f $dir/docs/memoire/ETAT.md ]] && { root=$dir; break; }
  dir=${dir%/*}
done
[[ -n $root && -r $root/docs/memoire/ETAT.md ]] || exit 0
state=""
{ IFS= read -r -d '' state <"$root/docs/memoire/ETAT.md" || true; } 2>/dev/null

# field <name> <key>: <name> set to the value of the « - <key> : » line of ETAT.md.
field() {
  local text=$'\n'$state
  [[ $text == *$'\n'"- $2 : "* ]] || return 1
  text=${text#*$'\n'"- $2 : "}
  printf -v "$1" '%s' "${text%%$'\n'*}"
}
field phase phase || phase=""
[[ $phase == terminé ]] && exit 0
field mode mode || mode=""

# 2. In a managed repository: a bounded text.
# clip <name> <max>: the variable cut to <max> bytes at most, never inside a UTF-8 character, an
# ellipsis in place of what is cut.
clip() {
  local LC_ALL=C text=${!1} max=$(($2 - 3))
  ((${#text} > $2)) || return 0
  while ((max > 0)) && [[ ${text:max:1} == [$'\x80'-$'\xbf'] ]]; do max=$((max - 1)); done
  printf -v "$1" '%s…' "${text:0:max}"
}
# bounded <text> <lines> <line bytes> <bytes>: BOUNDED set to the lines of the text that fit — the
# first <lines>, each of <line bytes> at most, <bytes> in all, empty lines left out; CUT says
# whether some did not.
bounded() {
  local LC_ALL=C text=$1 line count=0
  BOUNDED="" CUT=0
  while [[ -n $text ]]; do
    line=${text%%$'\n'*}
    if [[ $text == *$'\n'* ]]; then text=${text#*$'\n'}; else text=""; fi
    [[ -n $line ]] || continue
    clip line "$3"
    if ((count >= $2 || ${#BOUNDED} + ${#line} + 1 > $4)); then CUT=1; break; fi
    BOUNDED+=$line$'\n'
    count=$((count + 1))
  done
}
# size <name> <text...>: <name> set to the number of bytes of the texts, a separator between two.
size() {
  local LC_ALL=C name=$1 all
  shift
  all="$*"
  printf -v "$name" '%d' "${#all}"
}
# emit <text>: the text on stdout, within the bound of the whole whatever it holds.
emit() {
  bounded "$1" 60 1000 4000
  printf '%s' "$BOUNDED"
  exit 0
}

if [[ $event == PreCompact ]]; then
  name=${root##*/}
  [[ $state == '# État — '* ]] && { name=${state%%$'\n'*}; name=${name#'# État — '}; }
  field step 'étape suivante' || step=""
  clip name 120; clip mode 40; clip phase 40; clip step 300
  emit "plugin-forge — this session works on a managed plugin: ${name:-unnamed}, folder $root, mode ${mode:-unknown}, phase ${phase:-unknown}. Its state is kept on the disk, in $root/docs/memoire/: after the compaction the disk is the authority. The summary must keep:
- the plugin's folder, its mode and its phase, as given above;
- the step in progress — « ${step:-unknown} » — and what is left of it: what is done, what remains, the files touched, the test of the step and its last result;
- every fact, decision, hypothesis and red or green run not yet written on the disk with forge.sh (run, journal, decide, plan-note): once compacted, what is not written is lost;
- what Soon said or asked that docs/memoire/ does not record yet;
- the instruction to start again with \`forge.sh resume $root\` and to go on where it says, without asking again what docs/memoire/CADRAGE.md records."
fi

# SessionStart: the resume point as the tool gives it, which reads the plan and the cadrage and
# writes nothing with --read-only. Its first line must say the mode and the phase of ETAT.md:
# anything else means the tool could not run, and ETAT.md itself stands for the resume point.
self=${BASH_SOURCE[0]}
[[ $self == /* ]] || self=$PWD/$self
if [[ $self == */hooks/scripts/* ]]; then plugin=${self%/hooks/scripts/*}; else plugin=${self%/*}/../..; fi
point=""
if [[ -f $plugin/scripts/forge.sh ]]; then
  point=$("${BASH:-bash}" "$plugin/scripts/forge.sh" resume "$root" --read-only 2>/dev/null </dev/null) || point=""
  [[ $point == "reprise de "*" — mode $mode, phase $phase"* ]] || point=""
fi
if [[ -n $point ]]; then
  head="plugin-forge — resume point of the managed plugin in $root, read from the disk by forge.sh resume:"
  more="… cut here: \`forge.sh resume $root\` says the rest."
else
  point=$state
  head="plugin-forge — resume point of the managed plugin in $root; forge.sh could not run, so this is docs/memoire/ETAT.md:"
  more="… cut here: the rest is in $root/docs/memoire/ETAT.md."
fi
foot="When the work on this plugin goes on, it goes on from this point:
- The disk is the authority, not the memory of an earlier conversation: the state is in $root/docs/memoire/, and \`forge.sh resume $root\` says it again.
- Nothing recorded is asked again: \`forge.sh cadrage-pending $root\` lists the only questions left.
- The method is $plugin/docs/PARCOURS.md: read it and go on at the phase named above. The tool is $plugin/scripts/forge.sh; each fact is written as it falls (run, journal, decide, plan-note).
- One context does one step of the plan: at a step boundary the next step goes to a fresh context — \`forge.sh handoff $root\` says how.
- A session that a /clear of Soon's or the launcher has just opened, where the autonomous work is under way under a valid approval, takes over with \`forge.sh takeover $root\`, which checks both again and gives the brief of the step."
# The resume point takes what the frame leaves of the bound: the instructions are never the part cut.
size room "$head" "$more" "$foot"
room=$((3990 - room))
bounded "$point" 40 600 "$((room > 0 ? room : 0))"
((CUT)) && BOUNDED+=$more$'\n'
emit "$head"$'\n'"$BOUNDED$foot"
