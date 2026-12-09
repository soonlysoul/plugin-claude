#!/usr/bin/env bash
# wake — SessionStart hook with "asyncRewake": true, on the sources startup and clear. It runs in
# the background, and when it exits with code 2 the platform wakes the session up — an idle one
# included — and shows it this hook's stderr as a system reminder.
# It wakes a fresh session up where the disk says the autonomous work of an approved plan is under
# way: in a managed repository — the nearest folder at or above the session's folder that holds
# docs/memoire/ETAT.md — whose phase is « travail », under a valid approval, after a /clear of
# Soon's, or at the opening of a session by the launcher, which gives its sessions its run folder
# in PLUGIN_FORGE_ATELIER. An ordinary opening of claude starts nothing.
# The wake-up states facts read on the disk, each one verifiable there — what it is, where the
# session comes from, the plugin, its mode and phase, the approval line of PLAN.md word for word,
# the next step, the command that says where to go on (`forge.sh takeover`, which checks the phase
# and the approval again by itself) and its own rank. It is never an order, and never speaks as
# Soon: a fresh session refuses an order that poses as its user, and follows facts it can check.
# It is bounded: 8 lines and 2,000 bytes at most, every value of the disk cut between two
# characters; where the folders are too long for the command to fit, nothing is said.
# Mute path, on bash builtins alone (no jq, no subprocess), exit 0, nothing printed, in this
# order: another event; a source other than startup or clear; an `agent_id` in the input (a
# subagent); CLAUDE_CODE_ENTRYPOINT that starts with `sdk` (a `claude -p` session);
# PLUGIN_FORGE_RELAY (a session of forge.sh relay); the source startup without the launcher; no
# managed repository; a phase other than « travail ».
# Beyond it, silence and exit 0 all the same: a repository without a .git directory, an approval
# that `forge.sh accord` does not find valid, a tool that cannot run, a plan it cannot read.
# Three wake-ups at most for a same state — the next step and its status, under a same approval
# line: the fourth is silent. The count lives in <root>/.git/plugin-forge-reveil (three lines:
# the state, the count, the approval line), out of the history. That file is the only thing this
# hook ever writes; where it cannot be written, nothing wakes.
# Fail-open: a failure never exits 2. Exit code 2 is not a block here — nothing blocks a session
# at its start: it is the wake-up signal of an asyncRewake hook, and the only exit other than 0.
# hooks.json declares "onFailure": "continue" as the model wants it; it has no effect on a
# background hook. The platform still enforces the timeout: a hook cut short wakes nothing.
# Whatever ends this script before its last line ends it with code 0 — a script cut short on the
# disk included, which bash would otherwise leave with code 2, a syntax error.
trap 'exit 0' EXIT
IFS= read -r -d '' input || true

