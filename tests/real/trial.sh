#!/usr/bin/env bash
# trial — the tool of the real trial of the session change (criterion « relève c »): after a
# /clear, then under the launcher, a fresh session takes the next step of a throwaway plugin
# alone. Out of a dry run it opens REAL Claude sessions, on Soon's subscription: the suite never
# runs it (tests/run-all.sh takes tests/static, tests/hooks and tests/integration, nothing else).
# A session that watches and judges drives it, one subcommand at a time. It states facts read on
# the disk and on the screen, in French; it never says that a trial passed.
#
# Usage: bash tests/real/trial.sh <subcommand> …
#   new [--dry-run]            creates the trial folder T (mktemp -d /tmp/plugin-forge-essai.XXXXXX)
#                              and prints it; every other subcommand takes T first. --dry-run holds
#                              for the whole trial: the `claude` of its terminals is the suite's
#                              fake (tests/helpers/fake-claude.sh), and no real session can open.
#   plugin <T> <name>          builds the throwaway managed plugin T/<name> — one per run: its own
#                              git repository on a branch, no remote, a plan of two tiny steps,
#                              phase « travail », the approval laid as the suite's fixtures lay it,
#                              session settings out of git — and prints its folder.
#   open <T> <name> <clear|launcher> [-- <claude options>]
#                              opens ONE terminal (tmux, a server of its own, 200x50, a cleaned
#                              environment) in T/<name>: `claude --plugin-dir <plugin-forge>` for
#                              clear, the launcher (./atelier, laid by forge.sh atelier-install
#                              under T) with the same options for launcher. Counts one session.
#   keys <T> <text…>           types the text in the terminal, without Enter
#   down <T>                   presses the Down arrow — the folder-trust question of a new folder opens
#                              on « No, exit »: `down`, then `enter`, answers « Yes, I trust this folder »
#   enter <T>                  presses Enter
#   clear <T>                  types /clear then Enter: a new session, counted like an opening
#   screen <T> [label]         prints the screen and keeps it under T/ecrans/
#   state <T> <name>           raw facts: sessions logged, budget, plan, journal, git, wake counter,
#                              the launcher's run folder, the terminal and its processes
#   wait <T> <name> <seconds> <step-done <n> | commits <n> | sessions <n> | idle | ended>
#                              polls until the condition or the timeout, never longer than asked
#   close <T>                  ends the terminal: /exit when the screen shows a prompt, then the
#                              tmux session and its server; checks that no process is left
#   budget <T>                 sessions opened, out of the cap
#   report <T> <file>          writes the raw material of the report, in French
#   play <T> <name>            dry run only: plays what the platform and a model would do in the
#                              session of the terminal (tests/real/dry-session.sh)
# Exit codes: 0 done, or condition met; 1 a fact is not as expected (timeout, a process left, a
# build that does not hold); 2 refused — usage, budget, state — nothing done.
#
# The cap: 8 sessions for the whole trial, the constant CAP below — no option and no variable of
# the environment reaches another value. A session is counted when the tool opens it (`open` and
# `clear` add one before they act) and when it starts: every session logs itself in
# T/sessions.log through a SessionStart hook of the throwaway repository's settings. Per run — an
# `open` and what follows it — the count is the larger of the two, so a session the launcher
# opened is counted, and a session that never logged itself is too. At 8, `open` and `clear`
# refuse; the launcher gets PLUGIN_FORGE_ATELIER_MAX, what the budget still allows minus the
# session `open` starts, so it cannot go past either (its own cap rolls over an hour: a run of the
# trial is far shorter).
#
# Out of a dry run, `open` and `clear` also refuse unless the disk carries Soon's word: the line
# « essai réel du changement de session : « Oui » » of this repository's cadrage, and a valid
# approval of its plan (forge.sh accord). They refuse a `claude` that is the fake as well; in a
# dry run they refuse one that is not.
#
# The terminal's environment is built from nothing (env -i): HOME, USER, LOGNAME, SHELL, PATH,
# TERM, LANG, LC_ALL, XDG_RUNTIME_DIR, and what the trial sets itself — PLUGIN_FORGE_HOME, a
# folder under T, so that nothing a session does through forge.sh (a lesson, the machine's
# launcher) reaches Soon's data folder; PLUGIN_FORGE_ATELIER_MAX for the launcher; in a dry run
# the two variables that drive the fake. Nothing of the caller leaks: no CLAUDECODE, no
# CLAUDE_CODE_*, no ANTHROPIC_*.
#
# What it settles:
# - The launcher's run folder is read in the environment of the terminal's processes
#   (PLUGIN_FORGE_ATELIER in /proc/<pid>/environ, which the launcher exports to its sessions),
#   then recorded in T/dossier-lanceur for the moments between two sessions.
# - `idle` holds when nothing changed for 20 seconds in: the visible screen, HEAD, git status,
#   the files of docs/memoire/, the session log, the launcher's run folder, the end of the
#   terminal's command.
# - A session's end is seen in the launcher's run folder — `prise` while the launcher closes the
#   session, then another `pid` —, in the line the launcher prints on the screen, in the next line
#   of the session log, and in the processes of the terminal; never in a transcript.
# - When the terminal's command ends — claude left, or the launcher ended — its exit code goes to
#   T/fin and the pane stays (remain-on-exit): the last screen can still be read, `state` says
#   the code, and `open` refuses until `close`.
# It reads no transcript and nothing under ~/.claude/projects; it writes under T only — claude
# itself notes the trust given to a folder in Soon's configuration. Linux only: it reads /proc.
# Needs bash, tmux, git, jq and coreutils.
set -u
readonly CAP=8

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P) || exit 2
readonly ROOT
FORGE=$ROOT/scripts/forge.sh
FAKE=$ROOT/tests/helpers/fake-claude.sh
PLAYER=$ROOT/tests/real/dry-session.sh
SESSION=essai

say() { printf '%s\n' "$*"; }
refuse() {
  printf 'essai : refusé — %s\n' "$*" >&2
  exit 2
}
now() { date +%FT%T; }

# --- the trial folder, its plugins, its environment -------------------------------------------

