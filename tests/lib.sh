# shellcheck shell=bash disable=SC2034  # variables set here are read by the sourcing test
# Shared helpers of the deterministic suite: bash + jq, no network, no Claude session.
# Source it from a test file, set SUITE, call the assertions, end with `finish`.
# A test never works in the plugin's own repository: it builds what it needs under new_tmp.

# PLUGIN_UNDER_TEST points a test at a mutated copy of the plugin, to prove it fails there.
PLUGIN_ROOT=${PLUGIN_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
SCRIPTS="$PLUGIN_ROOT/hooks/scripts"
PASS=0 FAIL=0 SKIP=0
TMP_DIRS=()

# The suite must not depend on the session it runs from — a session of the launcher included,
# which carries the launcher's run folder, a session of the relay, which carries its mark, and a
# `claude -p` session, whose entry point the wake-up hook reads. Nor on which session it is: the
# platform names it for the commands a session runs, and the tool notes that name at a step
# boundary under the launcher.
unset CLAUDE_PROJECT_DIR CLAUDE_PLUGIN_ROOT CLAUDE_PLUGIN_DATA PLUGIN_FORGE_ATELIER
unset PLUGIN_FORGE_RELAY PLUGIN_FORGE_WAKE_DELAY CLAUDE_CODE_ENTRYPOINT CLAUDE_CODE_SESSION_ID
# Nor on what the launcher reads when it is started (scripts/atelier.sh): whether that is from
# inside Claude, its own settings, the paid keys it takes out of the environment of its sessions.
unset CLAUDECODE PLUGIN_FORGE_ATELIER_MAX PLUGIN_FORGE_ATELIER_POLL PLUGIN_FORGE_ATELIER_GRACE
unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN

pass() { PASS=$((PASS + 1)); printf '  ok     %s\n' "$1"; }
fail() {
  FAIL=$((FAIL + 1)); printf '  ÉCHEC  %s\n' "$1"
  if [[ -n ${2:-} ]]; then printf '         %s\n' "$2"; fi
}
skip() { SKIP=$((SKIP + 1)); printf '  sauté  %s (%s)\n' "$1" "$2"; }

# new_tmp: sets TMP to a fresh directory, removed by finish.
new_tmp() { TMP=$(mktemp -d) || exit 2; TMP_DIRS+=("$TMP"); }

# git_init <dir>: a throwaway repository with its own identity, never the plugin's.
git_init() {
  git -C "$1" init -q -b main
  git -C "$1" config user.name Essai
  git -C "$1" config user.email essai@example.invalid
  git -C "$1" config commit.gpgsign false
}

# ok <label> <command...>: the command exits 0. OUT keeps its output.
ok() {
  local label=$1; shift
  if OUT=$("$@" 2>&1); then pass "$label"; else fail "$label" "exit $? ; ${OUT:0:400}"; fi
}
# ko <label> <command...>: the command exits non-zero. OUT keeps its output.
ko() {
  local label=$1; shift
  if OUT=$("$@" 2>&1); then fail "$label" "attendu un échec, obtenu exit 0 ; ${OUT:0:300}"; else pass "$label"; fi
}
# has <label> <text> <needle> / lacks <label> <text> <needle>
has() { if [[ $2 == *"$3"* ]]; then pass "$1"; else fail "$1" "attendu « $3 » dans : ${2:0:400}"; fi; }
lacks() { if [[ $2 != *"$3"* ]]; then pass "$1"; else fail "$1" "« $3 » ne devait pas paraître dans : ${2:0:400}"; fi; }
# same <label> <actual> <expected>
same() { if [[ $2 == "$3" ]]; then pass "$1"; else fail "$1" "attendu « $3 », obtenu « ${2:0:300} »"; fi; }

# run_hook <script> <stdin> [env assignments...]
# Sets HOOK_STATUS, HOOK_STDOUT and HOOK_STDERR.
run_hook() {
  local script=$1 input=$2 out err
  shift 2
  out=$(mktemp) err=$(mktemp)
  printf '%s' "$input" | env "$@" "$BASH" "$script" >"$out" 2>"$err"
  HOOK_STATUS=$?
  HOOK_STDOUT=$(<"$out") HOOK_STDERR=$(<"$err")
  rm -f "$out" "$err"
}

# expect_status <label> <expected exit code>, after run_hook.
expect_status() {
  if [[ $HOOK_STATUS == "$2" ]]; then pass "$1"
  else fail "$1" "attendu exit $2, obtenu $HOOK_STATUS ; stderr : ${HOOK_STDERR:0:300}"; fi
}
# expect_blocked <label>: exit 2 with a reason on stderr.
expect_blocked() {
  if [[ $HOOK_STATUS == 2 && -n $HOOK_STDERR ]]; then pass "$1"
  else fail "$1" "attendu exit 2 avec une raison, obtenu exit $HOOK_STATUS ; stderr : ${HOOK_STDERR:0:300}"; fi
}
# expect_silent_allow <label>: exit 0, nothing on stdout or stderr.
expect_silent_allow() {
  if [[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT && -z $HOOK_STDERR ]]; then pass "$1"
  else fail "$1" "attendu exit 0 silencieux, obtenu exit $HOOK_STATUS ; stdout : ${HOOK_STDOUT:0:200} ; stderr : ${HOOK_STDERR:0:200}"; fi
}

# tool_input <tool> <tool_input json> [cwd] [event]: a hook input for any tool.
tool_input() {
  jq -nc --arg t "$1" --argjson i "$2" --arg d "${3:-/work/proj}" --arg e "${4:-PreToolUse}" \
    '{session_id: "test", cwd: $d, hook_event_name: $e, permission_mode: "default",
      tool_name: $t, tool_input: $i, tool_use_id: "toolu_test"}'
}
# bash_input <command> [cwd]: PreToolUse input of the Bash tool.
bash_input() { tool_input Bash "$(jq -nc --arg c "$1" '{command: $c}')" "${2:-/work/proj}"; }

# median_ms <runs> <command...>: median wall time of the command, in milliseconds.
median_ms() {
  local runs=$1 i start end
  local -a times=()
  shift
  for ((i = 0; i < runs; i++)); do
    start=${EPOCHREALTIME/[.,]/}
    "$@" >/dev/null 2>&1
    end=${EPOCHREALTIME/[.,]/}
    times+=($(((end - start) / 1000)))
  done
  printf '%s\n' "${times[@]}" | sort -n | sed -n "$(((runs + 1) / 2))p"
}

finish() {
  local dir
  for dir in ${TMP_DIRS[@]+"${TMP_DIRS[@]}"}; do rm -rf "$dir"; done
  printf '%s : %d réussis, %d échoués, %d sautés\n' "$SUITE" "$PASS" "$FAIL" "$SKIP"
  [[ $FAIL == 0 ]]
}
