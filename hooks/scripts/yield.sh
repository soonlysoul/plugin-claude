#!/usr/bin/env bash
# yield — Stop hook. Under the launcher, a session at rest at a step boundary gives way: the hook
# lays the mark the launcher reads, and the launcher closes that session and opens a fresh one.
# The launcher gives its sessions its run folder — an existing directory, private to that run —
# in PLUGIN_FORGE_ATELIER. Two files live there, the only things this hook ever writes or removes:
# - `frontiere`, the note of `forge.sh step <dir> done <n>` (scripts/lib/handoff.sh): the boundary
#   a session reached — three lines: the plugin's folder, the session, the next step;
# - `releve`, the mark this hook lays: the same three lines, written whole or not at all — a
#   temporary file beside it, then a rename. The note is then removed.
# The mark is laid only when all of this holds, read in the input and on the disk:
# - the note names the session that stops — its `session_id` —, and that line is not empty;
# - nothing runs behind the session: `background_tasks` and `session_crons` are absent or empty
#   lists — with anything in them the session is paused, not done, and will be woken up;
# - the folder of the note is a managed repository — it holds docs/memoire/ETAT.md — in phase
#   « travail », under an approval that `forge.sh accord` finds valid, with no step in progress,
#   and the first step left to do is the one the note names;
# - the step is committed: git has nothing to say of that folder outside docs/memoire/, untracked
#   files included — the memory written after the commit goes with the next step's commit.
# Otherwise no mark, and the note stays for a later stop — except a note that is stale for good,
# which is removed: its folder is no longer a managed repository, or its plan has left that
# boundary (a step in progress, another step to do, none left).
# It never blocks a stop and never says a word to the session: it prints nothing, neither on
# stdout — where the platform would read a decision — nor on stderr, and exit code 0 is its only
# way out. It writes nothing in the repository, nothing in docs/memoire/.
# Mute path, on bash builtins alone (no jq, no subprocess), in this order: no launcher —
# PLUGIN_FORGE_ATELIER empty, or not an existing directory —; no note in its run folder; a
# `claude -p` session (CLAUDE_CODE_ENTRYPOINT that starts with `sdk`) or a session of forge.sh
# relay (PLUGIN_FORGE_RELAY) — started from inside a session of the launcher, they carry its
# folder and are not the session it would close —; an event other than Stop. All but the last
# come before the input is read: the input of a Stop hook carries the last message of the
# session, and bash reads a pipe one byte at a time — without the launcher the hook costs the
# same whatever that message weighs. Whose note it is and what runs behind the session are read
# by bash alone as well.
# Fail-open: a failure never holds a session back. On Stop, exit code 2 prevents the stop:
# whatever ends this script before its last line ends it with code 0 — a script cut short on the
# disk included, which bash would otherwise leave with code 2, a syntax error. hooks.json declares
# "onFailure": "continue" as the model wants it; it has no effect on a Stop hook. The platform
# still enforces the timeout.
trap 'exit 0' EXIT

# 1. Mute path, bash builtins only. Without the launcher, or without a note, nothing is read.
atelier=${PLUGIN_FORGE_ATELIER:-}
[[ -n $atelier && -d $atelier ]] || exit 0
note=$atelier/frontiere
[[ -f $note ]] || exit 0
[[ ${CLAUDE_CODE_ENTRYPOINT:-} != sdk* && -z ${PLUGIN_FORGE_RELAY:-} ]] || exit 0
# From here on nothing this script runs can say a word.
exec >/dev/null 2>&1
IFS= read -r -d '' input || true