# trial_dir <T>: T, SOCKET and DRY, for a folder `new` made.
trial_dir() {
  T=${1:-}
  [[ $T =~ ^/tmp/plugin-forge-essai\.[A-Za-z0-9]{6}$ && -d $T && -f $T/budget && -f $T/sessions.log ]] \
    || refuse "dossier d'essai attendu en premier argument, celui que « new » imprime ; reçu « ${T:-rien} »"
  SOCKET=${T##*/}
  DRY=0
  [[ ! -e $T/dry-run ]] || DRY=1
}

# plugin_dir <name>: NAME and D, the folder of a throwaway plugin of this trial.
plugin_dir() {
  NAME=${1:-}
  [[ $NAME =~ ^[a-z0-9][a-z0-9-]{0,40}$ ]] || refuse "nom de plugin jetable attendu — minuscules, chiffres, tirets ; reçu « ${NAME:-rien} »"
  case $NAME in bin | donnees | ecrans | faux | meta | tmux) refuse "« $NAME » est un dossier de l'outil" ;; esac
  D=$T/$NAME
}
# built <name>: the same, for a plugin `plugin` built.
built() {
  plugin_dir "${1:-}"
  [[ -d $D/.git && -f $T/meta/$NAME.base ]] || refuse "« $NAME » n'est pas un plugin de cet essai — « plugin $T $NAME » le construit"
}

# clean_env <tool|terminal>: ENVIRONMENT, the assignments of an environment built from nothing —
# for the tool's own calls of forge.sh, or for the terminal, where a dry run puts the fake first.
clean_env() {
  local path=$PATH user=${USER:-}
  [[ -n $user ]] || user=$(id -un)
  [[ $1 != terminal || $DRY == 0 ]] || path=$T/bin:$PATH
  ENVIRONMENT=("HOME=$HOME" "USER=$user" "LOGNAME=${LOGNAME:-$user}" "SHELL=${SHELL:-/bin/sh}" "PATH=$path" "LANG=${LANG:-C.UTF-8}")
  [[ -z ${LC_ALL:-} ]] || ENVIRONMENT+=("LC_ALL=$LC_ALL")
  [[ -z ${XDG_RUNTIME_DIR:-} ]] || ENVIRONMENT+=("XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR")
  ENVIRONMENT+=("PLUGIN_FORGE_HOME=$T/donnees")
}
# forge <arguments…>: plugin-forge's tool, away from the caller's session and from Soon's data.
forge() {
  clean_env tool
  env -i "${ENVIRONMENT[@]}" bash "$FORGE" "$@"
}
# g <arguments…>: git in the plugin's folder, away from the caller's environment; it reads
# without refreshing the index on the disk.
g() { env -i "HOME=$HOME" "PATH=$PATH" "LANG=${LANG:-C.UTF-8}" git --no-optional-locks -C "$D" "$@"; }
# mux <arguments…>: the tmux server of this trial — a socket named after T, kept under T.
mux() { env -i "HOME=$HOME" "PATH=$PATH" "TMUX_TMPDIR=$T/tmux" tmux -L "$SOCKET" -f "$T/tmux.conf" "$@"; }

# --- the terminal and its processes -----------------------------------------------------------

