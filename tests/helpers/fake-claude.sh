#!/usr/bin/env bash
# A fake `claude`, for the tests of forge.sh relay and of the launcher. A test installs it under
# the name `claude` in a temporary directory placed first in PATH; it plays one
# `claude -p "<prompt>" …` session without any model. It never reaches the real claude: it runs
# bash, jq, sed, and the forge.sh its prompt names, nothing else.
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
#
# For the tests of the launcher (scripts/atelier.sh) it plays an interactive session instead, when
# its test sets:
#   FAKE_CLAUDE_SCENARIO  a file, one line per launch, the last one repeated — what that session does:
#                           exit <code>             ends at once with that code
#                           stay <ticks>            stays open that many twentieths of a second, ends with 0
#                           wait                    stays open until it is closed
#                           mark <folder>           lays the mark of the Stop hook, which names that
#                                                   folder, then stays open until it is closed
#                           mark-stubborn <folder>  the same, and SIGTERM does not close it
#                           mark-stay <folder>      lays the mark, waits until it is taken, stays open
#                                                   a little longer and ends with 0 — if nobody closes it
#                           int-mark <folder>       lays the mark when it receives SIGINT, then stays
#                                                   open until it is closed
# Its record in FAKE_CLAUDE_LOG then also says its process, whether its three standard descriptors
# are a terminal, the signals it ignores from its start, whether PLUGIN_FORGE_ATELIER names an
# existing directory, and what its environment holds of PLUGIN_FORGE_ATELIER, PLUGIN_FORGE_RELAY,
# ANTHROPIC_API_KEY and ANTHROPIC_AUTH_TOKEN. What happens to a session goes to
# FAKE_CLAUDE_LOG.events, « <launch> <word> »: ready, left, term, int, stayed, kept, unclosed.
# A session nobody closes ends by itself after 20 seconds, with code 70.
set -u
[[ -n ${FAKE_CLAUDE_LOG:-} ]] || { echo "fake claude: FAKE_CLAUDE_LOG is not set — a test double, driven by its test" >&2; exit 64; }

# A session of the launcher (scripts/atelier.sh): with FAKE_CLAUDE_SCENARIO the fake plays an
# interactive session instead — no prompt, no model, nothing printed. It records what it received,
# then does what the line of the scenario says for this launch.
if [[ -n ${FAKE_CLAUDE_SCENARIO:-} ]]; then
  # Read before anything is changed: which of these signals this process ignores from its start.
  ignored=$(trap -p INT QUIT TERM HUP)
  # terminal <fd> <name>: <name> set to true when the descriptor is a terminal — read here, not in
  # a command substitution, whose stdout is a pipe.
  terminal() { if [[ -t $1 ]]; then printf -v "$2" true; else printf -v "$2" false; fi; }
  terminal 0 on_stdin
  terminal 1 on_stdout
  terminal 2 on_stderr
  folder=false
  [[ -n ${PLUGIN_FORGE_ATELIER:-} && -d $PLUGIN_FORGE_ATELIER ]] && folder=true
  jq -nc --arg cwd "$PWD" --arg ignored "$ignored" --argjson pid "$$" --argjson folder "$folder" \
    --argjson stdin "$on_stdin" --argjson stdout "$on_stdout" --argjson stderr "$on_stderr" \
    '{cwd: $cwd, args: $ARGS.positional, pid: $pid, tty: {stdin: $stdin, stdout: $stdout, stderr: $stderr},
      ignored: $ignored, run_folder: $folder,
      env: {PLUGIN_FORGE_ATELIER: $ENV.PLUGIN_FORGE_ATELIER, PLUGIN_FORGE_RELAY: $ENV.PLUGIN_FORGE_RELAY,
            ANTHROPIC_API_KEY: $ENV.ANTHROPIC_API_KEY, ANTHROPIC_AUTH_TOKEN: $ENV.ANTHROPIC_AUTH_TOKEN}}' \
    --args -- "$@" >>"$FAKE_CLAUDE_LOG" || exit 64
  rank=$(grep -c '' "$FAKE_CLAUDE_LOG")
  line=$(sed -n "${rank}p" "$FAKE_CLAUDE_SCENARIO" 2>/dev/null)
  [[ -n $line ]] || line=$(tail -n 1 "$FAKE_CLAUDE_SCENARIO" 2>/dev/null)
  read -r action rest <<<"$line"
  mark=${PLUGIN_FORGE_ATELIER:-}/releve
  # event <word>: what happened to this session, « <launch> <word> », for the test to read.
  event() { printf '%s %s\n' "$rank" "$1" >>"$FAKE_CLAUDE_LOG.events"; }
  # lay_mark <folder>: the mark of the Stop hook (hooks/scripts/yield.sh) — the plugin's folder, the
  # session, the next step — written whole: a file beside it, then a rename.
  lay_mark() {
    printf '%s\n%s\n%s\n' "$1" "fake-session-$rank" "$((rank + 1))" >"${mark%/*}/.releve.$$" && mv -f "${mark%/*}/.releve.$$" "$mark"
  }
  # linger <ticks>: stay open, a twentieth of a second at a time — a session that is killed leaves
  # no process behind it for longer than that.
  linger() {
    local i
    for ((i = 0; i < $1; i++)); do sleep 0.05; done
  }
  # unclosed: nobody closed a session that waited for it — 20 seconds, then a code of its own.
  unclosed() {
    linger 400
    event unclosed
    exit 70
  }
  case $action in
    exit) exit "${rest:-0}" ;;
    stay)
      event ready
      linger "${rest:-10}"
      event left
      exit 0
      ;;
    wait)
      event ready
      unclosed
      ;;
    mark)
      event ready
      lay_mark "$rest"
      unclosed
      ;;
    mark-stubborn)
      trap 'event term' TERM
      event ready
      lay_mark "$rest"
      unclosed
      ;;
    mark-stay)
      event ready
      lay_mark "$rest"
      for ((i = 0; i < 200; i++)); do
        [[ -e $mark ]] || break
        sleep 0.05
      done
      [[ ! -e $mark ]] || { event kept; exit 71; }
      linger 8
      event stayed
      exit 0
      ;;
    int-mark)
      trap 'event int; lay_mark "$rest"' INT
      event ready
      unclosed
      ;;
    *)
      echo "fake claude: unknown action « $action » in the scenario" >&2
      exit 64
      ;;
  esac
fi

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
