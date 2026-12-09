#!/usr/bin/env bash
# atelier — plugin-forge's launcher. Soon starts it from a terminal, in the folder where claude is
# to open, in place of `claude`: its arguments are claude's, passed as they are. It opens claude
# there and changes session in Soon's place. Nothing inside a session can empty its context: the
# launcher goes round from outside — at a step boundary it closes the session and opens a fresh
# one, which the wake-up hook of the installed plugin puts to work.
# It is self-contained: bash and the basic tools (mktemp, mkfifo, sleep, mv, rm, stty), nothing
# sourced, nothing of the plugin needed at run time. `forge.sh atelier-install` lays a copy of this file on
# the machine, byte for byte; its version is its content.
#
# What it gives its sessions:
# - a run folder of its own, in PLUGIN_FORGE_ATELIER — made by mktemp -d under
#   ${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}, removed when the launcher ends, whatever ends it. The
#   hooks of the plugin read and write there: `forge.sh step done` notes the boundary a session
#   reached (`frontiere`), the Stop hook lays the mark (`releve` — three lines: the plugin's
#   folder, the session, the next step). The launcher keeps its own files there: `pid`, the
#   process of the session; `prise`, a mark it acted on; `plafond`, a mark it took without acting;
#   `vie`, a named pipe it alone holds open for writing — its end is how the watcher knows that
#   the launcher is gone.
# - an environment without ANTHROPIC_API_KEY and ANTHROPIC_AUTH_TOKEN: a session of the launcher
#   stays on the subscription — with a key every session would be billed per use, without a word.
#   It says so once when one was set, and never shows a value. PLUGIN_FORGE_RELAY goes out too:
#   a session of the launcher is not a session of the relay.
#
# claude runs in the true foreground, as if Soon had typed it: a child of this script in its
# process group, its three descriptors the terminal's, its signal dispositions the default ones.
# The watcher runs behind it, away from the terminal: it looks for the mark. What bash itself
# would say of a session that a signal ended goes nowhere: the launcher speaks French or not at all.
# - At the mark, the watcher takes it — it is acted on once —, sends SIGTERM to the session, and
#   SIGKILL after a delay if it is still there. The launcher then opens a fresh session in the
#   folder the mark names — when it is gone, where the session before was — with the same
#   arguments minus what would bring a conversation or a first message back: -c/--continue,
#   --fork-session, -r/--resume, --session-id, --from-pr, --teleport and their `=value` forms,
#   every word that follows one of them up to the next option, the words that lead the arguments,
#   and everything from « -- » on. A message placed after the value of another option cannot be
#   told from that value: it is replayed.
# - Without a mark, the session ends because Soon left it: the launcher ends with claude's code.
# - At most PLUGIN_FORGE_ATELIER_MAX reopenings per rolling hour (12): beyond, the mark is taken
#   and the session left open; the launcher says why when that session ends. A fresh session that
#   ends at once — under 3 seconds, a code other than 0 — stops the launcher. Nothing is lost
#   either way: the state is on the disk.
# - An interrupt typed in the terminal reaches the session and the launcher alike: it is the
#   session's, the launcher goes on. SIGTERM and SIGHUP end the launcher, which closes the session
#   on its way out; a launcher that is killed outright leaves that to the watcher.
#
# It refuses, exit code 2, nothing launched: from inside Claude (CLAUDECODE or
# CLAUDE_CODE_SESSION_ID); for a non-interactive run (-p, --print); without claude in the PATH.
# Everything it says is French, short, on stderr, and nothing while a session owns the screen:
# before the first one, right before a reopening, after the last one.
# The environment it reads: PLUGIN_FORGE_ATELIER_MAX; PLUGIN_FORGE_ATELIER_POLL, the seconds
# between two looks at the mark (1); PLUGIN_FORGE_ATELIER_GRACE, the seconds between SIGTERM and
# SIGKILL (10).
# Exit codes: claude's own; 2 for a refusal; 143 or 129 when SIGTERM or SIGHUP ended it.
set -u

say() { printf 'atelier : %s\n' "$*" >&2; }
refuse() {
  printf 'atelier : refusé — %s\n' "$*" >&2
  exit 2
}

# 1. The refusals: nothing is launched, nothing is created.
[[ -z ${CLAUDECODE:-} && -z ${CLAUDE_CODE_SESSION_ID:-} ]] \
  || refuse "lancé depuis l'intérieur de Claude : atelier se lance depuis un terminal, à la place de claude, jamais depuis une session"