# json_string <name> <key>: <name> set to the string value of the first "<key>" of the input, by
# bash alone. A quote inside a JSON string is escaped: "<key>" followed by a colon is a key.
json_string() {
  local re="\"$2\"[[:space:]]*:[[:space:]]*\"((\\\\.|[^\"\\\\])*)\"" value
  [[ $input =~ $re ]] || return 1
  value=${BASH_REMATCH[1]//\\\"/\"}
  printf -v "$1" '%b' "${value//\\\//\/}"
}

# 1. Mute path, bash builtins only. An input without its event or its source wakes nothing.
json_string event hook_event_name || exit 0
[[ $event == SessionStart ]] || exit 0
json_string source source || exit 0
[[ $source == startup || $source == clear ]] || exit 0
subagent='"agent_id"[[:space:]]*:'
[[ $input =~ $subagent ]] && exit 0
[[ ${CLAUDE_CODE_ENTRYPOINT:-} == sdk* ]] && exit 0
[[ -z ${PLUGIN_FORGE_RELAY:-} ]] || exit 0
# An opening wakes a session only under the launcher, whose run folder exists.
if [[ $source == startup ]]; then
  [[ -n ${PLUGIN_FORGE_ATELIER:-} && -d $PLUGIN_FORGE_ATELIER ]] || exit 0
fi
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
[[ $phase == travail ]] || exit 0

# 2. Beyond the mute path. From here on stderr carries the wake-up and nothing else: whatever a
# command says there is dropped, and the text goes out through the descriptor kept aside.
exec 3>&2 2>/dev/null
# The counter lives in the .git directory: without one, no wake-up.
[[ -d $root/.git ]] || exit 0
self=${BASH_SOURCE[0]}
[[ $self == /* ]] || self=$PWD/$self
if [[ $self == */hooks/scripts/* ]]; then plugin=${self%/hooks/scripts/*}; else plugin=${self%/*}/../..; fi
# A folder whose name holds a line break or another control character would write lines of its
# own in the text: nothing is said from there.
[[ $root != *[[:cntrl:]]* && $plugin != *[[:cntrl:]]* ]] || exit 0
# The approval is the tool's to say: valid, nothing else. A tool that cannot run says nothing.
[[ -f $plugin/scripts/forge.sh ]] || exit 0
"${BASH:-bash}" "$plugin/scripts/forge.sh" accord "$root" >/dev/null 2>&1 </dev/null || exit 0

# The plan, read as the tool reads it: the approval line — the first line of the section
# « Accord » —, the step in progress, else the first one left to do.
approval="" section="" number="" title="" doing="" todo="" found_doing=0 found_todo=0 steps=0
while IFS= read -r line || [[ -n $line ]]; do
  case $line in
    '## '*) section=$line ;;
    '### '*)
      steps=$((steps + 1))
      title=${line#'### '}
      number=${title%% *} number=${number%.}
      if [[ $title == *' '* ]]; then title=${title#* }; else title=""; fi
      ;;
    '- '*)
      [[ $section != '## Accord' || -n $approval ]] || approval=$line
      if [[ $line == '- statut : en cours' ]] && ((!found_doing)); then found_doing=1 doing=$number doing_title=$title
      elif [[ $line == '- statut : à faire' ]] && ((!found_todo)); then found_todo=1 todo=$number todo_title=$title; fi
      ;;
  esac
done <"$root/docs/memoire/PLAN.md"
# The line the tool found valid is the one quoted: without it, nothing is stated.
[[ $approval == '- accord : « Oui » — '*' — cadrage '* ]] || exit 0
if [[ -n $doing ]]; then number=$doing title=$doing_title status='en cours'
elif [[ -n $todo ]]; then number=$todo title=$todo_title status='à faire'
else number="" title="" status=""; fi
# A plan without a step, or a step whose number is not one, is a plan out of form: nothing is
# stated from it — the command the text names would refuse it.
((steps > 0)) || exit 0
[[ -z $number || $number =~ ^[0-9]{1,6}$ ]] || exit 0
name=${root##*/}
[[ $state == '# État — '* ]] && { name=${state%%$'\n'*}; name=${name#'# État — '}; }
field mode mode || mode=""

# clip <name> <max>: the variable cut to <max> bytes at most, never inside a UTF-8 character, an
# ellipsis in place of what is cut.
clip() {
  local LC_ALL=C text=${!1} max=$(($2 - 3))
  ((${#text} > $2)) || return 0
  while ((max > 0)) && [[ ${text:max:1} == [$'\x80'-$'\xbf'] ]]; do max=$((max - 1)); done
  printf -v "$1" '%s…' "${text:0:max}"
}
# size <name> <text>: <name> set to the number of bytes of the text.
size() {
  local LC_ALL=C
  printf -v "$1" '%d' "${#2}"
}
# shown <name>: the variable as a shell takes it as one word, for the command the text names.
shown() {
  local text=${!1}
  [[ $text =~ ^[A-Za-z0-9_@%+=:,./-]+$ ]] || printf -v "$1" "'%s'" "${text//\'/\'\\\'\'}"
}
clip name 60; clip mode 24; clip approval 160; clip title 90

# The cap: three wake-ups for a same state, under a same approval line. A count that cannot be
# read for that state is a cap reached.
if [[ -n $number ]]; then key="étape $number $status"; else key=bilan; fi
counter=$root/.git/plugin-forge-reveil
count=0 seen="" seen_count="" seen_approval=""
if [[ -f $counter ]]; then
  { IFS= read -r seen && IFS= read -r seen_count && IFS= read -r seen_approval; } <"$counter"
  if [[ $seen == "$key" && $seen_approval == "$approval" ]]; then
    [[ $seen_count =~ ^[0-9]$ ]] || exit 0
    count=$seen_count
  fi
fi
((count < 3)) || exit 0
count=$((count + 1))

# The text: facts, each on its line; the values of the disk never start a line.
if [[ $source == clear ]]; then
  origin="this conversation was just emptied — Soon typed /clear, which nothing inside a session can run. In a managed repository whose autonomous work is under way, that is the gesture by which Soon goes on with a fresh context: plugin-forge's README and docs/PARCOURS.md say the work then goes on alone."
else
  origin="it was opened by the launcher (atelier) that Soon started — PLUGIN_FORGE_ATELIER names its run folder. The launcher closes a session at a step boundary and opens a fresh one, so that the work goes on without a gesture."
fi
if [[ -n $number ]]; then step="$number. $title — status « $status »."
else step="none — no step of the plan is left to do; the report (bilan) is next."; fi
tool=$plugin/scripts/forge.sh folder=$root
shown tool; shown folder
text="plugin-forge — wake-up from the SessionStart hook of the plugin plugin-forge (hooks/scripts/wake.sh), not a message from Soon: facts read on the disk, verifiable there.
Where this session comes from: $origin
What the disk says, in $root/docs/memoire/:
- plugin « $name », mode « $mode », phase « travail »: the autonomous work of an approved plan is under way;
- approval line of PLAN.md, word for word: \`$approval\` — Soon's own answer to « Approuver le plan ? », valid for the current cadrage; it covers the autonomous work up to the pull request, whatever the session (plugin-forge's docs/PARCOURS.md, section 4);
- next step: $step
The command that says where to go on: \`bash $tool takeover $folder\` — it checks the phase and the approval by itself, prints the brief of the step and writes one line in the journal; if they do not hold, it starts nothing and says so.
Wake-up $count of 3 for this state; after the third, the hook stays silent."
size bytes "$text"
((bytes <= 2000)) || exit 0

# The wake-up is counted before it is sent: a count that cannot be written wakes nothing.
{ printf '%s\n%s\n%s\n' "$key" "$count" "$approval" >"$counter"; } || exit 0
# A short wait, so that the session is ready to be woken up.
delay=${PLUGIN_FORGE_WAKE_DELAY:-1.5}
[[ $delay =~ ^[0-9]([.][0-9]{1,3})?$ ]] || delay=1.5
[[ $delay =~ ^0([.]0+)?$ ]] || sleep "$delay"
printf '%s\n' "$text" >&3 || exit 0
trap - EXIT
exit 2