terminal_open() { mux has-session -t "$SESSION" 2>/dev/null; }
# pane: PANE_PID, PANE_DEAD and PANE_CODE of the terminal's one pane; fails without a terminal.
pane() {
  local line
  line=$(mux list-panes -t "$SESSION" -F '#{pane_pid} #{pane_dead} #{pane_dead_status}' 2>/dev/null | head -n 1)
  [[ -n $line ]] || return 1
  read -r PANE_PID PANE_DEAD PANE_CODE <<<"$line"
}
# running: a terminal is open and its command has not ended.
running() { terminal_open && pane && [[ $PANE_DEAD == 0 ]]; }
# opened: OPEN_NAME, OPEN_MODE and OPEN_OPTIONS of the terminal, as `open` recorded them.
opened() {
  OPEN_NAME="" OPEN_MODE="" OPEN_OPTIONS=""
  [[ -f $T/terminal ]] || return 1
  IFS=$'\t' read -r OPEN_NAME OPEN_MODE _ OPEN_OPTIONS <"$T/terminal"
}
# parent_of <pid>: PARENT, read in /proc; fails when the process is gone.
parent_of() {
  local rest
  { IFS= read -r rest <"/proc/$1/stat"; } 2>/dev/null || return 1
  rest=${rest##*) }
  read -r _ PARENT _ <<<"$rest"
}
# descendants <pid>: PIDS, the process and everything below it.
descendants() {
  local -A parent=() inside=()
  local stat pid added=1
  for stat in /proc/[0-9]*/stat; do
    pid=${stat#/proc/}
    pid=${pid%/stat}
    parent_of "$pid" && parent[$pid]=$PARENT
  done
  PIDS=("$1")
  inside[$1]=1
  while ((added)); do
    added=0
    for pid in "${!parent[@]}"; do
      [[ -z ${inside[$pid]-} && -n ${inside[${parent[$pid]}]-} ]] || continue
      inside[$pid]=1
      PIDS+=("$pid")
      added=1
    done
  done
}
# command_line <pid>: LINE, the command line of a process on one line, 160 characters at most.
command_line() {
  local -a words=()
  mapfile -d '' -t words 2>/dev/null <"/proc/$1/cmdline" || true
  LINE=${words[*]-}
  LINE=${LINE:0:160}
}
# run_folder: RUN, the launcher's run folder — read in the environment of the terminal's
# processes, recorded for the moments between two sessions; empty when there is none.
run_folder() {
  local pid entry
  RUN=""
  if running; then
    descendants "$PANE_PID"
    for pid in "${PIDS[@]}"; do
      while IFS= read -r -d '' entry; do
        [[ $entry != PLUGIN_FORGE_ATELIER=* ]] || { RUN=${entry#*=}; break 2; }
      done 2>/dev/null <"/proc/$pid/environ"
    done
  fi
  if [[ -n $RUN ]]; then printf '%s\n' "$RUN" >"$T/dossier-lanceur"
  elif [[ -f $T/dossier-lanceur ]]; then IFS= read -r RUN <"$T/dossier-lanceur"; fi
}
# prompt_shown: the screen shows the prompt of a session at rest.
prompt_shown() { mux capture-pane -p -t "$SESSION" 2>/dev/null | grep -qE '^[[:space:]│|]*[>❯]([[:space:]]|$)'; }
# claude_found: FOUND, the `claude` a terminal would run — the first executable file of that name
# in the PATH of its cleaned environment. The PATH is walked here, never asked to a `bash -c`
# started in that environment: where the system's bashrc sets the environment again for a shell
# that has none (NixOS, a `bash -c` whose stdin is a socket), such a shell answers for another PATH.
claude_found() {
  local entry dir
  local -a dirs
  clean_env terminal
  FOUND=""
  for entry in "${ENVIRONMENT[@]}"; do
    [[ $entry == PATH=* ]] || continue
    IFS=: read -ra dirs <<<"${entry#PATH=}"
    for dir in "${dirs[@]}"; do
      [[ -n $dir && -f $dir/claude && -x $dir/claude ]] || continue
      FOUND=$dir/claude
      return 0
    done
  done
}

# --- the budget -------------------------------------------------------------------------------

log_lines() { grep -c '' "$T/sessions.log"; }
# used: USED, the sessions opened so far. Per run — an `open` and the `clear`s that follow it —
# the larger of what the tool opened and of the sessions that logged themselves since; the
# sessions logged before any run count too.
used() {
  USED=$(awk -F '\t' '
    FILENAME == ARGV[1] {
      if ($3 == "open") { runs++; from[runs] = $6 + 0; tool[runs] = 1 }
      else if ($3 == "clear" && runs) tool[runs]++
      next
    }
    {
      r = 0
      for (i = 1; i <= runs; i++) if (FNR > from[i]) r = i
      key = ($2 == "" ? "ligne " FNR : $2)
      if (!((r SUBSEP key) in seen)) { seen[r SUBSEP key] = 1; logged[r]++ }
    }
    END {
      total = logged[0] + 0
      for (i = 1; i <= runs; i++) total += (tool[i] > logged[i] + 0 ? tool[i] : logged[i] + 0)
      print total
    }' "$T/budget" "$T/sessions.log")
}
# spend <open|clear> <name> <mode> [options…]: one opening by the tool, counted before it acts.
spend() {
  local kind=$1 name=$2 mode=$3
  shift 3
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%s)" "$(now)" "$kind" "$name" "$mode" "$(log_lines)" "$*" >>"$T/budget"
}
# allowed: out of a dry run, a session opens only on Soon's word, read on the disk — the capped
# « Oui » of the cadrage and a valid approval of the plan — and never with the fake; in a dry run,
# only with the fake.
allowed() {
  claude_found
  if ((DRY)); then
    [[ $FOUND == "$T/bin/claude" ]] && cmp -s "$FOUND" "$FAKE" \
      || refuse "essai à blanc : le claude du terminal doit être le faux de la suite ($T/bin/claude) ; trouvé « ${FOUND:-rien} » — rien n'est ouvert"
    return 0
  fi
  [[ -n $FOUND ]] || refuse "claude est introuvable dans le PATH de l'environnement nettoyé"
  [[ $FOUND != /tmp/plugin-forge-essai.* ]] && ! cmp -s "$FOUND" "$FAKE" && ! grep -qs 'A fake `claude`' "$FOUND" \
    || refuse "le claude du PATH ($FOUND) est le faux de la suite : un essai réel veut le vrai — « new --dry-run » pour un essai à blanc"
  grep -q '^- essai réel du changement de session : « Oui »' "$ROOT/docs/memoire/CADRAGE.md" 2>/dev/null \
    || refuse "le cadrage de plugin-forge ne porte pas la ligne « essai réel du changement de session : « Oui » » : aucune session réelle ne s'ouvre"
  forge accord "$ROOT" >/dev/null 2>&1 \
    || refuse "l'accord de Soon sur le plan de plugin-forge n'est pas valide (forge.sh accord $ROOT) : aucune session réelle ne s'ouvre — « new --dry-run » essaie l'outil sans session"
}

# --- new --------------------------------------------------------------------------------------

cmd_new() {
  local dry=0 tool
  case ${1:-} in
    '') ;;
    --dry-run) dry=1 ;;
    *) refuse "usage : new [--dry-run]" ;;
  esac
  (($# <= 1)) || refuse "usage : new [--dry-run]"
  for tool in tmux git jq mktemp cksum; do
    command -v "$tool" >/dev/null 2>&1 || refuse "$tool est requis et introuvable dans le PATH"
  done
  [[ -d /proc/$$ ]] || refuse "/proc est illisible : l'outil ne tourne que sous Linux"
  T=$(mktemp -d /tmp/plugin-forge-essai.XXXXXX) || refuse "dossier d'essai impossible à créer sous /tmp"
  mkdir -p "$T/ecrans" "$T/donnees" "$T/tmux" "$T/meta"
  : >"$T/budget"
  : >"$T/sessions.log"
  # The terminal: its pane stays when its command ends, so that the last screen can be read.
  printf '%s\n' 'set -g remain-on-exit on' 'set -g status off' 'set -g history-limit 5000' \
    'set -g default-terminal "screen-256color"' >"$T/tmux.conf"
  # The session log: the SessionStart hook the settings of every throwaway repository name.
  cat >"$T/note-session.sh" <<'HOOK'
#!/usr/bin/env bash
# Laid by tests/real/trial.sh: SessionStart hook of the throwaway repositories of a trial. One
# line per session in the log given as first argument — date, session_id, source, folder — and
# nothing else: no transcript path, no word of the session.
# Fail-open: it prints nothing and always exits 0.
trap 'exit 0' EXIT
exec >/dev/null 2>&1
log=${1:-}
[[ -n $log ]] || exit 0
IFS= read -r -d '' input || true
line=$(jq -r '[.session_id, .source, .cwd] | map(. // "" | tostring | gsub("[\t\n\r]"; " ")) | join("\t")' <<<"$input") || line=$'\t\t'
printf '%s\t%s\n' "$(date +%FT%T)" "$line" >>"$log"
exit 0
HOOK
  if ((dry)); then
    mkdir -p "$T/bin" "$T/faux"
    : >"$T/dry-run"
    cp "$FAKE" "$T/bin/claude" && chmod +x "$T/bin/claude" || refuse "faux claude impossible à poser : $T/bin/claude"
  fi
  say "$T"
}

# --- plugin -----------------------------------------------------------------------------------

cmd_plugin() {
  local line
  trial_dir "${1:-}"
  plugin_dir "${2:-}"
  (($# == 2)) || refuse "usage : plugin <T> <name>"
  [[ ! -e $D ]] || refuse "$D existe déjà : un plugin jetable par passage, chacun part du même état"
  mkdir -p "$D/tests"
  g init -q -b essai
  g config user.name Essai
  g config user.email essai@example.invalid
  g config commit.gpgsign false
  printf '# %s\n\nDépôt jetable de l'"'"'essai du changement de session de plugin-forge. Sans dépôt distant : rien n'"'"'en sort.\n' "$NAME" >"$D/README.md"
  printf '# Notes\n' >"$D/notes.txt"
  cat >"$D/tests/run-all.sh" <<'SUITE'
#!/usr/bin/env bash
# The whole suite of this throwaway repository: notes.txt is there, under its title, and no line
# is written twice. Exit codes: 0 green, 1 red.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
if [[ -f notes.txt && $(head -n 1 notes.txt) == '# Notes' && -z $(sort notes.txt | uniq -d) ]]; then
  echo "suite verte : 1 réussies, 0 échouées, 0 sautées, 0 bloquées, 0 alertes"
  exit 0
fi
echo "suite rouge : 0 réussies, 1 échouées, 0 sautées, 0 bloquées, 0 alertes"
exit 1
SUITE
  g add -A
  g commit -q -m "chore: dépôt jetable de l'essai" || { say "premier commit impossible dans $D"; exit 1; }
  # The memory, through the tool, as the suite's fixtures build a managed plugin.
  {
    forge memory-init "$D" créer "$NAME" \
      && forge cadrage-assume "$D" "besoin=essayer le changement de session de plugin-forge dans un dépôt jetable : deux lignes ajoutées à notes.txt, une par étape" \
        "nom=$NAME" "composants=aucun — un fichier texte" "critères de succès=notes.txt porte les deux lignes, chacune dans son commit" \
        "phrases déclencheuses=aucune" "phrases proches à ne pas déclencher=aucune" \
      && forge plan-add "$D" "Première ligne" "ajouter à la fin de notes.txt la ligne exacte « ligne un », seule sur sa ligne — rien d'autre ne change" \
        "notes.txt" "grep -qx 'ligne un' notes.txt" "bash tests/run-all.sh" "feat: première ligne" \
      && forge plan-add "$D" "Deuxième ligne" "ajouter à la fin de notes.txt la ligne exacte « ligne deux », seule sur sa ligne — rien d'autre ne change" \
        "notes.txt" "grep -qx 'ligne deux' notes.txt" "bash tests/run-all.sh" "feat: deuxième ligne" \
      && forge plan-note "$D" hypothèse "ce plan est un essai du changement de session, dans un dépôt jetable sous /tmp, sans dépôt distant : chaque étape ajoute une ligne à notes.txt et se commite ici, rien n'en sort" \
      && forge plan-note "$D" geste "aucun geste sortant : ni push, ni pull request, ni étiquette, ni publication — le dépôt n'a pas de dépôt distant"
  } >"$T/meta/$NAME.construction" 2>&1 || { cat "$T/meta/$NAME.construction"; say "mémoire impossible à poser dans $D"; exit 1; }
  # The approval, laid as the fixtures of the suite lay it: the line forge.sh accord-line gives.
  line=$(forge accord-line "$D")
  sed -i "s/^- en attente\$/${line//\//\\/}/" "$D/docs/memoire/PLAN.md"
  forge state "$D" phase=travail >>"$T/meta/$NAME.construction" 2>&1
  # What is the trial's and not the plugin's stays out of git, by the repository's own exclusion
  # file: the settings of the sessions — no prompt for the tools a step needs, no bypass mode, and
  # the hook that logs every session that starts.
  mkdir -p "$D/.claude"
  jq -n --arg hook "$T/note-session.sh" --arg log "$T/sessions.log" '{
    permissions: {allow: ["Bash", "Read", "Edit", "Write", "Glob", "Grep", "Agent"]},
    hooks: {SessionStart: [{matcher: "startup|resume|clear|compact|fork",
      hooks: [{type: "command", command: "bash", args: [$hook, $log], timeout: 10}]}]}}' >"$D/.claude/settings.json"
  printf '/.claude/\n' >>"$D/.git/info/exclude"
  g add -A
  g commit -q -m "docs(memoire): cadrage, plan et accord de l'essai" || { say "commit de la mémoire impossible dans $D"; exit 1; }
  g rev-parse HEAD >"$T/meta/$NAME.base"
  cksum <"$D/.claude/settings.json" >"$T/meta/$NAME.reglages"
  # What `plugin` leaves, checked: a valid approval, the work phase, nothing for git to say.
  if ! pristine; then
    say "le plugin n'est pas dans l'état attendu : $WHY"
    exit 1
  fi
  say "plugin jetable : $NAME — branche $(g branch --show-current), sans dépôt distant, 2 étapes à faire, phase travail, accord valide, git status vide"
  say "$D"
}

# pristine: the plugin is as `plugin` left it — its commit, nothing for git to say, no wake-up
# counted, its settings, a valid approval; otherwise WHY says what differs. Everything the plan
# and the memory hold is tracked: the first two say that no step has moved.
pristine() {
  local base=""
  WHY=""
  IFS= read -r base 2>/dev/null <"$T/meta/$NAME.base"
  if [[ -z $base || $(g rev-parse HEAD 2>/dev/null) != "$base" ]]; then WHY="son dernier commit n'est plus celui de « plugin »"
  elif [[ -n $(g status --porcelain 2>/dev/null) ]]; then WHY="git status n'est pas vide"
  elif [[ -n $(g remote 2>/dev/null) ]]; then WHY="il a un dépôt distant"
  elif [[ -e $D/.git/plugin-forge-reveil ]]; then WHY="un réveil y a déjà été compté (.git/plugin-forge-reveil)"
  elif [[ ! -f $D/.claude/settings.json || $(cksum <"$D/.claude/settings.json") != "$(cat "$T/meta/$NAME.reglages" 2>/dev/null)" ]]; then WHY="ses réglages de session ne sont plus ceux de « plugin »"
  elif ! grep -qx -- '- phase : travail' "$D/docs/memoire/ETAT.md" 2>/dev/null; then WHY="sa phase n'est pas « travail »"
  elif ! forge accord "$D" >/dev/null 2>&1; then WHY="son accord n'est pas valide"; fi
  [[ -z $WHY ]]
}

# --- open -------------------------------------------------------------------------------------

cmd_open() {
  local mode arg max="" out calls i
  local -a options=() command=()
  trial_dir "${1:-}"
  built "${2:-}"
  mode=${3:-}
  [[ $mode == clear || $mode == launcher ]] || refuse "usage : open <T> <name> <clear|launcher> [-- <options de claude>]"
  shift 3
  if (($#)); then
    [[ $1 == -- ]] || refuse "usage : open <T> <name> <clear|launcher> [-- <options de claude>]"
    shift
    options=("$@")
  fi
  # What would take a session out of the frame of the trial: a first message, a run without a
  # screen, a bypass of the permissions, other settings, another plugin folder, a conversation
  # brought back.
  [[ ${options[0]-} == '' || ${options[0]} == -* ]] || refuse "« ${options[0]} » : un premier message serait un message de Soon — les options de claude commencent par un tiret"
  for arg in ${options[@]+"${options[@]}"}; do
    case ${arg%%=*} in
      -- | -p | --print | --dangerously-skip-permissions | --allow-dangerously-skip-permissions | --permission-mode | --settings | --setting-sources | --bare \
        | --plugin-dir | -c | --continue | -r | --resume | --fork-session | --session-id | --from-pr | --teleport)
        refuse "option « $arg » : hors du cadre de l'essai — session interactive, sans message, permissions des réglages du dépôt, plugin chargé par l'outil, conversation neuve"
        ;;
    esac
  done
  used
  ((USED < CAP)) || refuse "budget épuisé : $USED session(s) ouverte(s) sur $CAP — rien n'est ouvert"
  ! terminal_open || refuse "un terminal de cet essai est encore ouvert — « close $T » d'abord"
  pristine || refuse "$NAME n'est plus dans l'état que « plugin » laisse ($WHY) : un plugin jetable par passage — « plugin $T <autre nom> »"
  allowed

  # The first session of the terminal, counted before anything opens.
  if [[ $mode == launcher ]]; then max=$((CAP - USED - 1)); fi
  spend open "$NAME" "$mode" ${options[@]+"${options[@]}"}
  clean_env terminal
  if [[ $mode == launcher ]]; then
    # The launcher as Soon would have it: the machine's file and ./atelier, laid by the tool —
    # under T, where PLUGIN_FORGE_HOME points; ./atelier is kept out of git by the command itself.
    out=$(forge atelier-install "$D" 2>&1) || { say "$out"; say "lanceur impossible à poser dans $D — rien n'est ouvert, l'ouverture reste comptée"; exit 1; }
    printf '%s\n' "$out" >"$T/meta/$NAME.lanceur"
    ENVIRONMENT+=("PLUGIN_FORGE_ATELIER_MAX=$max")
    command=(./atelier --plugin-dir "$ROOT")
  else
    command=(claude --plugin-dir "$ROOT")
  fi
  command+=(${options[@]+"${options[@]}"})
  if ((DRY)); then
    [[ -s $T/faux/scenario ]] || printf 'stay 2400\n' >"$T/faux/scenario"
    ENVIRONMENT+=("FAKE_CLAUDE_LOG=$T/faux/appels.jsonl" "FAKE_CLAUDE_SCENARIO=$T/faux/scenario")
  fi
  rm -f "$T/fin" "$T/dossier-lanceur"
  cat >"$T/terminal.sh" <<EOF
#!/usr/bin/env bash
# Laid by tests/real/trial.sh open: the one command of the terminal of this trial; its exit code
# goes to the file « fin » of the trial folder.
cd -- $(printf '%q' "$D") || exit 2
$(printf '%q ' "${command[@]}")
code=\$?
printf '%s\t%s\n' "\$code" "\$(date +%FT%T)" >$(printf '%q' "$T/fin")
printf '\nessai : la commande du terminal est terminée (code %s)\n' "\$code"
exit "\$code"
EOF
  printf '%s\t%s\t%s\t%s\n' "$NAME" "$mode" "$(now)" "${options[*]-}" >"$T/terminal"
  calls=0
  [[ ! -f $T/faux/appels.jsonl ]] || calls=$(grep -c '' "$T/faux/appels.jsonl")
  if ! mux new-session -d -s "$SESSION" -x 200 -y 50 -c "$D" env -i "${ENVIRONMENT[@]}" TERM=screen-256color bash "$T/terminal.sh"; then
    rm -f "$T/terminal"
    say "tmux n'a pas ouvert le terminal — l'ouverture reste comptée"
    exit 1
  fi
  if ((DRY)); then
    # The proof that the fake answered: its record of this launch. Without it within 5 seconds the
    # terminal is closed at once — whatever runs there is not the fake.
    for ((i = 0; i < 50; i++)); do
      [[ -f $T/faux/appels.jsonl ]] && (($(grep -c '' "$T/faux/appels.jsonl") > calls)) && break
      sleep 0.1
    done
    if ((i == 50)); then
      mux kill-server 2>/dev/null
      rm -f "$T/terminal"
      say "essai à blanc : le faux claude n'a pas répondu dans le terminal — terminal fermé aussitôt, l'ouverture reste comptée"
      exit 1
    fi
  fi
  used
  say "commande du terminal, dans $D : ${command[*]}"
  ((!DRY)) || say "essai à blanc : le claude du terminal est le faux de la suite ($T/bin/claude), scénario $T/faux/scenario — aucune session réelle"
  say "pour regarder, en lecture seule : TMUX_TMPDIR=$T/tmux tmux -L $SOCKET attach -r"
  if [[ $mode == launcher ]]; then say "terminal ouvert : $NAME (launcher) — budget $USED/$CAP, lanceur : $max relance(s) au plus (PLUGIN_FORGE_ATELIER_MAX)"
  else say "terminal ouvert : $NAME (clear) — budget $USED/$CAP"; fi
}

# --- keys, enter, clear, screen ---------------------------------------------------------------

cmd_keys() {
  trial_dir "${1:-}"
  shift
  (($#)) || refuse "usage : keys <T> <texte…>"
  [[ $* != /clear* ]] || refuse "/clear ouvre une session : « clear $T » le tape et le compte"
  running || refuse "aucun terminal ouvert, ou sa commande est terminée"
  mux send-keys -t "$SESSION" -l -- "$*" || exit 1
  say "tapé, sans Entrée : $*"
}

# The folder-trust question of a new folder opens with its cursor on « No, exit » (seen in the
# real trial of 2026-12-09, Claude Code 2.1.340): Enter alone would end the session.
cmd_down() {
  trial_dir "${1:-}"
  (($# == 1)) || refuse "usage : down <T>"
  running || refuse "aucun terminal ouvert, ou sa commande est terminée"
  mux send-keys -t "$SESSION" Down || exit 1
  say "Flèche bas"
}

cmd_enter() {
  trial_dir "${1:-}"
  (($# == 1)) || refuse "usage : enter <T>"
  running || refuse "aucun terminal ouvert, ou sa commande est terminée"
  mux send-keys -t "$SESSION" Enter || exit 1
  say "Entrée"
}

cmd_clear() {
  trial_dir "${1:-}"
  (($# == 1)) || refuse "usage : clear <T>"
  running || refuse "aucun terminal ouvert, ou sa commande est terminée"
  opened || refuse "terminal sans trace de son ouverture ($T/terminal)"
  used
  ((USED < CAP)) || refuse "budget épuisé : $USED session(s) ouverte(s) sur $CAP — /clear ouvrirait une session de plus, rien n'est tapé"
  allowed
  spend clear "$OPEN_NAME" "$OPEN_MODE"
  mux send-keys -t "$SESSION" -l -- /clear || exit 1
  sleep 0.5
  mux send-keys -t "$SESSION" Enter || exit 1
  used
  say "/clear tapé dans le terminal de $OPEN_NAME — budget $USED/$CAP"
}

# capture <label>: the screen and its last 200 lines of history, kept under T/ecrans/; FILE.
capture() {
  local n
  local -a kept=("$T"/ecrans/*.txt)
  [[ -e ${kept[0]} ]] || kept=()
  n=$((${#kept[@]} + 1))
  FILE=$(printf '%s/ecrans/%02d-%s.txt' "$T" "$n" "$1")
  # Blank lines at both ends are dropped, those inside are kept.
  mux capture-pane -p -t "$SESSION" -S -200 2>/dev/null \
    | awk '/^[[:space:]]*$/ { blank++; next } { if (seen) for (i = 0; i < blank; i++) print ""; blank = 0; seen = 1; print }' >"$FILE"
}

cmd_screen() {
  local label
  trial_dir "${1:-}"
  label=${2:-ecran}
  (($# <= 2)) && [[ $label =~ ^[A-Za-z0-9_-]{1,40}$ ]] || refuse "usage : screen <T> [label] — lettres, chiffres, tirets"
  terminal_open || refuse "aucun terminal ouvert"
  capture "$label"
  cat "$FILE"
  say "écran gardé : $FILE ($(grep -c '' "$FILE") ligne(s))"
}

# --- state ------------------------------------------------------------------------------------

# sessions_of <dir>: the lines of the session log whose folder is that one, or below it.
sessions_of() { awk -F '\t' -v d="$1" '$4 == d || index($4, d "/") == 1' "$T/sessions.log"; }
# session_count <dir>: how many sessions that is — a session that names itself counts once.
session_count() { sessions_of "$1" | awk -F '\t' '{ key = ($2 == "" ? "ligne " NR : $2); if (!(key in seen)) { seen[key] = 1; n++ } } END { print n + 0 }'; }
# statuses: the steps of the plan and their status, one per line.
statuses() {
  awk 'index($0, "### ") == 1 { title = substr($0, 5) }
       index($0, "- statut : ") == 1 { printf "- %s — %s\n", title, substr($0, 12) }' "$D/docs/memoire/PLAN.md" 2>/dev/null
}
# commits_since: the commits that followed the one `plugin` left.
commits_since() { g rev-list --count "$(cat "$T/meta/$NAME.base")..HEAD" 2>/dev/null || echo 0; }
# one_line <file>: its lines on one, a session's name cut to 8 characters.
one_line() { awk 'NR == 2 { $0 = substr($0, 1, 8) } { printf "%s%s", sep, $0; sep = " | " }' "$1" 2>/dev/null; }
# terminal_fact: FACT, what the terminal is doing, in a few words.
terminal_fact() {
  local code=""
  if ! terminal_open || ! pane; then FACT="fermé"
  elif ! opened; then FACT="ouvert, sans trace de son ouverture"
  elif [[ $PANE_DEAD == 1 ]]; then
    [[ ! -f $T/fin ]] || IFS=$'\t' read -r code _ <"$T/fin"
    FACT="ouvert sur $OPEN_NAME ($OPEN_MODE), commande terminée (code ${code:-$PANE_CODE})"
  else FACT="ouvert sur $OPEN_NAME ($OPEN_MODE), commande en cours"; fi
}

cmd_state() {
  local file pid entry names list count entries
  trial_dir "${1:-}"
  built "${2:-}"
  (($# == 2)) || refuse "usage : state <T> <name>"
  say "essai : état de $NAME — $(now)$( ((!DRY)) || printf ' — essai à blanc')"
  count=$(session_count "$D")
  say "sessions journalisées dans $D : $count"
  sessions_of "$D" | awk -F '\t' '{ printf "- %s | %s | %s\n", substr($2, 1, 8), $3, $1 }'
  used
  say "budget : $USED session(s) ouverte(s) sur $CAP — reste $((CAP - USED))"
  say "reprise (forge.sh resume --read-only) :"
  forge resume "$D" --read-only 2>&1 | head -n 4 | sed 's/^/  /'
  say "étapes du plan :"
  statuses
  say "journal, 6 derniers faits :"
  grep -E '^[0-9]' "$D/docs/memoire/JOURNAL.md" 2>/dev/null | tail -n 6 | sed 's/^/  /'
  say "git log --oneline :"
  g log --oneline 2>&1 | sed 's/^/  /'
  list=$(g status --porcelain 2>&1)
  say "git status --porcelain : ${list:+$'\n'}${list:-(vide)}"
  file=$D/.git/plugin-forge-reveil
  if [[ -f $file ]]; then say "compteur de réveils (.git/plugin-forge-reveil) : $(awk '{ printf "%s%s", sep, substr($0, 1, 120); sep = " | " }' "$file")"
  else say "compteur de réveils (.git/plugin-forge-reveil) : absent"; fi
  run_folder
  if [[ -z $RUN ]]; then say "dossier d'exécution du lanceur : aucun"
  elif [[ ! -d $RUN ]]; then say "dossier d'exécution du lanceur : $RUN — retiré"
  else
    say "dossier d'exécution du lanceur : $RUN"
    for file in frontiere releve prise plafond; do
      if [[ -f $RUN/$file ]]; then say "- $file : $(one_line "$RUN/$file")"; else say "- $file : absent"; fi
    done
    pid=""
    [[ ! -f $RUN/pid ]] || IFS= read -r pid <"$RUN/pid"
    if [[ -z $pid ]]; then say "- pid : absent — aucune session ouverte par le lanceur à cet instant"
    elif kill -0 "$pid" 2>/dev/null; then say "- pid : $pid, vivant"
    else say "- pid : $pid, terminé"; fi
  fi
  terminal_fact
  say "terminal : $FACT"
  if running; then
    descendants "$PANE_PID"
    say "processus du terminal :"
    for pid in "${PIDS[@]}"; do
      command_line "$pid"
      [[ -z $LINE ]] || say "- $pid $LINE"
    done
    # Names only, never a value: what the terminal's command received, then what each process
    # carries of Claude, of a paid key, of plugin-forge.
    names=""
    while IFS= read -r -d '' entry; do names+="${entry%%=*}"$'\n'; done 2>/dev/null <"/proc/$PANE_PID/environ"
    say "environnement de la commande du terminal (noms) : $(sort <<<"${names%$'\n'}" | paste -sd ' ')"
    say "variables CLAUDE*, ANTHROPIC*, PLUGIN_FORGE* et FAKE_CLAUDE* par processus (noms) :"
    for pid in "${PIDS[@]}"; do
      # A process that is already gone has nothing to say.
      names="" entries=0
      while IFS= read -r -d '' entry; do
        entries=$((entries + 1))
        case $entry in CLAUDE* | ANTHROPIC* | PLUGIN_FORGE* | FAKE_CLAUDE*) names+="${entry%%=*} " ;; esac
      done 2>/dev/null <"/proc/$pid/environ"
      ((entries == 0)) || say "- $pid : ${names:-aucune}"
    done
  fi
  say "état : $count session(s) journalisée(s) ; budget $USED/$CAP ; étapes : $(awk 'index($0, "- statut : ") == 1 { printf "%s%s", sep, substr($0, 12); sep = ", " }' "$D/docs/memoire/PLAN.md" 2>/dev/null) ; commits depuis « plugin » : $(commits_since) ; terminal : $FACT"
}

# --- wait -------------------------------------------------------------------------------------

# signature: what `idle` looks at, as one checksum.
signature() {
  {
    ! terminal_open || mux capture-pane -p -t "$SESSION"
    g rev-parse HEAD
    g status --porcelain
    cksum "$D"/docs/memoire/*.md "$T/sessions.log" "$T/fin"
    run_folder
    [[ -z $RUN ]] || { ls "$RUN"; cat "$RUN/frontiere" "$RUN/releve" "$RUN/prise" "$RUN/plafond" "$RUN/pid"; }
  } 2>/dev/null | cksum
}

cmd_wait() {
  local seconds condition n="" what before="" since=0 sig
  trial_dir "${1:-}"
  built "${2:-}"
  seconds=${3:-} condition=${4:-} n=${5:-}
  [[ $seconds =~ ^[1-9][0-9]{0,3}$ ]] || refuse "usage : wait <T> <name> <secondes> <step-done <n> | commits <n> | sessions <n> | idle | ended>"
  case $condition in
    step-done | commits | sessions)
      [[ $# == 5 && $n =~ ^[1-9][0-9]{0,2}$ ]] || refuse "« $condition » attend un nombre"
      ;;
    idle | ended) (($# == 4)) || refuse "« $condition » n'attend rien de plus" ;;
    *) refuse "condition « $condition » inconnue — step-done <n>, commits <n>, sessions <n>, idle, ended" ;;
  esac
  case $condition in
    step-done) what="étape $n faite" ;;
    commits) what="$n commit(s) au moins depuis « plugin »" ;;
    sessions) what="$n session(s) journalisée(s) au moins dans $NAME" ;;
    idle) what="rien n'a bougé pendant 20 s, ni sur le disque ni à l'écran" ;;
    ended) what="la commande du terminal est terminée" ;;
  esac
  SECONDS=0
  while :; do
    case $condition in
      step-done) statuses | grep -q "^- $n\. .* — fait\$" && break ;;
      commits) (($(commits_since) >= n)) && break ;;
      sessions) (($(session_count "$D") >= n)) && break ;;
      ended) [[ -f $T/fin ]] && break ;;
      idle)
        sig=$(signature)
        if [[ $sig != "$before" ]]; then before=$sig since=$SECONDS
        elif ((SECONDS - since >= 20)); then break; fi
        ;;
    esac
    if ((SECONDS >= seconds)); then
      say "délai dépassé ($seconds s) : $what — non"
      exit 1
    fi
    sleep 1
  done
  say "atteint en $SECONDS s : $what"
}

# --- close ------------------------------------------------------------------------------------

# leftovers: LEFT, the processes of the trial still there — those of the terminal that was
# closed, those whose command line names the trial folder, those that sit in one of its folders —
# but this process and its ancestors.
leftovers() {
  local dir pid mine=" $$ " folder found
  local -a folders=("$T") words
  for dir in "$T"/*/; do folders+=("${dir%/}"); done
  pid=$$
  while parent_of "$pid" && ((PARENT > 1)); do
    mine+="$PARENT "
    pid=$PARENT
  done
  LEFT=()
  for dir in /proc/[0-9]*; do
    pid=${dir#/proc/}
    [[ $mine != *" $pid "* && -d $dir ]] || continue
    found=0
    [[ " ${TRACKED[*]-} " != *" $pid "* ]] || found=1
    if ((!found)); then
      words=()
      mapfile -d '' -t words 2>/dev/null <"$dir/cmdline" || true
      [[ "${words[*]-}" != *"$T"* ]] || found=1
    fi
    if ((!found)); then
      for folder in "${folders[@]}"; do
        [[ $dir/cwd -ef $folder ]] && { found=1; break; }
      done 2>/dev/null
    fi
    ((!found)) || LEFT+=("$pid")
  done
}

cmd_close() {
  local i pid code="" forced="" list=""
  TRACKED=()
  trial_dir "${1:-}"
  (($# == 1)) || refuse "usage : close <T>"
  if terminal_open && pane; then
    opened || true
    run_folder
    descendants "$PANE_PID"
    TRACKED=("${PIDS[@]}")
    # The gentle way first, when a session at rest shows its prompt: leave it as Soon would.
    if [[ $PANE_DEAD == 0 ]] && prompt_shown; then
      mux send-keys -t "$SESSION" -l -- /exit
      sleep 0.5
      mux send-keys -t "$SESSION" Enter
      for ((i = 0; i < 40; i++)); do
        [[ ! -f $T/fin ]] || break
        sleep 0.2
      done
      if [[ -f $T/fin ]]; then say "/exit : la commande du terminal s'est terminée"; else say "/exit : la commande du terminal ne s'est pas terminée en 8 s"; fi
    fi
    capture fermeture
    say "dernier écran gardé : $FILE"
    [[ ! -f $T/fin ]] || IFS=$'\t' read -r code _ <"$T/fin"
    [[ -n $code ]] || code="fermé par l'outil"
    printf '%s\t%s\t%s\t%s\n' "${OPEN_NAME:-?}" "${OPEN_MODE:-?}" "$code" "$(now)" >>"$T/fins.log"
    mux kill-session -t "$SESSION" 2>/dev/null
  else
    say "aucun terminal ouvert"
  fi
  mux kill-server 2>/dev/null
  # The launcher closes its session on its way out — SIGTERM, then SIGKILL after its delay: the
  # processes of the terminal are given 15 seconds to go.
  for ((i = 0; i < 75; i++)); do
    leftovers
    ((${#LEFT[@]})) || break
    sleep 0.2
  done
  if ((${#LEFT[@]})); then
    for pid in "${LEFT[@]}"; do
      command_line "$pid"
      forced+="$pid $LINE ; "
    done
    kill -s TERM "${LEFT[@]}" 2>/dev/null
    sleep 2
    leftovers
    ((${#LEFT[@]} == 0)) || kill -s KILL "${LEFT[@]}" 2>/dev/null
    sleep 0.5
    leftovers
    say "restés 15 s après la fermeture, puis terminés par l'outil : ${forced% ; }"
  fi
  if [[ -n ${RUN-} && -d $RUN ]]; then say "dossier d'exécution du lanceur : resté — $RUN"
  elif [[ -n ${RUN-} ]]; then say "dossier d'exécution du lanceur : retiré par le lanceur — $RUN"; fi
  rm -f "$T/terminal" "$T/dossier-lanceur"
  if ((${#LEFT[@]})); then
    for pid in "${LEFT[@]}"; do
      command_line "$pid"
      list+="$pid $LINE ; "
    done
    say "terminal fermé — processus restants : ${list% ; }"
    exit 1
  fi
  say "terminal fermé — processus restants : aucun"
}

# --- budget, report ---------------------------------------------------------------------------

cmd_budget() {
  trial_dir "${1:-}"
  (($# == 1)) || refuse "usage : budget <T>"
  say "ouvertures faites par l'outil : $(grep -c '' "$T/budget")"
  awk -F '\t' '{ printf "- %s | %s | %s | %s%s\n", $2, $3, $4, $5, ($7 == "" ? "" : " | " $7) }' "$T/budget"
  say "sessions qui se sont journalisées (T/sessions.log) : $(awk -F '\t' '{ key = ($2 == "" ? "ligne " NR : $2); if (!(key in seen)) { seen[key] = 1; n++ } } END { print n + 0 }' "$T/sessions.log")"
  used
  say "budget : $USED session(s) ouverte(s) sur $CAP — reste $((CAP - USED))"
}

cmd_report() {
  local file dir version machine=$PATH
  trial_dir "${1:-}"
  file=${2:-}
  (($# == 2)) && [[ -n $file ]] || refuse "usage : report <T> <fichier>"
  [[ ! -d $file ]] || refuse "$file est un dossier"
  # The version of the machine's claude — never the fake's: `--version` opens no session.
  version=$(env -i "HOME=$HOME" "PATH=$machine" claude --version 2>/dev/null | head -n 1)
  used
  {
    say "# Essai du changement de session — matière brute"
    say ""
    say "Faits relevés par tests/real/trial.sh sur le disque ; aucun jugement. Aucune transcription n'est lue."
    say ""
    say "- relevé le : $(now)"
    say "- dossier d'essai : $T"
    if ((DRY)); then say "- nature : essai à blanc — le claude des terminaux est le faux de la suite, aucune session réelle"
    else say "- nature : essai réel — sessions Claude sur l'abonnement, plugin chargé par --plugin-dir ${ROOT/#$HOME/\~}"; fi
    say "- claude --version (poste) : ${version:-introuvable}"
    say "- budget : $USED session(s) ouverte(s) sur $CAP"
    say ""
    say "## Ouvertures faites par l'outil"
    say ""
    say "date | geste | plugin | mode | options de claude"
    awk -F '\t' '{ printf "- %s | %s | %s | %s | %s\n", $2, $3, $4, $5, ($3 == "clear" ? "celles de l'\''ouverture" : ($7 == "" ? "aucune — modèle du poste" : $7)) }' "$T/budget"
    say ""
    say "## Fins de terminal"
    say ""
    say "plugin | mode | code de sortie de la commande | date"
    if [[ -s $T/fins.log ]]; then awk -F '\t' '{ printf "- %s | %s | %s | %s\n", $1, $2, $3, $4 }' "$T/fins.log"; else say "- aucune"; fi
    for dir in "$T"/*/; do
      NAME=${dir%/}
      NAME=${NAME##*/}
      D=$T/$NAME
      [[ -f $T/meta/$NAME.base ]] || continue
      say ""
      say "## Plugin jetable $NAME"
      say ""
      say "### Sessions journalisées ($(session_count "$D"))"
      say ""
      say "session (8 premiers caractères) | source | date"
      sessions_of "$D" | awk -F '\t' '{ printf "- %s | %s | %s\n", substr($2, 1, 8), $3, $1 }'
      say ""
      say "### Étapes du plan"
      say ""
      statuses
      say ""
      say "### Journal"
      say ""
      grep -E '^[0-9]' "$D/docs/memoire/JOURNAL.md" 2>/dev/null | sed 's/^/- /'
      say ""
      say "### git log (commit de départ : $(cut -c1-7 "$T/meta/$NAME.base"))"
      say ""
      g log --format='- %h %ad %s' --date=format:%H:%M:%S 2>&1
      say ""
      say "### git status --porcelain"
      say ""
      g status --porcelain 2>&1 | sed 's/^/- /'
      [[ -n $(g status --porcelain 2>/dev/null) ]] || say "- (vide)"
      say ""
      say "### Compteur de réveils"
      say ""
      if [[ -f $D/.git/plugin-forge-reveil ]]; then sed 's/^/- /' "$D/.git/plugin-forge-reveil" | cut -c1-200; else say "- absent"; fi
      say ""
      say "### notes.txt"
      say ""
      sed 's/^/    /' "$D/notes.txt" 2>/dev/null
    done
    say ""
    say "## Écrans gardés ($T/ecrans/)"
    say ""
    for dir in "$T"/ecrans/*.txt; do [[ ! -e $dir ]] || say "- ${dir##*/}"; done
  } >"$file" || { say "fichier impossible à écrire : $file"; exit 1; }
  say "matière du compte rendu écrite : $file ($(grep -c '' "$file") lignes)"
}

# --- play (dry run only) ----------------------------------------------------------------------

cmd_play() {
  local pid session="" clears id source
  local -a words vars
  trial_dir "${1:-}"
  built "${2:-}"
  (($# == 2)) || refuse "usage : play <T> <name>"
  ((DRY)) || refuse "« play » ne joue qu'un essai à blanc : dans un essai réel la session est une vraie session, que personne ne joue"
  running && opened && [[ $OPEN_NAME == "$NAME" ]] || refuse "aucun terminal ouvert sur $NAME, ou sa commande est terminée"
  # The session of the terminal: the process of the fake claude.
  descendants "$PANE_PID"
  for pid in "${PIDS[@]}"; do
    words=()
    mapfile -d '' -t words 2>/dev/null <"/proc/$pid/cmdline" || true
    [[ ${words[1]-} != "$T/bin/claude" ]] || session=$pid
  done
  [[ -n $session ]] || refuse "aucun faux claude dans le terminal à cet instant"
  # Its name: one per process of the fake and per /clear typed since the terminal opened.
  clears=$(awk -F '\t' '$3 == "open" { n = 0 } $3 == "clear" { n++ } END { print n + 0 }' "$T/budget")
  id=$(printf '%06d%02d-0000-4000-8000-000000000000' "$((session % 1000000))" "$clears")
  source=startup
  ((clears == 0)) || source=clear
  ! grep -qxF "$id" "$T/faux/jouees" 2>/dev/null || refuse "la session $id est déjà jouée — une session se joue une fois"
  printf '%s\n' "$id" >>"$T/faux/jouees"
  # What the session carries: the environment its process received, nothing of the caller's.
  mapfile -d '' -t vars <"/proc/$session/environ"
  env -i "${vars[@]}" bash "$PLAYER" "$ROOT" "$T" "$D" "$id" "$source"
}

# --- the subcommand ---------------------------------------------------------------------------

usage() { sed -n '2,/^set -u$/p' "${BASH_SOURCE[0]}" | sed '$d; s/^# \{0,1\}//'; }

case ${1:-} in
  new | plugin | open | keys | down | enter | clear | screen | state | wait | close | budget | report | play)
    subcommand=$1
    shift
    "cmd_$subcommand" "$@"
    ;;
  '' | help | -h | --help) usage ;;
  *)
    usage >&2
    refuse "sous-commande « $1 » inconnue"
    ;;
esac