for arg in "$@"; do
  [[ $arg != -- ]] || break
  [[ $arg != -p && $arg != --print ]] \
    || refuse "option « $arg » : une session du lanceur est interactive — une session sans écran se lance avec claude, sans le lanceur"
done
command -v claude >/dev/null 2>&1 || refuse "claude est introuvable dans le PATH"

# 2. What the environment sets: a value out of form leaves the default.
max=${PLUGIN_FORGE_ATELIER_MAX:-12}
[[ $max =~ ^[0-9]{1,4}$ ]] || max=12
max=$((10#$max))
poll=${PLUGIN_FORGE_ATELIER_POLL:-1}
[[ $poll =~ ^[0-9]{1,3}([.][0-9]{1,3})?$ && $poll =~ [1-9] ]] || poll=1
grace=${PLUGIN_FORGE_ATELIER_GRACE:-10}
[[ $grace =~ ^[0-9]{1,3}([.][0-9]{1,3})?$ ]] || grace=10
# The delay before SIGKILL, in tenths of a second.
tenths=${grace#*.}
[[ $grace == *.* ]] || tenths=0
grace_tenths=$((10#${grace%%.*} * 10 + 10#${tenths:0:1}))

# 3. The run folder, private to this run.
run=""
for parent in "${XDG_RUNTIME_DIR:-}" "${TMPDIR:-}" /tmp; do
  [[ -n $parent && -d $parent && -w $parent ]] || continue
  run=$(mktemp -d "$parent/plugin-forge-atelier.XXXXXX" 2>/dev/null) && break
  run=""
done
[[ -n $run && -d $run ]] || refuse "dossier d'exécution impossible à créer sous \${XDG_RUNTIME_DIR:-\${TMPDIR:-/tmp}}"
# The life line: a named pipe the launcher alone keeps open for writing, as long as it lives.
# What it reads at its end tells the watcher that the launcher is gone, however it went.
if ! mkfifo "$run/vie" 2>/dev/null || ! { exec {life}<>"$run/vie"; } 2>/dev/null; then
  rm -rf "$run"
  refuse "dossier d'exécution impossible à préparer : $run"
fi
# The launcher's own stderr, kept aside for its sessions (see the session, below).
exec {screen}>&2

# close_session: SIGTERM to the session whose process the run folder names, SIGKILL after the
# delay if it is still there. The run folder names a process only while its session is open.
close_session() {
  local pid="" waited=0
  [[ ! -f $run/pid ]] || IFS= read -r pid <"$run/pid"
  [[ $pid =~ ^[1-9][0-9]*$ ]] && kill -0 "$pid" 2>/dev/null || return 0
  kill -s TERM "$pid" 2>/dev/null
  while kill -0 "$pid" 2>/dev/null; do
    if ((waited >= grace_tenths)); then
      kill -s KILL "$pid" 2>/dev/null
      return 0
    fi
    sleep 0.1
    waited=$((waited + 1))
  done
}

watcher=""
# end_run: the launcher ends — the session with it if one is still open, then the watcher, and
# the run folder.
end_run() {
  close_session
  [[ -z $watcher ]] || kill -s USR1 "$watcher" 2>/dev/null
  rm -rf "$run"
}
# SIGTERM and SIGHUP keep their default disposition, and end the launcher: a handler of its own
# would be held back by bash until claude ends, whereas bash runs this EXIT trap at once when
# such a signal ends it — a session open, the launcher waiting for it, included. A launcher that
# is killed outright runs nothing: the watcher, which outlives it and reads the end of the life
# line, then does the same.
trap end_run EXIT
# An interrupt is the session's. A handler, not an ignore: a child starts with the default
# disposition, and a signal this script was started with ignored stays as it was.
trap ':' INT QUIT

# 4. The environment of the sessions.
removed=""
[[ -z ${ANTHROPIC_API_KEY:-} ]] || removed="ANTHROPIC_API_KEY"
[[ -z ${ANTHROPIC_AUTH_TOKEN:-} ]] || removed+="${removed:+ et }ANTHROPIC_AUTH_TOKEN"
unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN PLUGIN_FORGE_RELAY
export PLUGIN_FORGE_ATELIER="$run"
subscription="de l'environnement des sessions — une session du lanceur reste sur l'abonnement : avec une clé, chacune serait facturée à l'usage"
case $removed in
  '') ;;
  *' et '*) say "$removed retirées $subscription" ;;
  *) say "$removed retirée $subscription" ;;
esac

# reopened_lately: the launcher reopened a session `max` times or more within the last hour.
times=()
reopened_lately() {
  local at count=0
  for at in ${times[@]+"${times[@]}"}; do
    ((SECONDS - at >= 3600)) || count=$((count + 1))
  done
  ((count >= max))
}

# watch: behind a session, away from the terminal. It outlives what the terminal sends to every
# process — an interrupt, a hang-up — and SIGTERM: it is the one that cleans up when the launcher
# is gone. The launcher stops it with SIGUSR1 when the session has ended.
# Between two looks at the mark it reads the life line, where nothing is ever written: the read
# times out while the launcher lives, and ends at once when it is gone.
watch() {
  local word status
  trap '' INT QUIT TERM HUP
  trap 'exit 0' USR1
  # Its own end of the life line, for reading only: the launcher stays the one that writes.
  { exec {tick}<"$run/vie" {life}>&-; } 2>/dev/null || exit 0
  while :; do
    if [[ -f $run/releve ]]; then
      if reopened_lately; then mv -f "$run/releve" "$run/plafond" 2>/dev/null
      elif mv -f "$run/releve" "$run/prise" 2>/dev/null; then
        close_session
        exit 0
      fi
    fi
    read -r -t "$poll" -u "$tick" word
    status=$?
    # Beyond 128: the wait is over, nothing was read. 1: the end of the line — the launcher is gone.
    if ((status == 1)); then
      close_session
      rm -rf "$run"
      exit 0
    fi
  done
}

# fresh_arguments: `args`, minus what would bring a conversation or a first message back.
args=("$@")
fresh_arguments() {
  local arg leading=1 dropping=0
  local -a kept=()
  for arg in ${args[@]+"${args[@]}"}; do
    [[ $arg != -- ]] || break
    if [[ $arg != -* ]]; then
      ((leading || dropping)) || kept+=("$arg")
      continue
    fi
    case ${arg%%=*} in
      -c | --continue | --fork-session | -r | --resume | --session-id | --from-pr | --teleport) dropping=1 ;;
      *)
        leading=0 dropping=0
        kept+=("$arg")
        ;;
    esac
  done
  args=(${kept[@]+"${kept[@]}"})
}

