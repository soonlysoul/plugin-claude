#!/usr/bin/env bash
# The launcher, scripts/atelier.sh, and what lays it on the machine, forge.sh atelier-install
# (criterion « relève b »). The launcher opens `claude` in Soon's terminal and changes session in
# Soon's place: at the mark of the Stop hook it closes the session and opens a fresh one in the
# folder of the plugin; without a mark, leaving Claude ends the launcher.
# No session is opened here: a fake `claude` (tests/helpers/fake-claude.sh), first in PATH for the
# whole suite, plays each session from a scenario — it lays the mark itself, standing for the Stop
# hook — and records what it received. The real binary is never run.
# - The refusals, nothing launched: from inside Claude, a non-interactive run, no claude.
# - One session: the arguments as they are, the run folder given in PLUGIN_FORGE_ATELIER and
#   removed at the end, the exit code of claude.
# - The change of session: at the mark, once, in the folder the mark names, with the options
#   replayed minus what would bring a conversation or a first message back; SIGKILL after the
#   delay; the paid keys taken out, said once; the cap; the stop when a fresh session ends at once.
# - The signals: SIGTERM and SIGHUP close the session and end the launcher, an interrupt does not;
#   a launcher that is killed outright leaves no session and no run folder behind either.
# - The true foreground, under a pseudo-terminal — when `script` (util-linux) is there.
# - forge.sh atelier-install: the machine's file, the ./atelier of a managed repository, kept out
#   of git; the line of forge.sh inventory.
# Everything lives under a temporary directory: the run folders, the data folder, the plugins.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/plugin.sh"
SUITE="lanceur atelier"
isolate
# The tool prints resolved paths: the suite compares with resolved ones.
base=$(cd "$TMP" && pwd -P)
root=$(cd "$PLUGIN_ROOT" && pwd -P)
LAUNCHER=$PLUGIN_ROOT/scripts/atelier.sh

# The fake claude, first in PATH from here to the end: no call below can reach the real one.
REAL_PATH=$PATH
bin=$base/bin
from=$base/depart
plugin=$base/plugin-vise
mkdir -p "$bin" "$from" "$plugin" "$base/run"
cp "$PLUGIN_ROOT/tests/helpers/fake-claude.sh" "$bin/claude"
chmod +x "$bin/claude"
export PATH="$bin:$PATH"
export FAKE_CLAUDE_LOG="$base/appels.jsonl" FAKE_CLAUDE_SCENARIO="$base/scenario"
# What the launcher reads of its environment, for the whole suite: its run folders go under the
# temporary directory, it looks for the mark ten times a second, and it waits 0.4 second between
# SIGTERM and SIGKILL.
export XDG_RUNTIME_DIR="$base/run" PLUGIN_FORGE_ATELIER_POLL=0.1 PLUGIN_FORGE_ATELIER_GRACE=0.4
unset TMPDIR PLUGIN_FORGE_ATELIER_MAX

