#!/usr/bin/env bash
# yield.sh on simulated inputs: the Stop hook by which a session at rest gives way to a fresh one,
# under the launcher. The launcher gives its sessions its run folder in PLUGIN_FORGE_ATELIER.
# There `forge.sh step <dir> done <n>` notes the boundary the session reached — the file
# `frontiere`: the plugin's folder, the session, the next step — and when that session then stops,
# its step committed and nothing running behind it, the hook lays the mark the launcher reads —
# the file `releve`, the same three lines — and removes the note.
# No mark without the launcher, in the middle of a step, while a background task or a session cron
# is pending, for another session, for a note without a session, with uncommitted work outside
# docs/memoire/, without a valid approval, outside the phase « travail », once the plan has left
# that boundary, in a `claude -p` session or a session of the relay, for another event, on an
# input it cannot read. It never blocks a stop and never says a word: exit 0, nothing on stdout
# nor stderr, everywhere; a copy of the script cut short on the disk still exits 0, with nothing
# on stdout. It writes nothing but those two files of the run folder. Without the launcher, or
# without a note, it reads nothing — not even its input — on bash builtins alone, under 10 ms.
# Everything is built under a temporary directory: no real repository is read or touched.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="hook de relève"
HOOK="$SCRIPTS/yield.sh"
HOOKS_JSON="$PLUGIN_ROOT/hooks/hooks.json"
isolate
# The tool notes resolved paths: the suite compares with resolved ones.
base=$(cd "$TMP" && pwd -P)
# The suite never runs the hook from the plugin's own repository, which is a managed one.
other=$base/ailleurs
mkdir -p "$other"
cd "$other" || exit 2
# The run folder a session of the launcher carries, and its two files.
atelier=$base/atelier
mkdir -p "$atelier"
FRONTIER=$atelier/frontiere MARK=$atelier/releve
# Two sessions, named as the platform names them.
me=11111111-aaaa-4bbb-8ccc-000000000001 autre=22222222-aaaa-4bbb-8ccc-000000000002

# stop <session> [more fields, a JSON object]: the Stop input of that session, at rest.
stop() {
  local more=${2:-}
  [[ -n $more ]] || more='{}'
  jq -nc --arg s "$1" --arg d "$other" --argjson x "$more" '{session_id: $s, transcript_path: "/work/test.jsonl", cwd: $d,
    permission_mode: "default", hook_event_name: "Stop", stop_hook_active: false,
    last_assistant_message: "Étape faite et commitée.", background_tasks: [], session_crons: []} + $x'
}
# fire <input> [env assignments...]: the hook on that input, in a session without the launcher
# unless an assignment says otherwise. SCRIPT names another copy of the hook to run. Every run is
# counted, and so is every run that says a word or does not exit 0.
RUNS=0 LOUD="" SCRIPT=""
fire() {
  run_hook "${SCRIPT:-$HOOK}" "$@"
  RUNS=$((RUNS + 1))
  [[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT && -z $HOOK_STDERR ]] \
    || LOUD+="passage $RUNS : exit $HOOK_STATUS ; stdout : ${HOOK_STDOUT:0:80} ; stderr : ${HOOK_STDERR:0:80} | "
}
# yield <input> [env assignments...]: the same in a session of the launcher.
yield() { fire "$1" "PLUGIN_FORGE_ATELIER=$atelier" "${@:2}"; }
# shown <path>: the content of a file, each line break shown as « | »; nothing when it is absent.
shown() { [[ ! -f $1 ]] || tr '\n' '|' <"$1"; }
# note <dir> <session> <step>: the boundary a session reached, as `step done` notes it; no mark yet.
NOTED=""
note() {
  printf '%s\n%s\n%s\n' "$1" "$2" "$3" >"$FRONTIER"
  rm -f "$MARK"
  NOTED=$(shown "$FRONTIER")
}
# snapshot <dir>: every file with its checksum, and every path: what a write would change.
snapshot() { (cd "$1" && find . -type f -exec cksum {} + | sort -k 3 && find . | sort); }
# expect_mark <label> <dir> <session> <step>: exit 0, not a word, the mark — those three lines —
# and the note removed.
expect_mark() {
  if [[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT && -z $HOOK_STDERR && $(shown "$MARK") == "$2|$3|$4|" && ! -e $FRONTIER ]]; then pass "$1"
  else fail "$1" "attendu la marque « $2|$3|$4| », la note retirée, sortie 0 sans un mot ; obtenu exit $HOOK_STATUS ; marque : « $(shown "$MARK") » ; note : « $(shown "$FRONTIER") » ; stdout : ${HOOK_STDOUT:0:120} ; stderr : ${HOOK_STDERR:0:120}"; fi
}
# expect_none <label> <kept|gone>: exit 0, not a word, no mark; the note kept as it was, or removed.
expect_none() {
  local state=gone
  [[ ! -e $FRONTIER ]] || state=changed
  [[ $state == gone || $(shown "$FRONTIER") != "$NOTED" ]] || state=kept
  if [[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT && -z $HOOK_STDERR && ! -e $MARK && $state == "$2" ]]; then pass "$1"
  else fail "$1" "attendu aucune marque, la note « $2 », sortie 0 sans un mot ; obtenu exit $HOOK_STATUS ; marque : « $(shown "$MARK") » ; note : $state « $(shown "$FRONTIER") » ; stdout : ${HOOK_STDOUT:0:120} ; stderr : ${HOOK_STDERR:0:120}"; fi
}

# build <dir> <name>: a managed plugin in its own throwaway git repository — a complete cadrage,
# a plan of three steps, no approval yet.
build() {
  local step
  mkdir -p "$1/skills/review"
  git_init "$1"
  forge memory-init "$1" créer "$2" >/dev/null
  forge cadrage-assume "$1" besoin=b "nom=$2" composants=c "critères de succès=k" \
    "phrases déclencheuses=p" "phrases proches à ne pas déclencher=q" >/dev/null
  for step in Charpente "Skill review" "Hook garde-sql"; do
    forge plan-add "$1" "$step" but fichiers tests/x.sh "bash tests/run-all.sh" "feat: $step" >/dev/null
  done
}
# approve <dir>: the approval line, as Soon's « Oui » leaves it in PLAN.md.
approve() {
  local line
  line=$(forge accord-line "$1")
  sed -i "s/^- en attente\$/${line//\//\\/}/" "$1/docs/memoire/PLAN.md"
}
# proven <dir> <n>: the test of the step, seen red then green in the journal.
proven() { forge run "$1" "$2" -- false >/dev/null; forge run "$1" "$2" -- true >/dev/null; }
# commit <dir> [message]: everything in the repository, committed.
commit() { git -C "$1" add -A && git -C "$1" commit -q -m "${2:-feat: étape}"; }
# dirty <dir>: what git says of the working tree outside docs/memoire/ — nothing once the step is committed.
dirty() { git -C "$1" status --porcelain -- . ':(exclude)docs/memoire'; }
# launched <arguments of the tool...>: the tool, run by the session « me » of the launcher.
launched() { env "PLUGIN_FORGE_ATELIER=$atelier" "CLAUDE_CODE_SESSION_ID=$me" bash "$FORGE" "$@"; }
# copy <name>: c, a copy of the plugin of the example, its repository with it; the run folder emptied.
copy() {
  c=$base/$1
  rm -rf "$c"
  cp -R "$d" "$c"
  rm -f "$FRONTIER" "$MARK"
}