# 5. One session after the other.
dir=$PWD
reopened=0
terminal=""
[[ ! -t 0 ]] || terminal=$(stty -g 2>/dev/null)
while :; do
  rm -f "$run/releve" "$run/prise" "$run/plafond" "$run/pid"
  watch </dev/null >/dev/null 2>&1 {screen}>&- &
  watcher=$!
  began=$SECONDS
  # The session: a child in the foreground, which names its process, then becomes claude — on the
  # launcher's own stderr, without the life line. Around it the launcher's stderr is closed: bash
  # reports there, in its own words, a child that a signal ended.
  {
    (
      exec 2>&"$screen" {screen}>&- {life}>&-
      printf '%s\n' "$BASHPID" >"$run/pid"
      cd -- "$dir" 2>/dev/null
      exec claude ${args[@]+"${args[@]}"}
    )
  } 2>/dev/null
  code=$?
  rm -f "$run/pid"
  kill -s USR1 "$watcher" 2>/dev/null
  wait "$watcher" 2>/dev/null
  watcher=""
  [[ -f $run/prise ]] || break
  # The mark was acted on: a fresh session, in the folder it names when that folder is there.
  target=""
  IFS= read -r target <"$run/prise"
  [[ $target != /* || ! -d $target ]] || dir=$target
  fresh_arguments
  times+=("$SECONDS")
  reopened=1
  # A session closed from outside may leave the terminal as it had set it.
  [[ -z $terminal ]] || stty "$terminal" 2>/dev/null
  say "frontière d'étape — session fermée, session neuve dans $dir"
done

if [[ -f $run/plafond ]]; then
  say "plafond de $max relances par heure atteint : la session n'a pas été remplacée à la frontière d'étape — rien n'est perdu, l'état est sur le disque ; relancer atelier, ou taper /clear dans une session, reprend le travail"
elif ((reopened && code != 0 && SECONDS - began < 3)); then
  say "la session neuve s'est fermée aussitôt (code $code) : le lanceur s'arrête — rien n'est perdu, l'état est sur le disque ; relancer atelier, ou ouvrir claude et taper /clear, reprend le travail"
fi
exit "$code"
