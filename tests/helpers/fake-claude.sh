#!/usr/bin/env bash
# A fake `claude`, for the tests of forge.sh relay. A test installs it under the name `claude` in
# a temporary directory placed first in PATH; it plays one `claude -p "<prompt>" …` session without
# any model. It never reaches the real claude: it runs bash, jq, sed, and the forge.sh its prompt
# names, nothing else.
# The test drives it through the environment — the tool under test reads none of these:
#   FAKE_CLAUDE_LOG     the file that receives one JSON record per call: {"cwd": …, "args": […],
#                       "env": {"PLUGIN_FORGE_RELAY": …}} — the mark its caller gave it in its
#                       environment, null when it gave none
#   FAKE_CLAUDE_MODE    what each call does: one word per call, the last one repeated
#                         done    the step its prompt names, with forge.sh: step start, a red run,
#                                 a green run, step done
#                         start   opens the step, sees its test red, and stops there
#                         idle    nothing
#                         block   blocks the step, with FAKE_CLAUDE_REASON
#                         failed  nothing, then the result of a failed run: is_error, exit 1
#                         error   nothing, then an output that is not JSON, exit 1
#   FAKE_CLAUDE_COSTS   the cost each call reports, in dollars: one number per call, the last one
#                       repeated (0.25 when unset)
#   FAKE_CLAUDE_REASON  the reason of a block
# Its output is the one object a real `claude -p --output-format json` prints, with the fields a
# caller reads: `session_id`, `total_cost_usd`, `is_error`.
set -u
[[ -n ${FAKE_CLAUDE_LOG:-} ]] || { echo "fake claude: FAKE_CLAUDE_LOG is not set — a test double, driven by its test" >&2; exit 64; }

# `--` after --args: an argument that starts with a dash is a string of the record, not an option of jq.
jq -nc --arg cwd "$PWD" '{cwd: $cwd, args: $ARGS.positional, env: {PLUGIN_FORGE_RELAY: $ENV.PLUGIN_FORGE_RELAY}}' --args -- "$@" >>"$FAKE_CLAUDE_LOG" || exit 64
rank=$(grep -c '' "$FAKE_CLAUDE_LOG")

# pick <list> <default>: the word of the list for this call, the last one when the list is shorter.
pick() {
  local -a words
  read -ra words <<<"$1"
  ((${#words[@]})) || { printf '%s' "$2"; return; }
  ((rank <= ${#words[@]})) && printf '%s' "${words[rank - 1]}" || printf '%s' "${words[-1]}"
}
mode=$(pick "${FAKE_CLAUDE_MODE:-}" idle)
cost=$(pick "${FAKE_CLAUDE_COSTS:-}" 0.25)

# The prompt: the argument that follows -p.
prompt=''
for ((i = 1; i < $#; i++)); do
  if [[ ${!i} == -p || ${!i} == --print ]]; then
    j=$((i + 1))
    prompt=${!j}
    break
  fi
done
[[ -n $prompt ]] || { echo "fake claude: only \`-p \"<prompt>\"\` is played" >&2; exit 64; }

# Everything the session uses is read in the brief: the tool, the folder, the step, its test, its
# file — as a fresh context would.
tool=$(sed -n 's/.*`forge\.sh` stands for `bash \([^`]*\)`.*/\1/p' <<<"$prompt" | head -n 1)
dir=$(sed -n 's/^plugin : .* — dossier //p' <<<"$prompt" | head -n 1)
step=$(sed -n 's/^étape \([0-9][0-9]*\) : .*/\1/p' <<<"$prompt" | head -n 1)
test=$(sed -n 's/^- test : //p' <<<"$prompt" | head -n 1)
file=$(sed -n 's/^- fichiers : //p' <<<"$prompt" | head -n 1)
forge() { bash "$tool" "$@" >/dev/null 2>&1; }
readable() { [[ -f $tool && -d $dir && -n $step && -n $test && -n $file ]] || { echo "fake claude: unreadable brief" >&2; exit 64; }; }
# A brief that resumes a step does not ask to start it again.
start_step() { ! grep -q '^- Start the step: ' <<<"$prompt" || forge step "$dir" start "$step"; }

result() { # <is_error>
  jq -nc --arg id "$(printf '00000000-0000-4000-8000-%012d' "$rank")" --argjson cost "$cost" --argjson error "$1" \
    '{type: "result", subtype: (if $error then "error_during_execution" else "success" end), is_error: $error,
      result: "fake session", session_id: $id, total_cost_usd: $cost}'
}

case $mode in
  done)
    readable
    start_step
    forge run "$dir" "$step" -- bash "$test"
    : >"$dir/$file"
    forge run "$dir" "$step" -- bash "$test"
    forge step "$dir" done "$step"
    ;;
  start)
    readable
    start_step
    forge run "$dir" "$step" -- bash "$test"
    ;;
  idle) ;;
  block)
    readable
    forge step "$dir" block "$step" "${FAKE_CLAUDE_REASON:-prérequis absent}"
    ;;
  failed)
    result true
    exit 1
    ;;
  error)
    echo "Error: the fake session failed before any result"
    exit 1
    ;;
  *)
    echo "fake claude: unknown mode « $mode »" >&2
    exit 64
    ;;
esac
result false