# play <line...>: the scenario of the sessions to come, one line per launch; the log starts empty.
play() {
  rm -f "$FAKE_CLAUDE_LOG" "$FAKE_CLAUDE_LOG.events"
  printf '%s\n' "$@" >"$FAKE_CLAUDE_SCENARIO"
}
# calls: how many sessions were opened since play.
calls() { if [[ -s $FAKE_CLAUDE_LOG ]]; then grep -c '' "$FAKE_CLAUDE_LOG"; else echo 0; fi; }
# call <k> <jq filter>: read in the record of the k-th session.
call() { sed -n "${1}p" "$FAKE_CLAUDE_LOG" | jq -rc "$2"; }
# events: what happened to the sessions, « <launch> <word> », on one line.
events() { [[ ! -f $FAKE_CLAUDE_LOG.events ]] || paste -sd ';' "$FAKE_CLAUDE_LOG.events"; }
happened() { grep -qxF -- "$1" "$FAKE_CLAUDE_LOG.events" 2>/dev/null; }
# launch [VAR=value...] -- [arguments...]: the launcher, from $from, to its end: RC, OUT (its
# stdout) and ERR (its stderr).
launch() {
  local -a vars=()
  while (($#)) && [[ $1 != -- ]]; do
    vars+=("$1")
    shift
  done
  shift
  (cd "$from" && exec env ${vars[@]+"${vars[@]}"} "$BASH" "$LAUNCHER" "$@") >"$base/stdout" 2>"$base/stderr" </dev/null
  RC=$?
  OUT=$(<"$base/stdout") ERR=$(<"$base/stderr")
}
# The suite itself may run with SIGINT and SIGQUIT ignored — a bash that is not interactive ignores
# them in what it leaves behind it, and a bash cannot take back a signal it was started with
# ignored. Where the launcher's signals are tried, they are first set back to their default, as in
# Soon's terminal — by env (coreutils 8.31), when it can.
DEFAULTS=()
! env --default-signal=INT true 2>/dev/null || DEFAULTS=(env --default-signal=INT,QUIT,TERM,HUP)
# start [arguments...]: the launcher, from $from, left running behind the test: LP is its process.
start() {
  (cd "$from" && exec ${DEFAULTS[@]+"${DEFAULTS[@]}"} "$BASH" "$LAUNCHER" "$@") >"$base/stdout" 2>"$base/stderr" </dev/null &
  LP=$!
}
# within <tenths> <command...>: the command succeeds before that many tenths of a second.
within() {
  local i
  for ((i = 0; i < $1; i++)); do
    "${@:2}" && return 0
    sleep 0.1
  done
  "${@:2}"
}
gone() { ! kill -0 "$1" 2>/dev/null; }
absent() { [[ ! -e $1 ]]; }
# no_run_folder <label>: nothing of a run is left where the launcher makes its run folders.
no_run_folder() { same "$1" "$(ls -A "$base/run")" ""; }
# lines <text> <needle>: how many lines of the text carry the needle.
lines() { grep -cF -- "$2" <<<"$1"; }

echo "-- le lanceur"
if [[ ! -f $LAUNCHER ]]; then
  fail "scripts/atelier.sh existe" "absent — la suite s'arrête là : rien à lancer"
  finish
  exit 1
fi
pass "scripts/atelier.sh existe"
# Nothing below runs unless the fake answers to the name: a real session is never opened here.
if [[ $(command -v claude) != "$bin/claude" ]]; then
  fail "le claude du PATH est le faux" "trouvé « $(command -v claude) » — la suite s'arrête là : aucune session ne doit partir"
  finish
  exit 1
fi
pass "le claude du PATH est le faux"
same "première ligne : #!/usr/bin/env bash" "$(head -n 1 "$LAUNCHER")" "#!/usr/bin/env bash"
ok "bash -n" bash -n "$LAUNCHER"
grep -qE '^set -u$' "$LAUNCHER" && pass "set -u" || fail "set -u"
! grep -qE '^[[:space:]]*set -[a-z]*e' "$LAUNCHER" && pass "pas de set -e" || fail "pas de set -e"
# Self-contained: it sources nothing and, outside its comments, names neither the tool nor a file
# of the plugin, and never looks for where it is itself.
same "il ne source rien" "$(grep -nE '^[[:space:]]*(\.|source)[[:space:]]' "$LAUNCHER")" ""
same "hors de ses commentaires, il ne nomme ni l'outil ni un fichier du plugin, et ne cherche pas où il est" \
  "$(grep -vE '^[[:space:]]*#' "$LAUNCHER" | grep -nE 'forge\.sh|BASH_SOURCE|CLAUDE_PLUGIN_ROOT|FORGE_ROOT|scripts/|hooks/')" ""

echo "-- refus : rien n'est lancé"
play "exit 0"
launch CLAUDECODE=1 -- --model essai
same "depuis l'intérieur de Claude (CLAUDECODE) : sortie 2" "$RC" "2"
has "… le refus est dit, en français, sur stderr" "$ERR" "refusé"
has "… il nomme Claude" "$ERR" "depuis l'intérieur de Claude"
same "… rien sur stdout" "$OUT" ""
launch CLAUDE_CODE_SESSION_ID=session-d-essai -- --model essai
same "depuis une commande d'une session (CLAUDE_CODE_SESSION_ID) : sortie 2" "$RC" "2"
has "… le refus le dit" "$ERR" "depuis l'intérieur de Claude"
for option in -p --print; do
  launch -- --model essai "$option" "un message"
  same "option $option : sortie 2" "$RC" "2"
  has "option $option : une session du lanceur est interactive" "$ERR" "interactive"
  has "option $option : le refus la nomme" "$ERR" "« $option »"
done
# After « -- » everything is a message: « -p » there is a word of it, not an option.
launch -- --model essai -- -p
same "« -p » après « -- » est un mot du message : la session part" "$RC $(calls)" "0 1"
play "exit 0"
# No claude in PATH: every tool of the machine but claude, as links in one directory.
farm=$base/sans-claude
mkdir -p "$farm"
IFS=: read -ra dirs <<<"$REAL_PATH"
for dir in "${dirs[@]}"; do
  [[ $dir == /* && -d $dir ]] && ln -s "$dir"/* "$farm/" 2>/dev/null
done
rm -f "$farm/claude"
if [[ -z $(PATH="$farm" "$BASH" -c 'command -v claude') ]]; then
  pass "le PATH sans claude n'en porte aucun"
  launch "PATH=$farm" -- --model essai
  same "claude introuvable : sortie 2" "$RC" "2"
  has "claude introuvable : le refus le dit" "$ERR" "claude est introuvable dans le PATH"
else
  fail "le PATH sans claude n'en porte aucun" "il en reste un : le refus « claude introuvable » n'est pas essayé"
fi
same "aucun refus n'a ouvert de session" "$(calls)" "0"
no_run_folder "aucun refus n'a laissé de dossier d'exécution"

echo "-- une session, sans marque : quitter Claude arrête le lanceur"
play "exit 0"
launch -- "un message de départ" --model essai --resume abc123 --permission-mode acceptEdits
same "claude sort 0 : le lanceur sort 0" "$RC" "0"
same "une seule session" "$(calls)" "1"
same "ses arguments passent tels quels, message et reprise compris" "$(call 1 .args)" \
  '["un message de départ","--model","essai","--resume","abc123","--permission-mode","acceptEdits"]'
same "elle s'ouvre dans le dossier d'où le lanceur est parti" "$(call 1 .cwd)" "$from"
same "le lanceur ne dit rien : ni sur stdout ni sur stderr" "$OUT|$ERR" "|"
folder=$(call 1 .env.PLUGIN_FORGE_ATELIER)
[[ $folder == "$base/run/"?* ]] && pass "PLUGIN_FORGE_ATELIER : un dossier sous \${XDG_RUNTIME_DIR}" || fail "PLUGIN_FORGE_ATELIER : un dossier sous \${XDG_RUNTIME_DIR}" "« $folder »"
same "… qui existait quand la session s'est ouverte" "$(call 1 .run_folder)" "true"
absent "$folder" && pass "… retiré à la fin" || fail "… retiré à la fin" "$folder"
no_run_folder "… et rien d'autre n'est resté"
play "exit 7"
launch -- --model essai
same "claude sort 7 : le lanceur sort 7" "$RC" "7"
same "… une seule session, et rien n'est dit" "$(calls)|$OUT|$ERR" "1||"
# Without XDG_RUNTIME_DIR the run folder goes under TMPDIR.
mkdir -p "$base/tmpdir"
play "exit 0"
launch -u XDG_RUNTIME_DIR "TMPDIR=$base/tmpdir" -- --model essai
[[ $(call 1 .env.PLUGIN_FORGE_ATELIER) == "$base/tmpdir/"?* ]] && pass "sans XDG_RUNTIME_DIR : le dossier d'exécution va sous TMPDIR" \
  || fail "sans XDG_RUNTIME_DIR : le dossier d'exécution va sous TMPDIR" "« $(call 1 .env.PLUGIN_FORGE_ATELIER) »"
same "… retiré lui aussi" "$(ls -A "$base/tmpdir")" ""

echo "-- à la marque : la session est fermée, une neuve s'ouvre dans le dossier du plugin"
play "mark $plugin" "exit 0"
launch -- "un message de départ" --model essai -c --continue --fork-session -r abc123 --plugin-dir /un/plugin --resume --verbose \
  --resume=def456 --session-id 0000 --session-id=1111 --from-pr 12 --from-pr=13 --teleport --permission-mode acceptEdits
same "deux sessions" "$(calls)" "2"
same "le lanceur finit avec le code de la dernière" "$RC" "0"
same "la première reçoit tout, tel quel" "$(call 1 .args)" \
  '["un message de départ","--model","essai","-c","--continue","--fork-session","-r","abc123","--plugin-dir","/un/plugin","--resume","--verbose","--resume=def456","--session-id","0000","--session-id=1111","--from-pr","12","--from-pr=13","--teleport","--permission-mode","acceptEdits"]'
same "la première s'ouvre dans le dossier de départ" "$(call 1 .cwd)" "$from"
same "la neuve s'ouvre dans le dossier que la marque nomme" "$(call 2 .cwd)" "$plugin"
same "la neuve reçoit les mêmes options, sans reprise d'une conversation ni message de départ" "$(call 2 .args)" \
  '["--model","essai","--plugin-dir","/un/plugin","--verbose","--permission-mode","acceptEdits"]'
lacks "la première a été fermée : elle n'a pas attendu sa fin" "$(events)" "1 unclosed"
same "les deux sessions portent le même dossier d'exécution" "$(call 2 .env.PLUGIN_FORGE_ATELIER)" "$(call 1 .env.PLUGIN_FORGE_ATELIER)"
same "… qui existait à l'ouverture de chacune" "$(call 1 .run_folder) $(call 2 .run_folder)" "true true"
no_run_folder "… retiré à la fin"
same "avant de rouvrir, une ligne sur stderr, une seule" "$(grep -c '' <<<"$ERR")" "1"
has "… en français, qui nomme le dossier" "$ERR" "session neuve dans $plugin"
same "… rien sur stdout" "$OUT" ""
# A message after « -- », or right after an option that is not replayed, is not replayed either.
play "mark $plugin" "exit 0"
launch -- --model essai -c "la suite" --verbose -- "un message" "en deux mots"
same "un message après « -- » ou après une option retirée n'est pas rejoué" "$(call 2 .args)" '["--model","essai","--verbose"]'
play "mark $plugin" "exit 0"
launch --
same "sans argument : la neuve n'en reçoit aucun" "$(calls) $(call 2 .args)" "2 []"
# The folder the mark names is gone: the fresh session opens where the one before was.
play "mark $base/dossier-disparu" "exit 0"
launch -- --model essai
same "dossier de la marque disparu : la neuve s'ouvre dans le dossier précédent" "$(calls) $(call 2 .cwd)" "2 $from"
play "mark $plugin" "mark $base/dossier-disparu" "exit 0"
launch -- --model essai
same "… le précédent étant celui de la session fermée" "$(calls) $(call 3 .cwd)" "3 $plugin"
# The mark is acted on once: the fresh session stays open, nothing closes it.
play "mark $plugin" "stay 12"
launch -- --model essai
same "la marque sert une fois : la session neuve n'est pas fermée" "$(calls) $(events)" "2 1 ready;2 ready;2 left"
same "… et le lanceur finit avec elle" "$RC" "0"

echo "-- SIGKILL après le délai, quand SIGTERM ne ferme pas"
play "mark-stubborn $plugin" "exit 0"
launch -- --model essai
same "la session qui ignore SIGTERM est fermée quand même, et la neuve s'ouvre" "$(calls)" "2"
has "… SIGTERM d'abord" "$(events)" "1 term"
lacks "… elle n'a pas attendu sa fin" "$(events)" "1 unclosed"
same "… la neuve dans le dossier du plugin" "$(call 2 .cwd)" "$plugin"
no_run_folder "… dossier d'exécution retiré"

echo "-- les clés payantes sont retirées de l'environnement des sessions"
play "mark $plugin" "exit 0"
launch ANTHROPIC_API_KEY=cle-du-poste ANTHROPIC_AUTH_TOKEN=jeton-du-poste PLUGIN_FORGE_RELAY=1 -- --model essai
same "deux sessions" "$(calls)" "2"
for k in 1 2; do
  same "session $k : ni ANTHROPIC_API_KEY, ni ANTHROPIC_AUTH_TOKEN, ni PLUGIN_FORGE_RELAY" \
    "$(call "$k" '[.env.ANTHROPIC_API_KEY, .env.ANTHROPIC_AUTH_TOKEN, .env.PLUGIN_FORGE_RELAY] | map(. // "absente") | join(" ")')" "absente absente absente"
done
same "le lanceur le dit une fois, pour les deux sessions" "$(lines "$ERR" ANTHROPIC)" "1"
has "… il nomme ANTHROPIC_API_KEY" "$ERR" "ANTHROPIC_API_KEY"
has "… et ANTHROPIC_AUTH_TOKEN" "$ERR" "ANTHROPIC_AUTH_TOKEN"
has "… et dit pourquoi : l'abonnement" "$ERR" "abonnement"
lacks "… sans jamais montrer la clé" "$ERR" "cle-du-poste"
lacks "… ni le jeton" "$ERR" "jeton-du-poste"
play "exit 0"
launch ANTHROPIC_API_KEY=cle-du-poste -- --model essai
has "une seule clé posée : elle seule est nommée" "$ERR" "ANTHROPIC_API_KEY"
lacks "… pas l'autre" "$ERR" "ANTHROPIC_AUTH_TOKEN"
same "… et la session ne la reçoit pas" "$(call 1 '.env.ANTHROPIC_API_KEY // "absente"')" "absente"
play "exit 0"
launch -- --model essai
lacks "sans clé posée : rien n'est dit" "$ERR" "ANTHROPIC"

echo "-- plafond de relances"
play "mark $plugin" "mark $plugin" "mark-stay $plugin"
launch PLUGIN_FORGE_ATELIER_MAX=2 -- --model essai
same "plafond de 2 : deux relances, pas une de plus" "$(calls)" "3"
has "… la marque de trop est prise, et la session laissée ouverte" "$(events)" "3 stayed"
same "… le lanceur finit avec le code de la session" "$RC" "0"
has "… et dit pourquoi, quand elle finit" "$(tail -n 1 <<<"$ERR")" "plafond de 2 relances par heure"
has "… rien n'est perdu : l'état est sur le disque" "$(tail -n 1 <<<"$ERR")" "sur le disque"
no_run_folder "… dossier d'exécution retiré"
play "mark-stay $plugin"
launch PLUGIN_FORGE_ATELIER_MAX=0 -- --model essai
same "plafond de 0 : aucune relance" "$(calls) $(events)" "1 1 ready;1 stayed"
# Twelve by default, and for a value that is not a number.
scenario=()
for ((k = 0; k < 12; k++)); do scenario+=("mark $plugin"); done
play "${scenario[@]}" "mark-stay $plugin"
launch PLUGIN_FORGE_ATELIER_MAX=beaucoup -- --model essai
same "par défaut : douze relances par heure" "$(calls)" "13"
has "… la treizième session est laissée ouverte" "$(events)" "13 stayed"
has "… et le lanceur le dit" "$ERR" "plafond de 12 relances par heure"

echo "-- la session neuve se ferme aussitôt : le lanceur s'arrête"
play "mark $plugin" "exit 3" "exit 0"
launch -- --model essai
same "pas de troisième session" "$(calls)" "2"
same "le lanceur sort avec le code de la session" "$RC" "3"
has "il dit que rien n'est perdu" "$(tail -n 1 <<<"$ERR")" "rien n'est perdu"
has "… l'état est sur le disque" "$(tail -n 1 <<<"$ERR")" "sur le disque"
# A first session that ends at once is Soon's own: nothing is said (seen above, with code 7).

echo "-- les signaux reçus par le lanceur"
for signal in TERM HUP; do
  play "wait"
  start --model essai
  if within 100 happened "1 ready"; then
    pass "SIG$signal : la session est ouverte"
    session=$(call 1 .pid) folder=$(call 1 .env.PLUGIN_FORGE_ATELIER)
    kill -s "$signal" "$LP"
    # What bash says of a process that a signal ended is not the launcher's word.
    { wait "$LP"; } 2>/dev/null
    code=$?
    [[ $signal == TERM ]] && want=143 || want=129
    same "SIG$signal : le lanceur finit, code $want" "$code" "$want"
    within 50 gone "$session" && pass "SIG$signal : la session est fermée" || fail "SIG$signal : la session est fermée" "le processus $session vit encore"
    within 50 absent "$folder" && pass "SIG$signal : le dossier d'exécution est retiré" || fail "SIG$signal : le dossier d'exécution est retiré" "$folder"
    lacks "SIG$signal : la session n'a pas attendu sa fin" "$(events)" "1 unclosed"
    same "SIG$signal : aucune session neuve" "$(calls)" "1"
  else
    fail "SIG$signal : la session est ouverte" "$(<"$base/stderr")"
    kill "$LP" 2>/dev/null
    wait "$LP" 2>/dev/null
  fi
done
# A launcher that is killed outright runs nothing of its own: the watcher, which outlives it,
# closes the session and removes the run folder.
play "wait"
start --model essai
if within 100 happened "1 ready"; then
  session=$(call 1 .pid) folder=$(call 1 .env.PLUGIN_FORGE_ATELIER)
  kill -s KILL "$LP"
  { wait "$LP"; } 2>/dev/null
  within 50 gone "$session" && pass "SIGKILL : la session est fermée quand même" || fail "SIGKILL : la session est fermée quand même" "le processus $session vit encore"
  within 50 absent "$folder" && pass "SIGKILL : le dossier d'exécution est retiré quand même" || fail "SIGKILL : le dossier d'exécution est retiré quand même" "$folder"
  lacks "SIGKILL : la session n'a pas attendu sa fin" "$(events)" "1 unclosed"
else
  fail "SIGKILL : la session est ouverte" "$(<"$base/stderr")"
  kill "$LP" 2>/dev/null
  { wait "$LP"; } 2>/dev/null
fi
# An interrupt is the session's: the launcher that receives one goes on, and ends with the session.
play "wait"
start --model essai
if within 100 happened "1 ready"; then
  session=$(call 1 .pid)
  kill -s INT "$LP"
  sleep 0.4
  if kill -0 "$LP" 2>/dev/null && kill -0 "$session" 2>/dev/null; then pass "SIGINT : le lanceur continue, la session aussi"
  else fail "SIGINT : le lanceur continue, la session aussi"; fi
  kill -s TERM "$session"
  { wait "$LP"; } 2>/dev/null
  same "… et le lanceur finit avec le code de la session, fermée sans marque" "$?" "143"
  same "… sans session neuve" "$(calls)" "1"
else
  fail "SIGINT : la session est ouverte" "$(<"$base/stderr")"
  kill "$LP" 2>/dev/null
  wait "$LP" 2>/dev/null
fi
no_run_folder "aucun dossier d'exécution n'est resté"

echo "-- le vrai premier plan, sous un pseudo-terminal"
# claude runs as if Soon had typed it: its three descriptors are the terminal, for the first
# session and for the fresh one, and it ignores no signal — the launcher's own signals set back to
# their default first, as in Soon's terminal (DEFAULTS, above).
if ! script --version 2>/dev/null | grep -q 'util-linux'; then
  skip "claude au premier plan d'un terminal" "script (util-linux) introuvable : aucun pseudo-terminal pour l'essayer"
elif ((${#DEFAULTS[@]} == 0)); then
  skip "claude au premier plan d'un terminal" "env --default-signal (coreutils 8.31) introuvable : les signaux de la suite ne peuvent pas être remis par défaut"
else
  printf -v command 'cd %q && exec env --default-signal=INT,QUIT,TERM,HUP %q %q --model essai' "$from" "$BASH" "$LAUNCHER"
  play "mark $plugin" "exit 0"
  SHELL=$BASH script -qec "$command" /dev/null </dev/null >"$base/terminal" 2>&1
  same "sous un terminal : le lanceur finit avec le code de la session" "$?" "0"
  same "… deux sessions" "$(calls)" "2"
  for k in 1 2; do
    same "session $k : stdin, stdout et stderr sont le terminal" "$(call "$k" '.tty | [.stdin, .stdout, .stderr] | join(" ")')" "true true true"
    same "session $k : ni SIGINT, ni SIGQUIT, ni SIGTERM, ni SIGHUP ignoré" "$(call "$k" .ignored)" ""
  done
  same "… la neuve dans le dossier du plugin" "$(call 2 .cwd)" "$plugin"
  has "… la ligne d'avant la relance paraît sur le terminal" "$(<"$base/terminal")" "session neuve dans $plugin"
  # Ctrl-C belongs to claude: the terminal sends the interrupt to the session and to the launcher
  # alike. The session takes it — here it lays the mark —, and the launcher is still there to act.
  play "int-mark $plugin" "exit 0"
  mkfifo "$base/clavier"
  SHELL=$BASH script -qec "$command" /dev/null <"$base/clavier" >"$base/terminal" 2>&1 &
  typed=$!
  exec 9>"$base/clavier"
  if within 100 happened "1 ready"; then
    printf '\003' >&9
    wait "$typed"
    same "Ctrl-C : le lanceur n'est pas tué, il finit avec le code de la session neuve" "$?" "0"
    has "Ctrl-C : la session a reçu l'interruption" "$(events)" "1 int"
    same "Ctrl-C : le lanceur a ensuite agi sur la marque" "$(calls) $(call 2 .cwd)" "2 $plugin"
    same "Ctrl-C : la session neuve est au terminal elle aussi" "$(call 2 '.tty | [.stdin, .stdout, .stderr] | join(" ")')" "true true true"
  else
    fail "Ctrl-C : la session est ouverte" "$(<"$base/terminal")"
    kill "$typed" 2>/dev/null
    wait "$typed" 2>/dev/null
  fi
  exec 9>&-
  no_run_folder "sous un terminal : aucun dossier d'exécution n'est resté"
fi

echo "-- forge.sh atelier-install : le fichier du poste"
has "forge.sh help liste atelier-install" "$(forge help)" $'\n''  atelier-install [<dir>] — '
machine=$PLUGIN_FORGE_HOME/atelier
[[ ! -e $PLUGIN_FORGE_HOME ]] && pass "le dossier de données n'existe pas encore" || fail "le dossier de données n'existe pas encore" "$PLUGIN_FORGE_HOME"
OUT=$(forge inventory "$base/dossier-a-creer" 2>&1)
has "inventory : lanceur absent, et la commande qui le pose" "$OUT" "lanceur : absent — forge.sh atelier-install le pose"
[[ ! -e $PLUGIN_FORGE_HOME ]] && pass "inventory n'a rien écrit" || fail "inventory n'a rien écrit"
ok "atelier-install, sans dossier" forge atelier-install
installed=$OUT
has "il dit « posé », et où" "$installed" "lanceur du poste : posé — $machine"
[[ -f $machine && -x $machine ]] && pass "le fichier du poste existe, exécutable" || fail "le fichier du poste existe, exécutable"
ok "… copie de scripts/atelier.sh, octet pour octet" cmp "$machine" "$LAUNCHER"
has "il dit comment ouvrir Claude avec" "$installed" "$machine [options de claude]"
has "il donne la ligne d'alias" "$installed" "alias atelier='$machine'"
has "… qui reste le geste de Soon" "$installed" "plugin-forge n'écrit rien dans la configuration du système"
lacks "sans dossier : pas de ./atelier" "$installed" "./atelier"
same "rien d'autre n'est posé dans le dossier de données" "$(ls -A "$PLUGIN_FORGE_HOME")" "atelier"
OUT=$(forge inventory "$base/dossier-a-creer" 2>&1)
has "inventory : lanceur à jour" "$OUT" "lanceur : à jour — $machine"
ok "atelier-install, une seconde fois" forge atelier-install
has "… il dit « déjà à jour »" "$OUT" "lanceur du poste : déjà à jour — $machine"
# A copy left by an earlier version of the plugin: its content differs.
printf '#!/usr/bin/env bash\n# an earlier launcher\nexec claude "$@"\n' >"$machine"
OUT=$(forge inventory "$base/dossier-a-creer" 2>&1)
has "inventory : lanceur périmé, et la commande qui le réécrit" "$OUT" "lanceur : périmé — $machine"
has "… forge.sh atelier-install" "$(grep -F 'lanceur : ' <<<"$OUT")" "forge.sh atelier-install"
ok "cmp : la copie périmée diffère" bash -c '! cmp -s "$1" "$2"' _ "$machine" "$LAUNCHER"
ok "atelier-install sur une copie périmée" forge atelier-install
has "… il dit « réécrit »" "$OUT" "lanceur du poste : réécrit — $machine"
ok "… de nouveau la copie de scripts/atelier.sh" cmp "$machine" "$LAUNCHER"
[[ -x $machine ]] && pass "… exécutable" || fail "… exécutable"
# The copy is self-sufficient: it names nothing of the plugin it comes from.
lacks "la copie ne nomme pas le dossier du plugin" "$(<"$machine")" "$root"
ko "un argument de trop : refus" forge atelier-install "$base" autre
has "… l'usage" "$OUT" "usage : atelier-install [<dir>]"

echo "-- forge.sh atelier-install <dir> : le ./atelier d'un dépôt géré"
g=$base/plugin-gere
make_plugin "$g" plugin-gere
ok "le plugin d'essai est sans écart" forge check "$g"
ok "atelier-install <dir>" forge atelier-install "$g"
installed=$OUT
has "il redit le fichier du poste" "$installed" "lanceur du poste : déjà à jour — $machine"
has "il dit le ./atelier posé" "$installed" "lanceur du dépôt : posé — $g/atelier"
[[ -f $g/atelier && -x $g/atelier ]] && pass "./atelier existe, exécutable" || fail "./atelier existe, exécutable"
same "… première ligne : #!/usr/bin/env bash" "$(head -n 1 "$g/atelier")" "#!/usr/bin/env bash"
has "… son marqueur nomme plugin-forge" "$(sed -n 2p "$g/atelier")" "plugin-forge"
(($(grep -c '' "$g/atelier") <= 8)) && pass "… quelques lignes" || fail "… quelques lignes" "$(grep -c '' "$g/atelier") lignes"
ok "… bash -n" bash -n "$g/atelier"
has "il dit comment ouvrir Claude : ./atelier" "$installed" "./atelier [options de claude]"
has "… ou le fichier du poste, de n'importe quel dossier" "$installed" "$machine [options de claude]"
has "… la ligne d'alias" "$installed" "alias atelier='$machine'"
has "… geste de Soon" "$installed" "plugin-forge n'écrit rien dans la configuration du système"
same "/atelier est dans .git/info/exclude, une fois" "$(grep -cxF '/atelier' "$g/.git/info/exclude")" "1"
has "… et il le dit" "$installed" ".git/info/exclude"
same "git ne voit pas le fichier" "$(git -C "$g" status --porcelain)" ""
same "forge.sh check ne le voit pas non plus" "$(forge check "$g" 2>&1)" "aucun écart au modèle"
ok "atelier-install <dir>, une seconde fois" forge atelier-install "$g"
has "… ./atelier déjà à jour" "$OUT" "lanceur du dépôt : déjà à jour — $g/atelier"
same "… l'exclusion n'est pas ajoutée deux fois" "$(grep -cxF '/atelier' "$g/.git/info/exclude")" "1"
# The control bites: without the exclusion, the model's check sees a file out of place.
sed -i '/^\/atelier$/d' "$g/.git/info/exclude"
ko "le contrôle mord : sans l'exclusion, check voit le fichier" forge check "$g"
has "… hors modèle" "$OUT" "[arborescence] atelier hors modèle"
ok "atelier-install remet l'exclusion" forge atelier-install "$g"
same "… une fois" "$(grep -cxF '/atelier' "$g/.git/info/exclude")" "1"
same "… et check est de nouveau sans écart" "$(forge check "$g" 2>&1)" "aucun écart au modèle"
# ./atelier opens claude in its own folder, through the machine's launcher, with its arguments.
play "exit 5"
(cd "$base" && "$g/atelier" --model essai "deux mots") >"$base/stdout" 2>"$base/stderr" </dev/null
same "./atelier : le code de la session" "$?" "5"
same "./atelier : une session, dans le dossier du plugin, d'où qu'il soit appelé" "$(calls) $(call 1 .cwd)" "1 $g"
same "./atelier : ses arguments passent tels quels" "$(call 1 .args)" '["--model","essai","deux mots"]'
[[ $(call 1 .env.PLUGIN_FORGE_ATELIER) == "$base/run/"?* ]] && pass "./atelier : la session est une session du lanceur" || fail "./atelier : la session est une session du lanceur"
# An older ./atelier of plugin-forge is rewritten.
printf '#!/usr/bin/env bash\n# plugin-forge atelier — an earlier form\nexec claude "$@"\n' >"$g/atelier"
ok "un ./atelier d'une version d'avant" forge atelier-install "$g"
has "… est réécrit" "$OUT" "lanceur du dépôt : réécrit — $g/atelier"
# Without the machine's launcher, ./atelier says so and how to lay it.
mv "$machine" "$machine.ailleurs"
play "exit 0"
(cd "$base" && "$g/atelier" --model essai) >"$base/stdout" 2>"$base/stderr" </dev/null
same "./atelier sans le fichier du poste : sortie 2" "$?" "2"
has "… il dit la commande qui le pose" "$(<"$base/stderr")" "atelier-install"
same "… aucune session" "$(calls)" "0"
mv "$machine.ailleurs" "$machine"

echo "-- forge.sh atelier-install <dir> : les refus"
# A file named atelier that is not plugin-forge's.
e=$base/plugin-etranger
make_plugin "$e" plugin-etranger
printf '#!/usr/bin/env bash\necho "un autre atelier"\n' >"$e/atelier"
kept=$(cksum <"$e/atelier")
ko "un atelier qui n'est pas celui de plugin-forge : refus" forge atelier-install "$e"
has "… refus dit" "$OUT" "refusé : "
has "… il dit pourquoi : pas de marqueur" "$OUT" "marqueur"
same "… le fichier n'est pas touché" "$(cksum <"$e/atelier")" "$kept"
[[ ! -f $e/.git/info/exclude ]] || same "… rien n'est exclu" "$(grep -cxF '/atelier' "$e/.git/info/exclude")" "0"
# A folder named atelier.
rm "$e/atelier"
mkdir "$e/atelier"
ko "un dossier nommé atelier : refus" forge atelier-install "$e"
rmdir "$e/atelier"
# A file git tracks, its marker included.
t=$base/plugin-suivi
make_plugin "$t" plugin-suivi
printf '#!/usr/bin/env bash\n# plugin-forge atelier — tracked by mistake\n' >"$t/atelier"
git -C "$t" add atelier
git -C "$t" commit -q -m "chore: atelier suivi"
kept=$(cksum <"$t/atelier")
ko "un atelier que git suit : refus" forge atelier-install "$t"
has "… il dit pourquoi : git le suit" "$OUT" "git le suit"
same "… le fichier n'est pas touché" "$(cksum <"$t/atelier")" "$kept"
# A folder that is not a managed repository: nothing is laid, the machine's file included.
rm "$machine"
mkdir -p "$base/dossier-ordinaire"
ko "un dossier qui n'est pas un dépôt géré : refus" forge atelier-install "$base/dossier-ordinaire"
has "… le refus habituel de l'outil" "$OUT" "refusé : pas de mémoire"
same "… rien n'y est posé" "$(ls -A "$base/dossier-ordinaire")" ""
absent "$machine" && pass "… et ce refus ne pose pas non plus le fichier du poste" || fail "… et ce refus ne pose pas non plus le fichier du poste"
ko "un atelier que git suit, sans fichier du poste : refus encore" forge atelier-install "$t"
absent "$machine" && pass "… qui ne pose pas non plus le fichier du poste" || fail "… qui ne pose pas non plus le fichier du poste"
ko "un dossier absent : refus" forge atelier-install "$base/dossier-absent"
# A managed folder that is not a git repository: the file is laid, and said not excluded.
n=$base/plugin-sans-depot
mkdir -p "$n"
forge memory-init "$n" créer plugin-sans-depot >/dev/null
ok "un dépôt géré sans .git : le ./atelier est posé" forge atelier-install "$n"
[[ -x $n/atelier ]] && pass "… exécutable" || fail "… exécutable"
has "… et dit non exclu de git" "$OUT" "non exclu de git"
[[ ! -e $n/.git ]] && pass "… aucun .git n'est créé" || fail "… aucun .git n'est créé"
has "… le fichier du poste est reposé" "$OUT" "lanceur du poste : posé — $machine"

same "le claude du PATH est resté le faux jusqu'au bout" "$(command -v claude)" "$bin/claude"
finish