# The plugin of the example: approved, at work. Step 1 was done by a session without the launcher,
# and committed with the memory.
d=$base/plugin-essai m=$base/plugin-essai/docs/memoire
build "$d" plugin-essai
approve "$d"
forge state "$d" phase=travail >/dev/null
forge step "$d" start 1 >/dev/null
printf '# plugin-essai\n' >"$d/README.md"
proven "$d" 1
forge step "$d" done 1 >/dev/null
commit "$d" "feat: Charpente"

echo "-- le plugin d'essai"
has "le plugin d'essai est en phase travail" "$(cat "$m/ETAT.md")" "- phase : travail"
ok "son accord est valide" forge accord "$d"
has "son étape suivante est l'étape 2, à faire" "$(forge resume "$d" --read-only)" "étape suivante : 2. Skill review"
[[ -d $d/.git ]] && pass "il est dans son propre dépôt git" || fail "il est dans son propre dépôt git"
same "son travail est commité : rien à dire hors de docs/memoire/" "$(dirty "$d")" ""
same "sans lanceur, step done n'a rien noté : le dossier du lanceur est vide" "$(ls -A "$atelier")" ""

echo "-- câblage"
yield_entry='{type: "command", command: "bash", args: ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/yield.sh"], timeout: 10, onFailure: "continue"}'
ok "hooks.json : yield.sh sur Stop, sans matcher, forme exec, délai déclaré" jq -e "
  .hooks.Stop == [{hooks: [$yield_entry]}]" "$HOOKS_JSON"