# json_string <name> <key>: <name> set to the string value of the first "<key>" of the input, by
# bash alone. A quote inside a JSON string is escaped: "<key>" followed by a colon is a key.
json_string() {
  local re="\"$2\"[[:space:]]*:[[:space:]]*\"((\\\\.|[^\"\\\\])*)\"" value
  [[ $input =~ $re ]] || return 1
  value=${BASH_REMATCH[1]//\\\"/\"}
  printf -v "$1" '%b' "${value//\\\//\/}"
}
# busy <key>: the input carries "<key>" with anything but an empty list.
busy() {
  local re="\"$1\"[[:space:]]*:[[:space:]]*([^[[:space:]]|\\[[[:space:]]*[^][:space:]])"
  [[ $input =~ $re ]]
}

json_string event hook_event_name || exit 0
[[ $event == Stop ]] || exit 0
# The note: the plugin's folder, the session that reached the boundary, the next step.
folder="" owner="" step=""
{ IFS= read -r folder; IFS= read -r owner; IFS= read -r step; } <"$note"
# The session that stops is the one of the note; a note without a session is nobody's.
json_string session session_id || exit 0
[[ -n $owner && $owner == "$session" ]] || exit 0
# The input is one whole object: cut short, it says nothing of what runs behind the session.
opening='^[[:space:]]*\{' closing='\}[[:space:]]*$'
[[ $input =~ $opening && $input =~ $closing ]] || exit 0
busy background_tasks && exit 0
busy session_crons && exit 0

# 2. Beyond the mute path: what the disk says of the folder the note names.
# stale: the note says a boundary that is gone for good. It is removed, and no mark is laid.
stale() {
  rm -f "$note"
  exit 0
}
[[ $folder == /* && $folder != *[[:cntrl:]]* && -f $folder/docs/memoire/ETAT.md ]] || stale
[[ $step =~ ^[0-9]{1,6}$ ]] || stale
plan=$folder/docs/memoire/PLAN.md
[[ -f $plan ]] || stale
[[ -r $plan && -r $folder/docs/memoire/ETAT.md ]] || exit 0
# The plan, read as the tool reads it: the first step in progress, the first one left to do.
number="" todo="" doing=0 found=0
while IFS= read -r line || [[ -n $line ]]; do
  case $line in
    '### '*) number=${line#'### '} number=${number%% *} number=${number%.} ;;
    '- statut : en cours') doing=1 ;;
    '- statut : à faire') ((found)) || { found=1 todo=$number; } ;;
  esac
done <"$plan"
((!doing && found)) && [[ $todo == "$step" ]] || stale
# The phase, as ETAT.md says it: the autonomous work, nothing else.
state="" phase=""
IFS= read -r -d '' state <"$folder/docs/memoire/ETAT.md" || true
state=$'\n'$state
if [[ $state == *$'\n'"- phase : "* ]]; then
  phase=${state#*$'\n'"- phase : "}
  phase=${phase%%$'\n'*}
fi
[[ $phase == travail ]] || exit 0
# The approval is the tool's to say: valid, nothing else. A tool that cannot run says nothing.
self=${BASH_SOURCE[0]}
[[ $self == /* ]] || self=$PWD/$self
if [[ $self == */hooks/scripts/* ]]; then plugin=${self%/hooks/scripts/*}; else plugin=${self%/*}/../..; fi
[[ -f $plugin/scripts/forge.sh ]] || exit 0
"${BASH:-bash}" "$plugin/scripts/forge.sh" accord "$folder" </dev/null || exit 0
# The step is committed: nothing to say of the folder outside docs/memoire/. Git is asked without
# its optional locks: it reads the index and does not refresh it on the disk.
changes=$(git --no-optional-locks -C "$folder" status --porcelain -- . ':(exclude)docs/memoire') || exit 0
[[ -z $changes ]] || exit 0

# 3. The mark, written whole beside its place, then renamed; the note has done its work.
mark=$atelier/releve tmp=$atelier/.releve.$$
if { printf '%s\n%s\n%s\n' "$folder" "$owner" "$step" >"$tmp"; } && mv -f "$tmp" "$mark"; then rm -f "$note"
else rm -f "$tmp"; fi
exit 0
