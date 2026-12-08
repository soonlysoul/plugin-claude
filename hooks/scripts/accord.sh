#!/usr/bin/env bash
# PostToolUse hook on AskUserQuestion: writes Soon's approval into docs/memoire/PLAN.md.
# Fail-open: a crash, an unreadable input or a missing tool writes nothing and blocks nothing —
# without the line, the guard keeps refusing every outgoing gesture, so failing is the safe side.
#
# The only approval is the answer « Oui », without a note, to the question « Approuver le plan ? ».
# It is read from the tool's response, never from the input Claude wrote. The line carries the
# date and the fingerprint of CADRAGE.md: a cadrage that changes later makes the approval stale.
# The plan is the one of the managed repository around `cwd`, or the docs/memoire/PLAN.md path
# the question names (the description of its « Oui » option) when the session runs elsewhere.

IFS= read -r -d '' input
# Fast path, builtins only: another question is none of this hook's business.
[[ $input == *'Approuver le plan ?'* ]] || exit 0
command -v jq >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || exit 0

Q='Approuver le plan ?'
# answer<TAB>notes — from tool_response alone; a response given as text is read as text.
fields=$(jq -r --arg q "$Q" '
  select(.tool_name == "AskUserQuestion") | .tool_response as $r
  | if ($r | type) == "object" then
      [($r.answers[$q]? // "" | tostring), ($r.annotations[$q]?.notes? // "" | tostring)]
    elif ($r | type) == "string" and ($r | contains("\"" + $q + "\"=\"")) then
      [($r | split("\"" + $q + "\"=\"")[1] | split("\"")[0]),
       (if ($r | test("notes?\\s*:"; "i")) then "note jointe à la réponse" else "" end)]
    else empty end
  | map(gsub("[\\t\\n]"; " ")) | join("\t")' <<<"$input" 2>/dev/null) || exit 0
[[ -n $fields ]] || exit 0
answer=${fields%%$'\t'*} notes=${fields#*$'\t'}

# The plan: around cwd first, else the one the question names.
plan=''
dir=$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)
while [[ $dir == /* ]]; do
  if [[ -f $dir/docs/memoire/PLAN.md ]]; then plan=$dir/docs/memoire/PLAN.md; break; fi
  [[ $dir == / ]] && break
  dir=${dir%/*}
  dir=${dir:-/}
done
if [[ -z $plan ]]; then
  plan=$(jq -r '.tool_input.questions[]?.options[]?.description // empty' <<<"$input" 2>/dev/null \
    | grep -oE '/[^ "]*/docs/memoire/PLAN\.md' | head -n 1)
  [[ -n $plan && -f $plan ]] || exit 0
fi
cadrage=${plan%/PLAN.md}/CADRAGE.md
[[ -f $cadrage ]] || exit 0

tell() {
  jq -nc --arg c "$1" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $c}}'
  exit 0
}
[[ $answer == Oui ]] || tell "Pas d'accord : la réponse à « $Q » est « $answer ». Corrige le cadrage ou le plan selon ce que Soon dit, puis représente-les ; aucun geste sortant avant un « Oui »."
[[ -z $notes ]] || tell "Pas d'accord : le « Oui » de Soon porte une note (« $notes »). Seul un « Oui » sans note vaut accord : tiens compte de la note, puis représente le plan."

hash=$(git hash-object "$cadrage" 2>/dev/null) || exit 0
line="- accord : « Oui » — $(date -u +%Y-%m-%dT%H:%M:%SZ) — cadrage $hash"
# The first bullet of « ## Accord » — « en attente » or a stale approval — becomes the line.
tmp=$(mktemp) || exit 0
awk -v line="$line" '
  /^## / { inside = ($0 == "## Accord") }
  inside && /^- / && !done { print line; done = 1; next }
  { print }
  END { exit !done }' "$plan" >"$tmp" && cat "$tmp" >"$plan"
status=$?
rm -f "$tmp"
[[ $status == 0 ]] || exit 0
tell "Accord de Soon inscrit dans $plan : $line. Le travail autonome peut commencer ; un changement du cadrage demandera un nouvel accord."