ok "hooks.json : l'entrée Stop ne porte pas de matcher" jq -e '.hooks.Stop[0] | has("matcher") | not' "$HOOKS_JSON"
ok "hooks.json : le délai du hook est de 10 secondes" jq -e '.hooks.Stop[0].hooks[0].timeout == 10' "$HOOKS_JSON"
ok "hooks.json : yield.sh n'est câblé nulle part ailleurs" jq -e '
  [.hooks | to_entries[] | select(any(.value[].hooks[]; (.args // [])[0] | endswith("/yield.sh"))) | .key] == ["Stop"]' "$HOOKS_JSON"
ok "hooks.json : cinq événements, et les autres hooks gardent leur place" jq -e '
  (.hooks | keys) == ["PostToolUse", "PreCompact", "PreToolUse", "SessionStart", "Stop"]
  and .hooks.PreToolUse[0].hooks[0].args == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/guard.sh"]
  and .hooks.PostToolUse[0].hooks[0].args == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/accord.sh"]
  and [.hooks.SessionStart[].hooks[].args[0]] == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/resume.sh", "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/wake.sh"]
  and [.hooks.PreCompact[].hooks[].args[0]] == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/resume.sh"]' "$HOOKS_JSON"
same "yield.sh : shebang portable" "$(head -n 1 "$HOOK" 2>/dev/null)" '#!/usr/bin/env bash'
ok "yield.sh : déclaré fail-open" grep -q '^# Fail-open' "$HOOK"
ok "yield.sh : bash -n" bash -n "$HOOK"
head=$(sed -n '2,/^[^#]/p' "$HOOK" 2>/dev/null)
has "yield.sh : l'en-tête dit qu'il ne bloque jamais un arrêt" "$head" "never blocks a stop"
has "yield.sh : l'en-tête dit qu'onFailure est sans effet sur Stop" "$head" "onFailure"
has "yield.sh : l'en-tête nomme la note et la marque" "$head" "frontiere"
has "yield.sh : … la marque" "$head" "releve"
# No way out but 0, and no decision: on Stop, exit code 2 and a « block » decision prevent the stop.
code=$(grep -v '^[[:space:]]*#' "$HOOK" 2>/dev/null)
if [[ -f $HOOK ]] && ! grep -qE '(^|[^A-Za-z0-9_])exit[[:space:]]+[1-9]' <<<"$code"; then pass "yield.sh : aucune sortie autre que 0"
else fail "yield.sh : aucune sortie autre que 0"; fi
if [[ -f $HOOK ]] && ! grep -qE 'decision|block' <<<"$code"; then pass "yield.sh : aucune décision n'est écrite, nulle part dans le script"
else fail "yield.sh : aucune décision n'est écrite, nulle part dans le script"; fi
ok "yield.sh : sa première commande est la garde qui fait sortir en code 0" \
  test "$(grep -v '^[[:space:]]*#' "$HOOK" 2>/dev/null | grep -m 1 .)" = "trap 'exit 0' EXIT"

echo "-- l'exemple à attraper : Stop sous le lanceur, frontière atteinte par cette session"
# Step 2, by the session « me » of the launcher: opened, done, then committed.
launched step "$d" start 2 >/dev/null
printf -- '---\nname: review\n---\n' >"$d/skills/review/SKILL.md"
proven "$d" 2
OUT=$(launched step "$d" done 2 2>&1)
has "sous le lanceur, step done garde sa ligne" "$OUT" "étape 2 : fait — étape suivante : 3. Hook garde-sql"
has "sous le lanceur, step done dit de commiter puis de finir le tour" "$OUT" "frontière d'étape : sous le lanceur, commiter l'étape, puis finir le tour"
has "… et que le lanceur ouvre une session neuve, qui prend l'étape suivante" "$OUT" "qui prend l'étape 3 (forge.sh takeover $d)"
same "step done note la frontière : le dossier du plugin, la session, l'étape suivante" "$(shown "$FRONTIER")" "$d|$me|3|"
same "… dans le dossier du lanceur, et rien d'autre" "$(ls -A "$atelier")" "frontiere"
NOTED=$(shown "$FRONTIER")
# The session stops before its commit: no mark, and the note stays for a later stop.
yield "$(stop "$me")"
expect_none "l'étape pas encore commitée : aucune marque, la note reste" kept
commit "$d" "feat: Skill review"
same "l'étape est commitée" "$(dirty "$d")" ""
# From here on nothing may change in the plugin of the example.
before=$(snapshot "$d")
marker=$base/avant; : >"$marker"
yield "$(stop "$me")"
expect_mark "l'étape commitée, la session s'arrête : la marque de relève est posée" "$d" "$me" 3
same "sortie 0 : l'arrêt n'est pas bloqué" "$HOOK_STATUS" "0"
same "rien sur stdout : aucune décision" "$HOOK_STDOUT" ""
same "rien sur stderr : pas un mot à la session" "$HOOK_STDERR" ""
same "la marque tient en trois lignes" "$(grep -c '' "$MARK" 2>/dev/null)" "3"
same "la marque nomme le dossier du plugin" "$(sed -n 1p "$MARK" 2>/dev/null)" "$d"
same "la marque nomme la session qui cède la place" "$(sed -n 2p "$MARK" 2>/dev/null)" "$me"
same "la marque nomme l'étape suivante" "$(sed -n 3p "$MARK" 2>/dev/null)" "3"
[[ ! -e $FRONTIER ]] && pass "la note de frontière est retirée" || fail "la note de frontière est retirée"
same "le dossier du lanceur ne porte plus que la marque" "$(ls -A "$atelier")" "releve"
same "le dépôt géré est le même, octet pour octet" "$(snapshot "$d")" "$before"
same "rien n'y a été touché" "$(find "$d" -newer "$marker")" ""
# The same session stops again before the launcher closes it: the mark is neither laid twice nor touched.
kept=$(cksum <"$MARK" 2>/dev/null)
: >"$base/apres-la-marque"
yield "$(stop "$me")"
[[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT && -z $HOOK_STDERR ]] && pass "un second arrêt de la même session : silence, sortie 0" \
  || fail "un second arrêt de la même session : silence, sortie 0" "exit $HOOK_STATUS ; ${HOOK_STDERR:0:200}"
same "… la marque n'est pas touchée" "$(cksum <"$MARK" 2>/dev/null) $(find "$MARK" -newer "$base/apres-la-marque" 2>/dev/null)" "$kept "

echo "-- la marque, quoi que l'entrée porte d'autre"
note "$d" "$me" 3
yield "$(stop "$me" | jq -c 'del(.background_tasks, .session_crons)')"
expect_mark "une entrée sans background_tasks ni session_crons : la marque" "$d" "$me" 3
note "$d" "$me" 3
yield "$(stop "$me" | jq .)"
expect_mark "une entrée mise en page sur plusieurs lignes : la marque" "$d" "$me" 3
note "$d" "$me" 3
yield "$(stop "$me" '{"stop_hook_active": true}')"
expect_mark "stop_hook_active à true : la session est au repos, la marque" "$d" "$me" 3
note "$d" "$me" 3
yield "$(stop "$me" "$(jq -nc --arg d "$d" '{cwd: $d}')")"
expect_mark "la session est dans le dossier du plugin : la marque" "$d" "$me" 3
# A last message that quotes the keys the hook reads: an escaped quote is not a key.
quoted=$(jq -nc --arg s "$autre" '{last_assistant_message: ("\"session_id\": \"" + $s + "\", \"background_tasks\": [{\"id\": 1}], \"session_crons\": [1], \"hook_event_name\": \"SessionEnd\"")}')
note "$d" "$me" 3
yield "$(stop "$me" "$quoted")"
expect_mark "un dernier message qui cite « background_tasks » et « session_id » : la marque" "$d" "$me" 3
note "$d" "$me" 3
yield "$(jq -c '{last_assistant_message, session_crons, background_tasks, hook_event_name, session_id}' <<<"$(stop "$me" "$quoted")")"
expect_mark "les mêmes champs dans un autre ordre, le message d'abord : la marque" "$d" "$me" 3
# A session knows nothing of this suite: no variable but the launcher's folder reaches the hook.
note "$d" "$me" 3
fire "$(stop "$me")" -i "PATH=$PATH" "PLUGIN_FORGE_ATELIER=$atelier"
expect_mark "sans rien de l'environnement de la suite : la marque" "$d" "$me" 3
# The memory written after the commit goes with the next step's commit: it does not hold the mark back.
copy plugin-memoire
forge journal "$c" 2 "relecture de l'étape" 0 "fait noté après le commit" >/dev/null
: >"$c/docs/memoire/brouillon.md"
[[ -n $(git -C "$c" status --porcelain) ]] && pass "la mémoire a changé depuis le commit" || fail "la mémoire a changé depuis le commit"
same "… et rien d'autre" "$(dirty "$c")" ""
note "$c" "$me" 3
yield "$(stop "$me")"
expect_mark "seule docs/memoire/ a changé depuis le commit : la marque" "$c" "$me" 3
# A file git ignores — the launcher's own ./atelier, kept out by .git/info/exclude — is not work to commit.
copy plugin-ignore
printf 'atelier\n' >>"$c/.git/info/exclude"
printf '#!/usr/bin/env bash\n' >"$c/atelier"
note "$c" "$me" 3
yield "$(stop "$me")"
expect_mark "un fichier que git ignore : la marque" "$c" "$me" 3
# A folder with spaces and an apostrophe: the mark carries it whole.
spaced="$base/dossier à espaces/plugin d'essai"
mkdir -p "$base/dossier à espaces"
cp -R "$d" "$spaced"
note "$spaced" "$me" 3
yield "$(stop "$me")"
expect_mark "dossier à espaces et à apostrophe : la marque le nomme en entier" "$spaced" "$me" 3

echo "-- l'exemple à laisser passer : Stop sans lanceur"
note "$d" "$me" 3
fire "$(stop "$me")"
expect_none "Stop sans lanceur : aucune marque, silence, sortie 0" kept
fire "$(stop "$me")" "PLUGIN_FORGE_ATELIER="
expect_none "PLUGIN_FORGE_ATELIER vide : pas de lanceur" kept
fire "$(stop "$me")" "PLUGIN_FORGE_ATELIER=$base/atelier-disparu"
expect_none "PLUGIN_FORGE_ATELIER nomme un dossier qui n'existe pas : pas de lanceur" kept
[[ ! -e $base/atelier-disparu ]] && pass "… et rien n'est créé à sa place" || fail "… et rien n'est créé à sa place"
fire "$(stop "$me")" "PLUGIN_FORGE_ATELIER=$marker"
expect_none "PLUGIN_FORGE_ATELIER nomme un fichier : pas de lanceur" kept
same "… et le fichier n'est pas touché" "$(wc -c <"$marker" | tr -d ' ')" "0"
cd "$d" || exit 2
fire "$(stop "$me" "$(jq -nc --arg d "$d" '{cwd: $d}')")"
expect_none "sans lanceur, depuis le dépôt géré lui-même : aucune marque" kept
cd "$other" || exit 2
# Under the launcher, a session that reached no boundary: nothing is noted, nothing is laid.
vide=$base/atelier-vide
mkdir -p "$vide"
fire "$(stop "$me")" "PLUGIN_FORGE_ATELIER=$vide"
expect_none "sous le lanceur, sans note de frontière : aucune marque" kept
same "… et rien n'est écrit dans le dossier du lanceur" "$(ls -A "$vide")" ""

echo "-- aucune marque au milieu d'une étape"
copy plugin-en-cours
note "$c" "$me" 3
launched step "$c" start 3 >/dev/null
[[ ! -e $FRONTIER ]] && pass "sous le lanceur, step start retire la note : la session n'est plus à une frontière" \
  || fail "sous le lanceur, step start retire la note : la session n'est plus à une frontière" "note : $(shown "$FRONTIER")"
yield "$(stop "$me")"
expect_none "étape 3 en cours, ouverte sous le lanceur : aucune marque" gone
# The step is opened by a command that does not carry the launcher's folder: the note is still
# there, and says a boundary the plan has left.
copy plugin-en-cours-ailleurs
note "$c" "$me" 3
forge step "$c" start 3 >/dev/null
same "une étape ouverte sans le dossier du lanceur laisse la note" "$(shown "$FRONTIER")" "$NOTED"
yield "$(stop "$me")"
expect_none "étape 3 en cours, la note encore là : aucune marque, la note périmée est retirée" gone

echo "-- aucune marque tant qu'une tâche d'arrière-plan ou un cron de session attend"
task='{"id": "bash_1", "type": "shell", "status": "running", "description": "npm test", "command": "npm test"}'
cron='{"id": "cron_1", "schedule": "*/5 * * * *", "prompt": "relancer la suite"}'
note "$d" "$me" 3
yield "$(stop "$me" "{\"background_tasks\": [$task]}")"
expect_none "une tâche d'arrière-plan en cours : la session attend, aucune marque, la note reste" kept
yield "$(stop "$me" "{\"background_tasks\": [$task]}" | jq .)"
expect_none "la même entrée, mise en page sur plusieurs lignes" kept
yield "$(stop "$me" "{\"background_tasks\": [$task, $task]}")"
expect_none "deux tâches d'arrière-plan" kept
yield "$(stop "$me" "{\"session_crons\": [$cron]}")"
expect_none "un cron de session : la session sera réveillée, aucune marque, la note reste" kept
yield "$(stop "$me" "{\"session_crons\": [$cron]}" | jq .)"
expect_none "le même cron, mis en page sur plusieurs lignes" kept
yield "$(stop "$me" "{\"background_tasks\": [$task], \"session_crons\": [$cron]}")"
expect_none "une tâche et un cron" kept
for value in null '"aucune"' '{}' 0 false '[[]]' '[null]'; do
  yield "$(stop "$me" "{\"background_tasks\": $value}")"
  expect_none "background_tasks vaut $value, pas une liste vide : aucune marque" kept
  yield "$(stop "$me" "{\"session_crons\": $value}")"
  expect_none "session_crons vaut $value, pas une liste vide : aucune marque" kept
done
# The task is over: the note stayed, and a later stop of the same session lays the mark.
yield "$(stop "$me")"
expect_mark "la tâche finie, un arrêt plus tard : la marque" "$d" "$me" 3

echo "-- aucune marque pour une autre session"
note "$d" "$me" 3
yield "$(stop "$autre")"
expect_none "Stop d'une autre session : aucune marque, la note reste à la sienne" kept
for id in "${me}0" "0$me" "${me%?}" "${me^^}" ""; do
  yield "$(stop "$id")"
  expect_none "session « $id » : ce n'est pas celle de la note" kept
done
yield "$(stop "$me" | jq -c 'del(.session_id)')"
expect_none "une entrée sans session_id" kept
yield "$(stop "$me" '{"session_id": null}')"
expect_none "session_id nul" kept
yield "$(stop "$me" "$(jq -nc --arg s "$me" '{session_id: [$s]}')")"
expect_none "session_id qui est une liste" kept
note "$d" 42 3
yield "$(stop "$me" '{"session_id": 42}')"
expect_none "session_id qui est un nombre, celui de la note : pas un identifiant de session" kept
# The session of the note, at last: the mark.
note "$d" "$me" 3
yield "$(stop "$autre")"
yield "$(stop "$me")"
expect_mark "le contrôle mord : après l'arrêt d'une autre, l'arrêt de la session de la note pose la marque" "$d" "$me" 3

echo "-- aucune marque pour une note sans session"
# The tool notes an empty line where the platform gives no session identifier: nothing tells
# whose boundary it is.
anonymous=$base/plugin-sans-session
build "$anonymous" plugin-sans-session
approve "$anonymous"
forge state "$anonymous" phase=travail >/dev/null
forge step "$anonymous" start 1 >/dev/null
proven "$anonymous" 1
rm -f "$FRONTIER" "$MARK"
OUT=$(env "PLUGIN_FORGE_ATELIER=$atelier" bash "$FORGE" step "$anonymous" done 1 2>&1)
commit "$anonymous"
same "sans CLAUDE_CODE_SESSION_ID, la note porte une ligne de session vide" "$(shown "$FRONTIER")" "$anonymous||2|"
lacks "… et step done ne dit pas de finir le tour : le lanceur ne reconnaîtrait pas la session" "$OUT" "finir le tour"
has "… il garde la ligne de frontière ordinaire" "$OUT" "frontière d'étape : l'étape 2 revient à un contexte neuf — forge.sh handoff $anonymous"
NOTED=$(shown "$FRONTIER")
ok "l'accord est valide, l'étape commitée : seule la session manque" forge accord "$anonymous"
yield "$(stop "$me")"
expect_none "ligne de session vide : aucune marque, la note reste" kept
yield "$(stop "")"
expect_none "ligne de session vide et session_id vide : aucune marque" kept
yield "$(stop "$me" | jq -c 'del(.session_id)')"
expect_none "ligne de session vide et entrée sans session_id : aucune marque" kept

echo "-- aucune marque tant que le travail n'est pas commité, hors de docs/memoire/"
copy plugin-sale
note "$c" "$me" 3
printf 'une ligne de plus\n' >>"$c/README.md"
yield "$(stop "$me")"
expect_none "un fichier suivi modifié : aucune marque, la note reste" kept
git -C "$c" add README.md
yield "$(stop "$me")"
expect_none "une modification indexée, pas encore commitée" kept
commit "$c"
: >"$c/skills/review/notes.md"
yield "$(stop "$me")"
expect_none "un fichier non suivi" kept
mkdir -p "$c/nouveau/dossier"
: >"$c/nouveau/dossier/fichier.txt"
rm "$c/skills/review/notes.md"
yield "$(stop "$me")"
expect_none "un dossier non suivi" kept
rm -rf "$c/nouveau"
rm "$c/README.md"
yield "$(stop "$me")"
expect_none "un fichier suivi supprimé" kept
git -C "$c" checkout -q -- README.md
: >"$c/docs/memoire-bis.md"
yield "$(stop "$me")"
expect_none "un fichier à côté de docs/memoire/, pas dedans" kept
rm "$c/docs/memoire-bis.md"
yield "$(stop "$me")"
expect_mark "le contrôle mord : tout commité, un arrêt plus tard pose la marque" "$c" "$me" 3
# Without a repository nothing says the step is committed.
copy plugin-sans-git
rm -rf "$c/.git"
ok "sans .git, l'accord tient toujours" forge accord "$c"
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "pas de dépôt git : rien ne dit l'étape commitée, aucune marque" kept
[[ ! -e $c/.git ]] && pass "… et rien n'est créé à sa place" || fail "… et rien n'est créé à sa place"

echo "-- aucune marque sans accord valide"
pending=$base/plugin-sans-accord
build "$pending" plugin-sans-accord
forge state "$pending" phase=travail >/dev/null
launched step "$pending" start 1 >/dev/null
proven "$pending" 1
rm -f "$FRONTIER" "$MARK"
said=$(launched step "$pending" done 1 2>&1)
commit "$pending"
ko "l'accord du plugin d'essai est en attente" forge accord "$pending"
same "sous le lanceur, step done note la frontière même sans accord : c'est un fait" "$(shown "$FRONTIER")" "$pending|$me|2|"
lacks "… mais ne dit pas de commiter : sans accord rien n'est commité" "$said" "commiter"
has "… il garde la ligne de frontière d'avant" "$said" "frontière d'étape : l'étape 2 revient à un contexte neuf — forge.sh handoff $pending"
lacks "… sans promettre qu'un /clear continue seul" "$said" "/clear"
NOTED=$(shown "$FRONTIER")
yield "$(stop "$me")"
expect_none "accord en attente : aucune marque, la note reste" kept
# Soon's « Oui » comes: the same session, at rest at the same boundary, gives way at its next stop.
approve "$pending"
ok "l'accord est donné" forge accord "$pending"
yield "$(stop "$me")"
expect_mark "le contrôle mord : l'accord donné, un arrêt plus tard pose la marque" "$pending" "$me" 2
copy plugin-perime
forge cadrage-set "$c" besoin dit "relire et réécrire les migrations" >/dev/null
ko "l'accord du plugin d'essai est périmé : le cadrage a changé après lui" forge accord "$c"
same "… et seule la mémoire a changé" "$(dirty "$c")" ""
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "accord périmé : aucune marque, la note reste" kept
stale=$c
# The approval is the tool's to say. The hook finds forge.sh from its own path: alone in a folder,
# it finds none, and lays nothing.
alone=$base/seul/hooks/scripts
mkdir -p "$alone" "$base/seul/scripts"
cp "$HOOK" "$alone/yield.sh" 2>/dev/null
SCRIPT=$alone/yield.sh
note "$d" "$me" 3
yield "$(stop "$me")"
expect_none "forge.sh introuvable depuis le hook : aucune marque, la note reste" kept
for verdict in 1 2 127; do
  printf '#!/usr/bin/env bash\necho "accord valide"\nexit %s\n' "$verdict" >"$base/seul/scripts/forge.sh"
  yield "$(stop "$me")"
  expect_none "un outil qui sort en code $verdict : aucune marque" kept
done
printf '#!/usr/bin/env bash\n[[ $1 == accord ]] && exit 0\nexit 1\n' >"$base/seul/scripts/forge.sh"
note "$stale" "$me" 3
yield "$(stop "$me")"
expect_mark "le même hook, à côté d'un outil qui dit l'accord valide : la marque — c'est bien l'outil qui décide" "$stale" "$me" 3
SCRIPT=""

echo "-- aucune marque hors de la phase travail"
for phase in inventaire interview plan accord bilan terminé; do
  copy plugin-phase
  forge state "$c" "phase=$phase" >/dev/null
  has "le plugin d'essai est en phase $phase" "$(cat "$c/docs/memoire/ETAT.md")" "- phase : $phase"
  note "$c" "$me" 3
  yield "$(stop "$me")"
  expect_none "phase $phase : aucune marque, la note reste" kept
done
copy plugin-sans-phase
sed -i '/^- phase : /d' "$c/docs/memoire/ETAT.md"
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "ETAT.md sans phase" kept
: >"$c/docs/memoire/ETAT.md"
yield "$(stop "$me")"
expect_none "ETAT.md vide" kept

echo "-- le plan n'est plus à cette frontière : aucune marque, la note périmée est retirée"
# The plan is finished under the launcher: the tool notes nothing, and removes the note it finds.
copy plugin-fini
launched step "$c" start 3 >/dev/null
proven "$c" 3
note "$c" "$me" 3
OUT=$(launched step "$c" done 3 2>&1)
lacks "plan fini sous le lanceur : step done n'annonce aucune frontière" "$OUT" "frontière d'étape"
[[ ! -e $FRONTIER ]] && pass "plan fini sous le lanceur : aucune note, et celle qui restait est retirée" \
  || fail "plan fini sous le lanceur : aucune note, et celle qui restait est retirée" "note : $(shown "$FRONTIER")"
commit "$c"
yield "$(stop "$me")"
expect_none "plan fini, plus de note : aucune marque" gone
# The same plan, finished by commands that do not carry the launcher's folder: the note stayed.
has "plan fini : le plugin d'essai reste en phase travail" "$(cat "$c/docs/memoire/ETAT.md")" "- phase : travail"
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "plan fini, la note encore là : aucune marque, la note périmée est retirée" gone
copy plugin-autre-etape
note "$c" "$me" 2
yield "$(stop "$me")"
expect_none "la note nomme l'étape 2, déjà faite : retirée" gone
note "$c" "$me" 4
yield "$(stop "$me")"
expect_none "la note nomme une étape que le plan n'a pas : retirée" gone
note "$c" "$me" trois
yield "$(stop "$me")"
expect_none "la note nomme une étape qui n'est pas un numéro : retirée" gone
printf '%s\n%s\n' "$c" "$me" >"$FRONTIER"
NOTED=$(shown "$FRONTIER")
yield "$(stop "$me")"
expect_none "une note de deux lignes, sans étape : retirée" gone
note "$c" "$me" 3
yield "$(stop "$me")"
expect_mark "le contrôle mord : dans le même dépôt, la note de l'étape 3 pose la marque" "$c" "$me" 3
# A step in progress, whatever it is: the step the note names is still the first one left to do,
# and the plan is not at a boundary.
c=$base/plugin-hors-ordre
cp -R "$pending" "$c"
forge step "$c" start 3 >/dev/null
has "l'étape 3 est en cours, l'étape 2 reste la première à faire" "$(forge resume "$c" --read-only)" "étape suivante : 2. Skill review"
note "$c" "$me" 2
yield "$(stop "$me")"
expect_none "une étape en cours, celle de la note toujours à faire : aucune marque, la note périmée est retirée" gone
copy plugin-bloque
forge step "$c" block 3 "prérequis absent" >/dev/null
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "l'étape 3 bloquée, plus d'étape à faire : retirée" gone
copy plugin-sans-plan
rm "$c/docs/memoire/PLAN.md"
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "PLAN.md absent : retirée" gone
# The folder of the note is no longer a managed repository.
copy plugin-sans-etat
rm "$c/docs/memoire/ETAT.md"
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "le dossier de la note n'a plus de docs/memoire/ETAT.md : retirée" gone
copy plugin-disparu
rm -rf "$c"
note "$c" "$me" 3
yield "$(stop "$me")"
expect_none "le dossier de la note n'existe plus : retirée" gone
[[ ! -e $c ]] && pass "… et rien n'est créé à sa place" || fail "… et rien n'est créé à sa place"
note plugin-essai "$me" 3
yield "$(stop "$me")"
expect_none "la note nomme un dossier relatif : retirée" gone
note "" "$me" 3
yield "$(stop "$me")"
expect_none "la note ne nomme aucun dossier : retirée" gone
# A stale note is the session's own to remove: another session leaves it.
copy plugin-fini-ailleurs
note "$c" "$me" 2
yield "$(stop "$autre")"
expect_none "une note périmée, l'arrêt d'une autre session : elle reste" kept

echo "-- aucune marque pour une session claude -p ou du relais"
# Started from inside a session of the launcher, they carry its run folder, and are not the
# session the launcher would close.
note "$d" "$me" 3
yield "$(stop "$me")" PLUGIN_FORGE_RELAY=1
expect_none "PLUGIN_FORGE_RELAY=1 : une session du relais, aucune marque, la note reste" kept
for entry in sdk-cli sdk-ts sdk-py sdk; do
  yield "$(stop "$me")" "CLAUDE_CODE_ENTRYPOINT=$entry"
  expect_none "CLAUDE_CODE_ENTRYPOINT=$entry : une session claude -p, aucune marque, la note reste" kept
done
yield "$(stop "$me")" CLAUDE_CODE_ENTRYPOINT=sdk-cli PLUGIN_FORGE_RELAY=1
expect_none "une session claude -p du relais" kept
yield "$(stop "$me")" CLAUDE_CODE_ENTRYPOINT=cli
expect_mark "session interactive (CLAUDE_CODE_ENTRYPOINT=cli) : la marque" "$d" "$me" 3

echo "-- aucune marque pour un autre événement"
note "$d" "$me" 3
for event in SubagentStop StopFailure SessionEnd SessionStart UserPromptSubmit PreCompact Notification; do
  yield "$(stop "$me" "{\"hook_event_name\": \"$event\"}")"
  expect_none "événement $event, de la session de la note : aucune marque, la note reste" kept
done
yield "$(stop "$me" | jq -c 'del(.hook_event_name)')"
expect_none "une entrée sans événement" kept

echo "-- entrées illisibles : fail-open"
note "$d" "$me" 3
whole=$(stop "$me")
yield ''
expect_none "entrée vide" kept
yield 'ceci n est pas du JSON'
expect_none "entrée qui n'est pas du JSON" kept
yield "Stop $me"
expect_none "les mots sans le JSON" kept
yield "${whole:0:40}"
expect_none "JSON tronqué au milieu de l'identifiant de session" kept
yield "${whole%\}}"
expect_none "JSON tronqué avant sa dernière accolade : l'entrée n'est pas entière" kept
yield "${whole%%\"background_tasks\"*}\"background_tasks\":"
expect_none "JSON tronqué après « background_tasks »" kept
yield "${whole%%\"background_tasks\"*}\"background_tasks\":["
expect_none "JSON tronqué dans la liste des tâches" kept
yield "${whole#\{}"
expect_none "JSON sans son accolade ouvrante" kept
yield "[$whole]"
expect_none "une liste au lieu d'un objet" kept
yield "$(jq -c '.hook_event_name = ["Stop"]' <<<"$whole")"
expect_none "événement qui n'est pas un texte" kept
yield "$whole"
expect_mark "le contrôle mord : la même note, l'entrée entière : la marque" "$d" "$me" 3

echo "-- un script coupé : fail-open"
# On Stop, exit code 2 prevents the stop — and bash leaves a script it cannot parse to its end with
# code 2, a syntax error. Cut after any of its lines, the hook exits 0 and prints nothing on
# stdout: a broken copy on the disk never holds a session back. Each cut runs beside a tool that
# says the approval valid, on the input of the example: as far as it can go.
cut=$base/coupe
mkdir -p "$cut/hooks/scripts" "$cut/scripts"
cp "$base/seul/scripts/forge.sh" "$cut/scripts/forge.sh"
total=$(grep -c '' "$HOOK" 2>/dev/null)
held=''
for ((k = 1; k < ${total:-0}; k++)); do
  head -n "$k" "$HOOK" >"$cut/hooks/scripts/yield.sh"
  note "$d" "$me" 3
  run_hook "$cut/hooks/scripts/yield.sh" "$whole" "PLUGIN_FORGE_ATELIER=$atelier"
  [[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT ]] || held+="$k "
done
((${total:-0} > 60)) && same "coupé après n'importe laquelle de ses $((total - 1)) premières lignes, le hook sort en code 0, sans rien sur stdout" "$held" "" \
  || fail "coupé après n'importe laquelle de ses lignes, le hook sort en code 0, sans rien sur stdout" "script absent ou trop court : $total lignes"
cp "$HOOK" "$cut/hooks/scripts/yield.sh" 2>/dev/null
SCRIPT=$cut/hooks/scripts/yield.sh
note "$d" "$me" 3
yield "$whole"
expect_mark "le contrôle mord : entier, le même script pose la marque" "$d" "$me" 3
SCRIPT=""
# Without its guard, the script cut in the middle of a function does leave with code 2.
sed '/^trap .exit 0. EXIT$/d' "$HOOK" 2>/dev/null | sed '/^json_string() {$/q' >"$cut/hooks/scripts/yield.sh"
ko "le contrôle mord : la copie sans garde, coupée dans une fonction, ne passe pas bash -n" bash -n "$cut/hooks/scripts/yield.sh"
note "$d" "$me" 3
run_hook "$cut/hooks/scripts/yield.sh" "$whole" "PLUGIN_FORGE_ATELIER=$atelier"
same "le contrôle mord : … et sort en code 2, celui qui empêcherait l'arrêt" "$HOOK_STATUS" "2"

echo "-- chemin muet : les seuls builtins de bash"
# PATH is empty, and every command bash would look up there lands in the trap.
empty=$base/bin-vide
mkdir -p "$empty"
command_not_found_handle() { printf '%s\n' "$1" >>"$YIELD_TEST_LOOKUPS"; return 127; }
export -f command_not_found_handle
export YIELD_TEST_LOOKUPS=$base/commandes-cherchees
: >"$YIELD_TEST_LOOKUPS"
note "$d" "$me" 3
fire "$whole" "PATH=$empty"
expect_none "PATH vide, sans lanceur" kept
fire "$whole" "PATH=$empty" "PLUGIN_FORGE_ATELIER="
expect_none "PATH vide, PLUGIN_FORGE_ATELIER vide" kept
fire "$whole" "PATH=$empty" "PLUGIN_FORGE_ATELIER=$base/atelier-disparu"
expect_none "PATH vide, le dossier du lanceur n'existe pas" kept
fire "$whole" "PATH=$empty" "PLUGIN_FORGE_ATELIER=$vide"
expect_none "PATH vide, sous le lanceur, sans note de frontière" kept
yield "$whole" "PATH=$empty" PLUGIN_FORGE_RELAY=1
expect_none "PATH vide, une session du relais" kept
yield "$whole" "PATH=$empty" CLAUDE_CODE_ENTRYPOINT=sdk-cli
expect_none "PATH vide, une session claude -p" kept
yield "$(stop "$me" '{"hook_event_name": "SessionEnd"}')" "PATH=$empty"
expect_none "PATH vide, un autre événement" kept
yield "$(stop "$autre")" "PATH=$empty"
expect_none "PATH vide, l'arrêt d'une autre session" kept
yield "$(stop "$me" "{\"background_tasks\": [$task]}")" "PATH=$empty"
expect_none "PATH vide, une tâche d'arrière-plan en cours" kept
yield "$(stop "$me" "{\"session_crons\": [$cron]}")" "PATH=$empty"
expect_none "PATH vide, un cron de session" kept
same "chemin muet : aucune commande cherchée" "$(<"$YIELD_TEST_LOOKUPS")" ""
# The trace of the same runs: no command substitution (++), no command run by its path (+ /…).
# The hook sends its own stderr nowhere: the trace goes out through a descriptor of its own.
for case in "sans lanceur||" "sous le lanceur, sans note|$vide|" "un autre événement|$atelier|{\"hook_event_name\": \"SessionEnd\"}" \
  "une autre session|$atelier|{\"session_id\": \"$autre\"}" "une tâche d'arrière-plan|$atelier|{\"background_tasks\": [$task]}"; do
  IFS='|' read -r label folder more <<<"$case"
  trace=$(printf '%s' "$(stop "$me" "$more")" | env ${folder:+"PLUGIN_FORGE_ATELIER=$folder"} "PATH=$empty" BASH_XTRACEFD=9 PS4='+ ' "$BASH" -x "$HOOK" 9>&1 >/dev/null 2>&1)
  if [[ $trace == '+ '* ]] && ! grep -qE '^\+\+|^\+ /' <<<"$trace"; then pass "$label : ni sous-shell ni sous-processus"
  else fail "$label : ni sous-shell ni sous-processus" "trace : ${trace:0:400}"; fi
done
# Without the launcher, without a note, in a session of the relay, the input is not even read.
for case in "sans lanceur||" "sous le lanceur, sans note|$vide|" "une session du relais|$atelier|PLUGIN_FORGE_RELAY=1" \
  "une session claude -p|$atelier|CLAUDE_CODE_ENTRYPOINT=sdk-cli"; do
  IFS='|' read -r label folder more <<<"$case"
  trace=$(printf '%s' "$whole" | env ${folder:+"PLUGIN_FORGE_ATELIER=$folder"} ${more:+"$more"} BASH_XTRACEFD=9 PS4='+ ' "$BASH" -x "$HOOK" 9>&1 >/dev/null 2>&1)
  if [[ $trace == '+ '* && $trace != *'read '* ]]; then pass "$label : l'entrée n'est pas lue"
  else fail "$label : l'entrée n'est pas lue" "trace : ${trace:0:400}"; fi
done
same "… et la note n'a pas bougé" "$(shown "$FRONTIER")" "$NOTED"
# Beyond the mute path the same trap sees the tool look for its commands: it proves the trap bites.
yield "$whole" "PATH=$empty"
[[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT && -z $HOOK_STDERR && ! -e $MARK ]] && pass "PATH vide, au-delà du chemin muet : l'outil ne peut pas tourner, aucune marque, silence" \
  || fail "PATH vide, au-delà du chemin muet : l'outil ne peut pas tourner, aucune marque, silence" "exit $HOOK_STATUS ; ${HOOK_STDERR:0:200}"
[[ -s $YIELD_TEST_LOOKUPS ]] && pass "le piège mord : au-delà du chemin muet, l'outil cherche ses commandes" \
  || fail "le piège mord : au-delà du chemin muet, l'outil cherche ses commandes"
unset -f command_not_found_handle
unset YIELD_TEST_LOOKUPS

echo "-- sans jq"
# Everything the hook and `forge.sh accord` run, and no jq: the hook reads its input by bash alone.
nojq=$base/bin-sans-jq
mkdir -p "$nojq"
for tool in git sed awk grep head tail tr cut cat sort uniq seq wc date dirname rm mv; do ln -s "$(command -v "$tool")" "$nojq/$tool"; done
note "$d" "$me" 3
yield "$whole" "PATH=$nojq"
expect_mark "jq absent : la marque" "$d" "$me" 3

echo "-- rien n'est écrit que les deux fichiers du dossier du lanceur"
mkdir -p "$base/tmp-du-hook"
note "$d" "$me" 3
yield "$whole" "TMPDIR=$base/tmp-du-hook" "HOME=$base/user-home"
expect_mark "avec un dossier temporaire et un dossier personnel à lui : la marque" "$d" "$me" 3
same "le dossier du lanceur ne porte que la marque : aucun fichier temporaire n'y reste" "$(ls -A "$atelier")" "releve"
same "rien ne reste dans le dossier temporaire" "$(ls -A "$base/tmp-du-hook")" ""
[[ ! -e $base/user-home ]] && pass "rien n'est créé dans le dossier personnel" || fail "rien n'est créé dans le dossier personnel"
same "rien n'est écrit là d'où le hook est lancé" "$(ls -A "$other")" ""
same "de bout en bout, le dépôt géré est le même, octet pour octet" "$(snapshot "$d")" "$before"
same "… et rien n'y a été touché, ni dans docs/memoire/ ni sous .git" "$(find "$d" -newer "$marker")" ""
# A run folder the hook cannot write in: no mark, the note stays, and the stop is not held back.
locked=$base/atelier-fige
mkdir -p "$locked"
printf '%s\n%s\n%s\n' "$d" "$me" 3 >"$locked/frontiere"
chmod 555 "$locked"
if (: >"$locked/essai-d-ecriture") 2>/dev/null; then
  rm -f "$locked/essai-d-ecriture"
  skip "dossier du lanceur impossible à écrire" "ce compte écrit partout, les droits n'y font rien"
else
  fire "$whole" "PLUGIN_FORGE_ATELIER=$locked"
  [[ $HOOK_STATUS == 0 && -z $HOOK_STDOUT && -z $HOOK_STDERR && $(ls -A "$locked") == frontiere ]] \
    && pass "dossier du lanceur impossible à écrire : aucune marque, la note reste, silence, sortie 0" \
    || fail "dossier du lanceur impossible à écrire : aucune marque, la note reste, silence, sortie 0" "exit $HOOK_STATUS ; $(ls -A "$locked" | tr '\n' ' ') ; ${HOOK_STDERR:0:200}"
fi
chmod 755 "$locked"
# The step the mark names is the one the takeover gives the fresh session, in the folder it names.
copy plugin-releve
has "l'étape que la marque nomme est celle que donne la relève" "$(forge takeover "$c" 2>&1 | head -n 1)" "relève — consigne de l'étape 3"

echo "-- jamais un blocage, jamais un mot"
((RUNS >= 100)) && pass "le hook a tourné $RUNS fois sur des entrées simulées" || fail "le hook a tourné sur des entrées simulées" "$RUNS passages seulement"
same "sur ces $RUNS passages : toujours la sortie 0, jamais rien sur stdout ni sur stderr" "$LOUD" ""

echo "-- latence du chemin muet"
once() { printf '%s' "$1" | "$BASH" "$HOOK"; }
once_launched() { printf '%s' "$1" | PLUGIN_FORGE_ATELIER=$2 "$BASH" "$HOOK"; }
# The same with the input in a file, sent through a pipe as the platform sends it: for a long
# input, the printf of this suite would cost more than the hook it measures.
piped() { cat "$1" | "$BASH" "$HOOK"; }
piped_launched() { cat "$1" | PLUGIN_FORGE_ATELIER=$2 "$BASH" "$HOOK"; }
# latency <label> <input, or the file that holds it> [run folder]
latency() {
  local ms run=once
  [[ ! -f $2 ]] || run=piped
  if [[ -n ${3:-} ]]; then ms=$(median_ms 15 "${run}_launched" "$2" "$3"); else ms=$(median_ms 15 "$run" "$2"); fi
  if [[ -f $HOOK ]] && ((ms < 10)); then pass "médiane ${ms} ms < 10 ms : $1"; else fail "médiane sous 10 ms : $1" "mesuré ${ms} ms"; fi
}
# The last message of a session can be long, and bash reads a pipe one byte at a time: without the
# launcher, or without a note, the hook does not read its input, whatever it weighs.
long=$base/entree-longue.json
printf 'é%.0s' {1..100000} >"$base/message-long.txt"
stop "$me" | jq -c --rawfile t "$base/message-long.txt" '.last_assistant_message = $t' >"$long"
same "l'entrée longue pèse plus de 200 000 octets" "$( (($(wc -c <"$long") > 200000)) && echo oui)" "oui"
reading() { cat "$long" | "$BASH" -c 'IFS= read -r -d "" input || true'; }
slow=$(median_ms 5 reading)
((slow >= 10)) && pass "le contrôle mord : lire cette entrée coûterait à elle seule ${slow} ms" \
  || fail "le contrôle mord : lire cette entrée coûterait à elle seule plus de 10 ms" "mesuré ${slow} ms"
note "$d" "$me" 3
latency "Stop sans lanceur" "$whole"
latency "Stop sans lanceur, un dernier message de 200 000 octets" "$long"
latency "Stop sans lanceur, depuis le dépôt géré" "$(stop "$me" "$(jq -nc --arg d "$d" '{cwd: $d}')")"
latency "Stop sous le lanceur, sans note de frontière" "$whole" "$vide"
latency "Stop sous le lanceur, sans note de frontière, un dernier message de 200 000 octets" "$long" "$vide"
latency "un autre événement, sous le lanceur, la note présente" "$(stop "$me" '{"hook_event_name": "SessionEnd"}')" "$atelier"
latency "Stop d'une autre session, sous le lanceur, la note présente" "$(stop "$autre")" "$atelier"
same "la note n'a pas bougé pendant la mesure" "$(shown "$FRONTIER")" "$NOTED"
finish
