#!/usr/bin/env bash
# forge.sh add resume: the context mechanisms of a GENERATED plugin (acceptance criterion d of the
# context). A throwaway plugin is created end to end the way a session that cannot ask does it —
# cadrage on hypotheses, plan, scaffold, a skill, a usage memory — then receives the kind
# « resume », test first: the test of the hook seen red, then the SessionStart hook that gives the
# usage state back to a fresh session, its entry in hooks/hooks.json and the switch rule in the
# skill. Simulated sessions prove it: silence without a state, the state in the hook's output once
# the state script wrote one, for every source and for both scopes; bounded, fail-open, on bash
# builtins alone, nothing written. The plugin then passes the model's check, the strict
# validation and its own suite, at the same always-on cost; a plugin for a single gesture carries
# none of this. Nothing of the machine is read or written: every call gets a temporary home.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/components-form.sh"
. "$PLUGIN_ROOT/tests/usage-form.sh"
SUITE="reprise et bascule dans un plugin généré"
isolate
d=$TMP/plugin-essai; m=$d/docs/memoire; journal=$m/JOURNAL.md
user_home=$TMP/user-home data=$TMP/donnees project=$TMP/projet other=$TMP/ailleurs
empty=$TMP/bin-vide
mkdir -p "$user_home" "$project/src" "$other" "$empty"
# Without a cwd in its input a hook falls back on the folder it runs from: never a real project.
cd "$other" || exit 2
present() { local f; for f in "${@:2}"; do [[ -s $d/$f ]] && pass "$1 : $f écrit" || fail "$1 : $f écrit"; done; }
tree() { (cd "$1" && find . -type f -exec sha256sum {} + | sort | sha256sum); }
# snapshot <dir>: every file with its checksum, and every path: what a write would change.
snapshot() { (cd "$1" && find . -type f -exec cksum {} + | sort -k 3 && find . | sort); }
# The state scripts under test, each in the home and the project of the test.
st() { env HOME="$user_home" XDG_DATA_HOME="$data" USAGE_TODAY=2026-01-15 bash "$d/scripts/etat.sh" "$@"; }
sp() { env HOME="$user_home" XDG_DATA_HOME="$data" CLAUDE_PROJECT_DIR="$project" USAGE_TODAY=2026-01-15 bash "$d/scripts/chantier.sh" "$@"; }
# session <source> <cwd>: a SessionStart input, as the platform gives it.
session() {
  jq -nc --arg s "$1" --arg d "$2" '{session_id: "test", transcript_path: "/work/test.jsonl", cwd: $d,
    hook_event_name: "SessionStart", source: $s, model: "claude-test"}'
}
# hook <script> <input> [env options, then assignments]: the hook, in the home of the test.
hook() { run_hook "$1" "$2" "${@:3}" "HOME=$user_home" "XDG_DATA_HOME=$data"; }
# expect_state <label> <state file>: exit 0, nothing on stderr, one header line, then the state
# as it is on the disk.
expect_state() {
  if [[ $HOOK_STATUS == 0 && -z $HOOK_STDERR && -s $2 && $(tail -n +2 <<<"$HOOK_STDOUT") == "$(cat "$2")" ]]; then pass "$1"
  else fail "$1" "attendu une ligne d'en-tête puis l'état, sortie 0 ; obtenu exit $HOOK_STATUS ; stdout : ${HOOK_STDOUT:0:200} ; stderr : ${HOOK_STDERR:0:200}"; fi
}
# expect_bounded <label>: an output of 9,700 bytes and 104 lines at most, cut between two characters.
expect_bounded() {
  local LC_ALL=C lines
  lines=$(grep -c '' <<<"$HOOK_STDOUT")
  if [[ $HOOK_STATUS == 0 && -n $HOOK_STDOUT ]] && ((${#HOOK_STDOUT} <= 9700 && lines <= 104)) \
    && jq -e -Rs 'contains("\ufffd") | not' <<<"$HOOK_STDOUT" >/dev/null 2>&1; then pass "$1"
  else fail "$1" "attendu 9 700 octets et 104 lignes au plus, sans caractère coupé ; obtenu exit $HOOK_STATUS, ${#HOOK_STDOUT} octets, $lines lignes"; fi
}
# key_rules <SKILL.md>: the section of the key rules, the first of the body.
key_rules() { awk '/^#+ / { inside = ($0 ~ /^##? (Key rules|Règles clés)/) } inside' "$1" 2>/dev/null; }

echo "-- un plugin d'essai, créé de bout en bout en mode hypothèses"
mkdir -p "$d"
forge memory-init "$d" créer plugin-essai >/dev/null
forge cadrage-set "$d" besoin dit "suivre un chantier de migration d'une session à l'autre" >/dev/null
forge cadrage-set "$d" nom proposé plugin-essai >/dev/null
ok "cadrage-assume : les lignes restantes deviennent des hypothèses" forge cadrage-assume "$d" \
  "phrases déclencheuses=« reprends le chantier »" "phrases proches à ne pas déclencher=« ouvre un chantier »" \
  "critères de succès=une session neuve reprend le chantier sans rien redemander" \
  "composants=skill suivi ; usage-memory etat (user) ; resume reprise"
forge state "$d" phase=plan >/dev/null
forge plan-add "$d" "Charpente" "un plugin chargeable" ".claude-plugin/plugin.json, tests/" "tests/static/test_manifest.sh" "bash tests/run-all.sh" "feat: charpente du plugin" >/dev/null
forge plan-add "$d" "Skill suivi" "suivre un chantier" "skills/suivi/SKILL.md" "tests/static/test_skill_suivi.sh" "bash tests/run-all.sh" "feat: skill suivi" >/dev/null
forge plan-add "$d" "État du chantier" "tenir l'état d'un chantier" "scripts/etat.sh" "tests/integration/test_usage_etat.sh" "bash tests/run-all.sh" "feat: état du chantier" >/dev/null
forge plan-add "$d" "Reprise du chantier" "rendre l'état à une session neuve" "hooks/scripts/reprise.sh" "tests/hooks/test_reprise.sh" "bash tests/run-all.sh" "feat: reprise du chantier" >/dev/null
forge plan-note "$d" hypothèse "session sans question : cadrage sur hypothèses, rien n'est commité ni poussé" >/dev/null
ko "sans question, l'accord reste en attente" forge accord "$d"
forge state "$d" phase=travail >/dev/null
ko "étape 1, rouge : le test du manifeste avant la charpente" forge run "$d" 1 -- bash tests/static/test_manifest.sh
ok "scaffold garde la mémoire déjà écrite" forge scaffold "$d" plugin-essai "Suit un chantier de migration d'une session à l'autre."
ok "étape 1, vert" forge run "$d" 1 -- bash tests/static/test_manifest.sh
ok "étape 1 faite" forge step "$d" done 1
ok "étape 2 : add skill, test vu rouge puis vert" forge add "$d" skill suivi --step 2 \
  --description 'Follow a migration job from one session to the next, when Soon says "reprends le chantier". Not for opening a new job.' \
  --phrase "reprends le chantier" --near "ouvre un chantier" --rule "Read the whole migration before judging it."
ok "étape 2 faite" forge step "$d" done 2
ok "étape 3 : add usage-memory, test vu rouge puis vert" forge add "$d" usage-memory etat --scope user --step 3
ok "étape 3 faite" forge step "$d" done 3
# A hook of another event, with its logic: what hooks.json already holds must stay.
ok "add hook, un autre événement" forge add "$d" hook note-ecriture --event PostToolUse --matcher "Write|Edit" --mode open \
  --catch '{"file_path": "/work/proj/schema.sql"}' --pass '{"file_path": "/work/proj/README.md"}'
printf '#!/usr/bin/env bash\n# PostToolUse hook note-ecriture.\n# Fail-open: a crash never blocks.\nIFS= read -r -d "" input\n[[ $input == *.sql* ]] || exit 0\necho "Un fichier SQL a changé : relis la migration." >&2\nexit 2\n' >"$d/hooks/scripts/note-ecriture.sh"
ok "add script" forge add "$d" script rapport --description "Prints the report."
sed -i -E 's/^À compléter : ce que fait le plugin.*/Demande « reprends le chantier » : le skill suivi relit l’état du chantier et reprend où il en est./; s/^À compléter : ce que les hooks.*/Le hook note-ecriture signale un fichier SQL modifié ; il ne lit que le chemin du fichier./' "$d/README.md"
skill=$d/skills/suivi/SKILL.md
description=$(fm_value "$skill" description)
rules_before=$(key_rules "$skill")

echo "-- la sorte resume : refus"
ok "kinds donne la table des sortes" forge kinds
has "kinds nomme resume" $'\n'"$OUT" $'\n'"resume — "
has "kinds dit quand la proposer : un travail sur plusieurs sessions" "$(grep '^resume — ' <<<"$OUT")" "sessions"
has "kinds dit son coût : aucun token permanent" "$(grep '^resume — ' <<<"$OUT")" "aucun token"
before=$(tree "$d")
ko "refus sans --skill" forge add "$d" resume reprise --memory etat
has "le refus nomme --skill" "$OUT" "--skill"
ko "refus d'un skill inconnu" forge add "$d" resume reprise --memory etat --skill absent
has "le refus nomme le skill" "$OUT" "absent"
ko "refus d'une mémoire inconnue" forge add "$d" resume reprise --memory absente --skill suivi
has "le refus nomme la mémoire" "$OUT" "absente"
has "… et celles que le plugin tient" "$OUT" "etat"
ko "refus d'un script qui n'est pas un script d'état" forge add "$d" resume reprise --memory rapport --skill suivi
has "le refus dit ce qui manque : une mémoire à l'usage" "$OUT" "mémoire à l'usage"
ko "refus d'un nom hors kebab-case" forge add "$d" resume Reprise_Chantier --memory etat --skill suivi
ko "refus d'un nom pris par un autre hook" forge add "$d" resume note-ecriture --memory etat --skill suivi
has "le refus dit que le script existe" "$OUT" "existe déjà"
ko "refus d'une option inconnue" forge add "$d" resume reprise --memory etat --skill suivi --couleur rouge
ko "refus hors d'un plugin" forge add "$TMP" resume reprise --memory etat --skill suivi
same "un refus n'écrit rien" "$(tree "$d")" "$before"
# The rule goes under the key rules of the skill: a skill without that section is refused. A
# heading of that name inside a code block is not the section.
cp "$skill" "$TMP/SKILL-garde.md"
sed -i 's/^## Key rules$/## Rules/' "$skill"
printf '\n```\n## Key rules\n```\n' >>"$skill"
before=$(tree "$d")
ko "refus d'un skill sans section de règles clés" forge add "$d" resume reprise --memory etat --skill suivi
has "le refus nomme la section attendue" "$OUT" "Key rules"
same "ce refus n'écrit rien non plus" "$(tree "$d")" "$before"
cp "$TMP/SKILL-garde.md" "$skill"
rm -f "$TMP/SKILL-garde.md"
# Without a usage memory there is no state to give back: the kind is refused, nothing written.
s=$TMP/plugin-simple
forge scaffold "$s" plugin-simple "Un geste unique." >/dev/null 2>&1
ok "un plugin à geste unique : add skill" forge add "$s" skill relis \
  --description 'Review one SQL migration when Soon says "relis cette migration". Not for writing a migration.' \
  --phrase "relis cette migration" --near "écris une migration"
before=$(tree "$s")
ko "refus sans mémoire à l'usage dans le plugin" forge add "$s" resume reprise --skill relis
has "le refus nomme la sorte à poser d'abord" "$OUT" "usage-memory"
ko "refus sans mémoire à l'usage, même nommée" forge add "$s" resume reprise --memory etat --skill relis
same "ces refus n'écrivent rien" "$(tree "$s")" "$before"

echo "-- add resume : le test d'abord, vu rouge, puis le hook"
if command -v claude >/dev/null 2>&1; then cost_before=$(forge cost "$d" 2>&1); else cost_before=""; fi
ok "étape 4 : add resume" forge add "$d" resume reprise --memory etat --skill suivi --step 4
added=$OUT
has "le test du hook est écrit d'abord et vu rouge" "$added" "rouge : bash tests/hooks/test_reprise.sh"
has "puis vert, une fois le hook écrit" "$added" "vert : bash tests/hooks/test_reprise.sh"
has "add annonce le coût : aucun token permanent" "$added" "coût : aucun token"
has "add dit que le hook s'exécute à chaque démarrage de session" "$added" "démarrage de session"
has "add nomme le skill qui reçoit la règle" "$added" "suivi"
steps=$(awk -F ' [|] ' '$2 == 4 { printf "%s ", ($4 == 0 ? "vert" : "rouge") }' "$journal")
same "journal de l'étape 4 : rouge puis vert" "$steps" "rouge vert "
ok "step done accepte l'étape : test vu rouge puis vert" forge step "$d" done 4
present resume hooks/scripts/reprise.sh tests/hooks/test_reprise.sh hooks/hooks.json
h=$d/hooks/scripts/reprise.sh
entry='{type: "command", command: "bash", args: ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/reprise.sh"], timeout: 10, onFailure: "continue"}'
ok "hooks.json : le hook sur SessionStart, toutes les sources, forme exec, fail-open" jq -e "
  .hooks.SessionStart == [{matcher: \"startup|resume|clear|compact|fork\", hooks: [$entry]}]" "$d/hooks/hooks.json"
ok "hooks.json : ce qui s'y trouvait reste" jq -e '(.hooks | keys) == ["PostToolUse", "SessionStart"]
  and .hooks.PostToolUse == [{matcher: "Write|Edit", hooks: [{type: "command", command: "bash",
    args: ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/note-ecriture.sh"], timeout: 10, onFailure: "continue"}]}]' "$d/hooks/hooks.json"
same "le hook : shebang portable" "$(head -n 1 "$h" 2>/dev/null)" '#!/usr/bin/env bash'
same "le hook : son marqueur en deuxième ligne — la mémoire rendue, le skill qui porte la règle" "$(sed -n 2p "$h" 2>/dev/null)" \
  "# usage-resume: memory=etat skill=suivi"
ok "le hook : déclaré fail-open" grep -q '^# Fail-open' "$h"
ok "le hook : bash -n" bash -n "$h"
if [[ -f $h ]] && ! grep -v '^[[:space:]]*#' "$h" | grep -qE 'exit +[1-9]'; then pass "le hook : aucune sortie autre que 0, il ne bloque jamais une session"
else fail "le hook : aucune sortie autre que 0, il ne bloque jamais une session"; fi
has "le hook suit la règle de chemin du script d'état, telle quelle" "$(cat "$h" 2>/dev/null)" "$(grep '^STATE_FILE=' "$d/scripts/etat.sh")"
has "README : le hook est dit sous Sécurité" "$(awk '/^## /{ inside = ($0 == "## Sécurité") } inside' "$d/README.md")" "hooks/scripts/reprise.sh"

echo "-- la règle de bascule dans le skill"
rules=$(key_rules "$skill")
rule=$(grep -F 'hooks/scripts/reprise.sh' <<<"$rules")
same "la règle est ajoutée une fois, sous les règles clés" "$(grep -cF 'hooks/scripts/reprise.sh' "$skill")" "1"
[[ -n $rule ]] && pass "… dans la section des règles clés, pas ailleurs" || fail "… dans la section des règles clés, pas ailleurs"
same "les règles déjà là restent, la nouvelle vient après" "$(head -n "$(grep -c '' <<<"$rules_before")" <<<"$rules" | grep -v '^$')" "$(grep -v '^$' <<<"$rules_before")"
has "elle garde la forme de la liste : une puce comme les autres" "$rule" "- **"
has "règle : le script d'état, cité par le dossier du plugin" "$rule" '`bash "${CLAUDE_PLUGIN_ROOT}/scripts/etat.sh"`'
has "règle : le script fait foi" "$rule" "fait foi"
has "règle : le lire d'abord (show)" "$rule" '`show`'
has "règle : consigner chaque fait dès qu'il tombe (set)" "$rule" '`set <clé> <valeur>`'
has "règle : ne jamais redemander ce qu'il consigne" "$rule" "ne redemande jamais"
has "règle : une unité de travail par contexte" "$rule" "une unité par contexte"
has "règle : l'état est écrit à la fin de chaque unité" "$rule" "à la fin de chaque unité"
has "règle : l'unité suivante va à un sous-agent neuf" "$rule" "sous-agent neuf"
has "règle : après une compaction ou dans une session neuve, le hook rend l'état" "$rule" "compaction"
lacks "portée user : la règle ne passe pas le dossier du projet" "$rule" "CLAUDE_PROJECT_DIR"
same "la règle est dans le corps : la description n'a pas bougé" "$(fm_value "$skill" description)" "$description"
same "le corps garde ses sections : les règles clés en tête, puis les étapes" "$(grep '^## ' "$skill" | tr '\n' ' ')" "## Key rules ## Steps "
ok "le test généré du skill reste vert" bash "$d/tests/static/test_skill_suivi.sh"

echo "-- sessions simulées, portée user : silence sans état"
file=$data/plugin-essai/etat.md
same "le hook lit le fichier que le script d'état écrit" "$(st path)" "$file"
before=$(snapshot "$TMP")
for source in startup resume clear compact fork; do
  hook "$h" "$(session "$source" "$project")"
  expect_silent_allow "sans état, source $source : silence, sortie 0"
done
# PATH is empty, and every command bash would look up there lands in the trap.
command_not_found_handle() { printf '%s\n' "$1" >>"$CONTEXT_TEST_LOOKUPS"; return 127; }
export -f command_not_found_handle
export CONTEXT_TEST_LOOKUPS=$TMP/commandes-cherchees
: >"$CONTEXT_TEST_LOOKUPS"
PATH=$empty "$BASH" -c 'programme-absent' >/dev/null 2>&1
same "le piège mord : une commande cherchée y tombe" "$(<"$CONTEXT_TEST_LOOKUPS")" "programme-absent"
: >"$CONTEXT_TEST_LOOKUPS"
hook "$h" "$(session startup "$project")" "PATH=$empty"
expect_silent_allow "sans état, PATH vide : silence"
same "sans état : aucune commande cherchée, les seuls builtins de bash" "$(<"$CONTEXT_TEST_LOOKUPS")" ""
# The trace of the same run: no command substitution (++), no command run by its path (+ /…).
trace=$(printf '%s' "$(session startup "$project")" | HOME=$user_home XDG_DATA_HOME=$data PATH=$empty PS4='+ ' "$BASH" -x "$h" 2>&1 >/dev/null)
if [[ $trace == '+ '* ]] && ! grep -qE '^\+\+|^\+ /' <<<"$trace"; then pass "sans état : ni sous-shell ni sous-processus"
else fail "sans état : ni sous-shell ni sous-processus" "trace : ${trace:0:400}"; fi
rm -f "$CONTEXT_TEST_LOOKUPS"
same "sans état : rien n'est écrit, nulle part" "$(snapshot "$TMP")" "$before"

echo "-- sessions simulées, portée user : l'état est rendu"
ok "set écrit l'état" st set étape "relire la migration 3"
ok "set, une seconde clé" st set branche feat/migration-3
hook "$h" "$(session startup "$project")"
expect_status "startup : sortie 0" 0
same "startup : rien sur stderr" "$HOOK_STDERR" ""
point=$HOOK_STDOUT
[[ -n $point && $point != '{'* ]] && pass "startup : du texte simple, que la plateforme ajoute au contexte" \
  || fail "startup : du texte simple, que la plateforme ajoute au contexte" "obtenu : ${point:0:200}"
expect_state "startup : une ligne d'en-tête, puis l'état tel qu'il est sur le disque" "$file"
has "l'état est dans la sortie du hook" "$point" "- étape : relire la migration 3 — 2026-01-15"
has "… toutes ses lignes" "$point" "- branche : feat/migration-3 — 2026-01-15"
has "… celui que donne le script d'état, tel quel" "$point" "$(st show)"
header=$(head -n 1 <<<"$point")
has "en-tête : le plugin" "$header" "plugin-essai — "
has "en-tête : le fichier d'état" "$header" "$file"
has "en-tête : l'état fait foi" "$header" "fait foi"
has "en-tête : rien de consigné n'est redemandé" "$header" "sans redemander"
has "en-tête : la commande qui consigne un fait, par son chemin entier" "$header" "bash \"$d/scripts/etat.sh\" set "
has "en-tête : le skill qui porte les règles" "$header" "plugin-essai:suivi"
lacks "l'état arrive sans question" "$point" "?"
for source in resume clear compact fork; do
  hook "$h" "$(session "$source" "$project")"
  [[ $HOOK_STATUS == 0 && -z $HOOK_STDERR && -n $point && $HOOK_STDOUT == "$point" ]] && pass "source $source : le même état, sortie 0" \
    || fail "source $source : le même état, sortie 0" "exit $HOOK_STATUS ; stdout : ${HOOK_STDOUT:0:200}"
done
hook "$h" "$(session startup "$other")"
same "portée user : le même état, quel que soit le dossier de la session" "$HOOK_STDOUT" "$point"
# A fresh session knows nothing but the disk: no variable of this suite reaches the hook.
run_hook "$h" "$(session startup "$project")" -i "PATH=$PATH" "HOME=$user_home" "XDG_DATA_HOME=$data"
same "une session neuve, sans rien de cette suite : le même état" "$HOOK_STDOUT" "$point"
export CONTEXT_TEST_LOOKUPS=$TMP/commandes-cherchees
: >"$CONTEXT_TEST_LOOKUPS"
hook "$h" "$(session compact "$project")" "PATH=$empty"
same "avec un état, PATH vide : le même état" "$HOOK_STDOUT" "$point"
same "avec un état : aucune commande cherchée non plus" "$(<"$CONTEXT_TEST_LOOKUPS")" ""
rm -f "$CONTEXT_TEST_LOOKUPS"
unset -f command_not_found_handle
unset CONTEXT_TEST_LOOKUPS
# Without XDG_DATA_HOME the state lives under ~/.local/share: the hook follows the script.
env -u XDG_DATA_HOME HOME="$user_home" USAGE_TODAY=2026-01-15 bash "$d/scripts/etat.sh" set étape "sous le dossier personnel" >/dev/null 2>&1
run_hook "$h" "$(session startup "$project")" -u XDG_DATA_HOME "HOME=$user_home"
expect_state "sans XDG_DATA_HOME : l'état sous ~/.local/share" "$user_home/.local/share/plugin-essai/etat.md"
has "… et pas l'autre" "$HOOK_STDOUT" "- étape : sous le dossier personnel"

echo "-- entrées illisibles : fail-open"
hook "$h" ''
same "entrée vide : lue comme une session qui démarre, l'état est rendu" "$HOOK_STDOUT" "$point"
hook "$h" 'ceci n est pas du JSON'
expect_status "entrée qui n'est pas du JSON : sortie 0" 0
same "… rien sur stderr" "$HOOK_STDERR" ""
hook "$h" '{"hook_event_name": "SessionStart", "source": "startup", "cwd": "'"$project"
expect_status "JSON tronqué : sortie 0" 0
hook "$h" '{"hook_event_name": ["SessionStart"], "cwd": 42}'
expect_status "événement et cwd qui ne sont pas des textes : sortie 0" 0
hook "$h" "$(jq -nc --arg d "$project" '{hook_event_name: "Stop", cwd: $d}')"
expect_silent_allow "un autre événement : silence"
cp "$file" "$TMP/etat-garde.md"
ok "forget retire les clés" bash -c 'for key in étape branche; do env HOME="$1" XDG_DATA_HOME="$2" bash "$3" forget "$key" || exit 1; done' _ "$user_home" "$data" "$d/scripts/etat.sh"
same "il ne reste que le titre" "$(cat "$file")" "# plugin-essai — etat"
hook "$h" "$(session startup "$project")"
expect_silent_allow "un état sans aucune ligne : silence"
: >"$file"
hook "$h" "$(session startup "$project")"
expect_silent_allow "un fichier d'état vide : silence"
cp "$TMP/etat-garde.md" "$file"
chmod 000 "$file"
if [[ -r $file ]]; then skip "fichier d'état illisible" "ce compte lit tout, les droits n'y font rien"
else
  hook "$h" "$(session startup "$project")"
  expect_silent_allow "fichier d'état illisible : silence"
fi
chmod 644 "$file"

echo "-- sortie bornée"
# An in-form state at its bounds goes through whole: 40 lines, 8,000 bytes.
long=$(printf 'é%.0s' {1..300})
for i in $(seq 1 45); do st set "longue-$i" "$long" 2>/dev/null; done
same "un état à ses bornes reste en forme" "$(usage_form_errors "$file" 40)" ""
hook "$h" "$(session startup "$project")"
expect_state "un état à ses bornes est rendu en entier" "$file"
expect_bounded "… dans la borne de la sortie"
lacks "… sans coupe" "$HOOK_STDOUT" "coupé ici"
# A state file far beyond its form: lines and bytes are capped all the same, the cut is said.
cp "$file" "$TMP/etat-borne.md"
euros=$(printf '€%.0s' {1..40})
{ printf '# plugin-essai — etat\n\n'; for n in {1..400}; do printf -- '- clé %d : %s — 2026-01-15\n' "$n" "$euros"; done; } >"$file"
hook "$h" "$(session startup "$project")"
expect_bounded "fichier d'état démesuré : sortie bornée"
has "fichier démesuré : le début de l'état est là" "$HOOK_STDOUT" "- clé 1 : $euros — 2026-01-15"
has "fichier démesuré : la coupe est dite" "$(tail -n 1 <<<"$HOOK_STDOUT")" "coupé ici"
has "fichier démesuré : la coupe renvoie au script d'état" "$(tail -n 1 <<<"$HOOK_STDOUT")" "bash \"$d/scripts/etat.sh\" check"
# One oversized line, from an even then an odd offset: a cut counted in bytes would fall inside a
# two-byte character at least once.
for shift in "" x; do
  printf '# plugin-essai — etat\n\n- longue : %s%s — 2026-01-15\n- suivante : là — 2026-01-15\n' "$shift" "$(printf 'é%.0s' {1..10000})" >"$file"
  hook "$h" "$(session startup "$project")"
  expect_bounded "ligne démesurée${shift:+, décalée d'un octet} : sortie bornée"
  has "ligne démesurée${shift:+, décalée d'un octet} : son début est là, la coupe est dite" "$HOOK_STDOUT" "- longue : ${shift}ééé"
  has "ligne démesurée${shift:+, décalée d'un octet} : coupée entre deux caractères" "$HOOK_STDOUT" "é…"
  has "ligne démesurée${shift:+, décalée d'un octet} : la ligne suivante reste" "$HOOK_STDOUT" "- suivante : là — 2026-01-15"
done
# Lines that run past what the hook reads of the file: what it did not read is not printed, and
# the cut is said all the same.
{ printf '# plugin-essai — etat\n\n'; for n in 1 2 3 4; do printf -- '- longue-%d : %s — 2026-01-15\n' "$n" "$(printf 'é%.0s' {1..10000})"; done
  printf -- '- dernière : là — 2026-01-15\n'; } >"$file"
hook "$h" "$(session startup "$project")"
expect_bounded "fichier au-delà de ce que le hook en lit : sortie bornée"
has "… son début est là" "$HOOK_STDOUT" "- longue-1 : ééé"
lacks "… la ligne qu'il n'a pas lue n'y est pas" "$HOOK_STDOUT" "- dernière"
has "… et la coupe est dite" "$(tail -n 1 <<<"$HOOK_STDOUT")" "coupé ici"
cp "$TMP/etat-garde.md" "$file"

echo "-- rien n'est écrit"
before=$(snapshot "$TMP")
mkdir -p "$TMP/tmp-du-hook"
before_plugin=$(tree "$d")
for source in startup resume clear compact fork; do
  hook "$h" "$(session "$source" "$project")" "TMPDIR=$TMP/tmp-du-hook"
done
same "rien ne reste dans le dossier temporaire" "$(ls -A "$TMP/tmp-du-hook")" ""
rmdir "$TMP/tmp-du-hook"
same "l'état, le projet et le dossier personnel sont les mêmes, octet pour octet" "$(snapshot "$TMP")" "$before"
same "rien n'est écrit dans le dossier du plugin" "$(tree "$d")" "$before_plugin"

echo "-- le test généré prouve quelque chose : rouge sur un plugin faussé"
ok "le test généré du hook est vert, lancé d'un poste quelconque" env HOME="$TMP/piege/user-home" XDG_DATA_HOME="$TMP/piege/donnees" \
  CLAUDE_PROJECT_DIR="$TMP/piege/projet" bash "$d/tests/hooks/test_reprise.sh"
[[ ! -e $TMP/piege ]] && pass "le test généré n'écrit rien sur ce poste" || fail "le test généré n'écrit rien sur ce poste"
mutant() { # <label> <file of the plugin> <sed program applied to its copy>
  rm -rf "$TMP/mutant"; cp -r "$d" "$TMP/mutant"
  sed -i -E "$3" "$TMP/mutant/$2" 2>/dev/null
  if cmp -s "$d/$2" "$TMP/mutant/$2"; then fail "test généré rouge : $1" "la mutation n'a rien changé"
  elif PLUGIN_UNDER_TEST="$TMP/mutant" bash "$d/tests/hooks/test_reprise.sh" >/dev/null 2>&1; then fail "test généré rouge : $1"
  else pass "test généré rouge : $1"; fi
}
mutant "hook qui lit un autre fichier que le script d'état" hooks/scripts/reprise.sh 's#/\$PLUGIN/\$NAME\.md#/$PLUGIN/autre.md#'
mutant "hook qui ne borne plus une ligne" hooks/scripts/reprise.sh 's/MAX_LINE_BYTES=200/MAX_LINE_BYTES=20000/'
mutant "hook qui ne borne plus le tout" hooks/scripts/reprise.sh 's/MAX_BYTES=8000/MAX_BYTES=800000/; s/MAX_LINES=102/MAX_LINES=10200/'
mutant "hook qui sort en erreur" hooks/scripts/reprise.sh '$ s/^exit 0$/exit 3/'
mutant "hook qui lance un programme" hooks/scripts/reprise.sh '3i today=$(date)'
mutant "hook câblé en fail-closed" hooks/hooks.json 's/"onFailure": "continue"/"onFailure": "block"/'
mutant "hook qui ne répond plus à une compaction" hooks/hooks.json 's/startup\|resume\|clear\|compact\|fork/startup|resume|clear|fork/'
mutant "skill sans la règle de bascule" skills/suivi/SKILL.md '/hooks\/scripts\/reprise\.sh/d'

echo "-- portée project : un second état, son hook, la règle qui passe le dossier du projet"
ok "add usage-memory, portée project" forge add "$d" usage-memory chantier --scope project --max 3
before=$(tree "$d")
ko "deux mémoires : refus sans --memory" forge add "$d" resume reprise-chantier --skill suivi
has "le refus nomme --memory" "$OUT" "--memory"
has "… et les mémoires du plugin" "$OUT" "chantier"
ko "refus d'un nom déjà pris" forge add "$d" resume reprise --memory chantier --skill suivi
has "le refus dit que le hook existe" "$OUT" "existe déjà"
ko "refus d'une mémoire qu'un hook rend déjà" forge add "$d" resume reprise-bis --memory etat --skill suivi
has "le refus nomme le hook qui la rend" "$OUT" "hooks/scripts/reprise.sh"
same "ces refus n'écrivent rien" "$(tree "$d")" "$before"
ok "add resume, portée project" forge add "$d" resume reprise-chantier --memory chantier --skill suivi
has "rouge d'abord" "$OUT" "rouge : bash tests/hooks/test_reprise_chantier.sh"
has "puis vert" "$OUT" "vert : bash tests/hooks/test_reprise_chantier.sh"
present "resume, portée project" hooks/scripts/reprise-chantier.sh tests/hooks/test_reprise_chantier.sh
hp=$d/hooks/scripts/reprise-chantier.sh
ok "hooks.json : la seconde entrée s'ajoute à la première" jq -e '(.hooks.SessionStart | length) == 2
  and ([.hooks.SessionStart[] | .matcher] | unique) == ["startup|resume|clear|compact|fork"]
  and [.hooks.SessionStart[].hooks[0].args[0]] == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/reprise.sh", "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/reprise-chantier.sh"]
  and (.hooks.PostToolUse | length) == 1' "$d/hooks/hooks.json"
same "marqueur du second hook" "$(sed -n 2p "$hp" 2>/dev/null)" "# usage-resume: memory=chantier skill=suivi"
has "le hook suit la règle de chemin du script d'état, telle quelle" "$(cat "$hp" 2>/dev/null)" "$(grep '^STATE_FILE=' "$d/scripts/chantier.sh")"
rules=$(key_rules "$skill")
rule=$(grep -F 'hooks/scripts/reprise-chantier.sh' <<<"$rules")
same "une règle par état : deux dans le skill" "$(grep -c 'un contexte ne fait' <<<"$rules")" "2"
has "règle, portée project : le dossier du projet est passé au script" "$rule" '`CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/chantier.sh"`'
has "règle, portée project : elle dit pourquoi — l'outil Bash ne reçoit pas le dossier du projet" "$rule" "outil Bash"
has "règle, portée project : l'état s'écrit là où le hook le lit" "$rule" "où le hook le lit"
has "règle, portée project : sous .claude/<plugin>/ à la racine du projet" "$rule" ".claude/plugin-essai/"
same "la première règle n'a pas bougé" "$(grep -cF 'hooks/scripts/reprise.sh' "$skill")" "1"
pfile=$project/.claude/plugin-essai/chantier.md
same "le hook lit le fichier que le script d'état écrit" "$(sp path)" "$pfile"
hook "$hp" "$(session startup "$project")" "CLAUDE_PROJECT_DIR=$project"
expect_silent_allow "portée project, sans état : silence"
# The state is written as the rule says: from anywhere, the project's folder given to the script.
(cd "$project/src" && sp set étape "migration 4 relue" 2>/dev/null)
(cd "$other" && sp set suite "écrire le test de la migration 5" 2>/dev/null)
same "le script appelé comme le dit la règle écrit à la racine du projet" "$(grep -c '^- ' "$pfile" 2>/dev/null)" "2"
for source in startup resume clear compact fork; do
  hook "$hp" "$(session "$source" "$project/src")" "CLAUDE_PROJECT_DIR=$project"
  expect_state "portée project, source $source : l'état du projet, depuis un sous-dossier" "$pfile"
done
header=$(head -n 1 <<<"$HOOK_STDOUT")
has "en-tête, portée project : le fichier d'état du projet" "$header" "$pfile"
has "en-tête, portée project : la commande passe le dossier du projet" "$header" "CLAUDE_PROJECT_DIR=\"$project\" bash \"$d/scripts/chantier.sh\" set "
hook "$hp" "$(session startup "$project")"
expect_state "sans CLAUDE_PROJECT_DIR : le dossier de la session, lu dans l'entrée" "$pfile"
hook "$hp" "$(session startup "$project/")"
expect_state "… avec une barre finale" "$pfile"
hook "$hp" "$(session startup "$other")"
expect_silent_allow "une session d'un autre projet ne reçoit rien"
hook "$hp" "$(session startup "$project")" "CLAUDE_PROJECT_DIR=$other"
expect_silent_allow "le dossier de projet de la plateforme l'emporte sur celui de l'entrée, comme pour le script"
cd "$project" || exit 2
hook "$hp" '{"hook_event_name": "SessionStart", "source": "startup"}'
expect_state "sans cwd ni dossier de projet : le dossier courant, comme le script" "$pfile"
cd "$other" || exit 2
hook "$hp" '{"hook_event_name": "SessionStart", "source": "startup", "cwd": "projet"}'
expect_silent_allow "cwd relatif : écarté"
hook "$h" "$(session startup "$project")" "CLAUDE_PROJECT_DIR=$project"
same "les deux hooks ne se mêlent pas : celui de l'utilisateur rend son état" "$(tail -n +2 <<<"$HOOK_STDOUT")" "$(cat "$file")"
ok "le test généré du second hook est vert, lancé d'un poste quelconque" env HOME="$TMP/piege/user-home" XDG_DATA_HOME="$TMP/piege/donnees" \
  CLAUDE_PROJECT_DIR="$TMP/piege/projet" bash "$d/tests/hooks/test_reprise_chantier.sh"
[[ ! -e $TMP/piege ]] && pass "ce test n'écrit rien sur ce poste" || fail "ce test n'écrit rien sur ce poste"
mutant_project() { # <label> <sed program applied to the copy of the project hook>
  rm -rf "$TMP/mutant"; cp -r "$d" "$TMP/mutant"
  sed -i -E "$2" "$TMP/mutant/hooks/scripts/reprise-chantier.sh" 2>/dev/null
  if cmp -s "$hp" "$TMP/mutant/hooks/scripts/reprise-chantier.sh"; then fail "test généré rouge : $1" "la mutation n'a rien changé"
  elif PLUGIN_UNDER_TEST="$TMP/mutant" bash "$d/tests/hooks/test_reprise_chantier.sh" >/dev/null 2>&1; then fail "test généré rouge : $1"
  else pass "test généré rouge : $1"; fi
}
mutant_project "hook qui cherche l'état ailleurs que sous .claude/<plugin>/" 's#/\.claude/\$PLUGIN/#/.etat/$PLUGIN/#'
mutant_project "hook qui ignore le dossier de la session" 's/json_string CLAUDE_PROJECT_DIR cwd/json_string CLAUDE_PROJECT_DIR dossier/'

echo "-- le plugin entier : modèle, déclencheurs, validation stricte, sa propre suite, son coût"
ok "aucun écart au modèle" forge check "$d"
ok "déclencheurs en ordre" forge triggers "$d"
ok "mémoire en forme" forge memory-check "$d"
if command -v claude >/dev/null 2>&1; then
  ok "validation stricte du plugin" claude plugin validate "$d" --strict
  OUT=$(cd "$d" && bash tests/run-all.sh 2>&1); rc=$?
  same "la suite du plugin sort 0" "$rc" "0"
  has "verdict de sa suite" "$(tail -n 1 <<<"$OUT")" "suite verte"
  has "la suite lance le test du hook de reprise" "$OUT" "== tests/hooks/test_reprise.sh"
  has "la suite lance le test du second hook" "$OUT" "== tests/hooks/test_reprise_chantier.sh"
  has "la suite lance le test de l'état" "$OUT" "== tests/integration/test_usage_etat.sh"
  lacks "aucun test de la suite n'échoue" "$OUT" "ÉCHEC"
  ok "coût en contexte sous le budget" forge cost "$d"
  same "le coût permanent n'a pas bougé : la règle est dans le corps du skill" "$(head -n 1 <<<"$OUT")" "$(head -n 1 <<<"$cost_before")"
  same "… ni celui du skill" "$(grep -oE '^  suivi : [0-9?]+ en permanence' <<<"$OUT")" "$(grep -oE '^  suivi : [0-9?]+ en permanence' <<<"$cost_before")"
else
  skip "validation stricte, suite et coût du plugin" "claude introuvable"
fi
[[ ! -d $d/.git ]] && pass "aucun dépôt créé, rien de commité" || fail "aucun dépôt créé, rien de commité"

echo "-- un plugin en anglais : la règle et l'en-tête suivent, la règle prend le numéro suivant"
e=$TMP/plugin-notes
forge scaffold "$e" plugin-notes "Keeps the notes of a review." --lang anglais >/dev/null 2>&1
forge cadrage-set "$e" "langue du plugin" dit anglais >/dev/null 2>&1
ok "add skill" forge add "$e" skill review \
  --description 'Keep the notes of a review from one session to the next, when the user says "resume the review". Not for starting a review.' \
  --phrase "resume the review" --near "start a review" --rule "Read the notes before anything else." --rule "Never delete a note."
sed -i -E 's/^- Read the notes/1. Read the notes/; s/^- Never delete/2. Never delete/' "$e/skills/review/SKILL.md"
ok "add usage-memory" forge add "$e" usage-memory notes --scope project
ok "add resume, une seule mémoire : --memory se déduit" forge add "$e" resume resume-notes --skill review
same "marqueur : la mémoire déduite" "$(sed -n 2p "$e/hooks/scripts/resume-notes.sh" 2>/dev/null)" "# usage-resume: memory=notes skill=review"
rule=$(key_rules "$e/skills/review/SKILL.md" | grep -F 'hooks/scripts/resume-notes.sh')
has "des règles numérotées : la règle prend le numéro suivant" "$rule" "3. **"
has "règle en anglais : le script fait foi" "$rule" "is the authority"
has "règle en anglais : show d'abord, set à chaque fait" "$rule" '`set <key> <value>`'
has "règle en anglais : ne rien redemander" "$rule" "never ask again"
has "règle en anglais : une unité par contexte, un sous-agent neuf" "$rule" "fresh subagent"
has "règle en anglais : le dossier du projet est passé au script" "$rule" '`CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/notes.sh"`'
lacks "… et pas en français" "$rule" "fait foi"
has "README en anglais : le hook est dit sous Security" "$(awk '/^## /{ inside = ($0 == "## Security") } inside' "$e/README.md")" "hooks/scripts/resume-notes.sh"
env HOME="$user_home" XDG_DATA_HOME="$data" CLAUDE_PROJECT_DIR="$project" USAGE_TODAY=2026-01-15 bash "$e/scripts/notes.sh" set step "second file read" >/dev/null 2>&1
hook "$e/hooks/scripts/resume-notes.sh" "$(session startup "$project")" "CLAUDE_PROJECT_DIR=$project"
expect_state "plugin en anglais : l'état est rendu" "$project/.claude/plugin-notes/notes.md"
header=$(head -n 1 <<<"$HOOK_STDOUT")
has "en-tête en anglais : l'état fait foi" "$header" "It is the authority"
has "en-tête en anglais : le skill" "$header" "plugin-notes:review"
lacks "… et pas en français" "$header" "fait foi"
ok "les tests générés du plugin en anglais sont verts" bash -c 'bash "$1/tests/hooks/test_resume_notes.sh" && bash "$1/tests/integration/test_usage_notes.sh" && bash "$1/tests/static/test_skill_review.sh"' _ "$e"

echo "-- un plugin à geste unique n'en porte aucun"
same "ni script d'état, ni hook, ni contrôle de forme, ni test de l'un ou de l'autre" \
  "$(cd "$s" && { find . -name 'usage-form.sh' -o -name 'test_usage_*' -o -path './hooks*' -o -path './tests/hooks*' -o -path './scripts*'; grep -rlE '^# usage-(memory|resume):' . 2>/dev/null; } | sort)" ""
[[ ! -e $s/hooks/hooks.json ]] && pass "aucun hook SessionStart : pas de hooks.json" || fail "aucun hook SessionStart : pas de hooks.json"
simple=$(cat "$s/skills/relis/SKILL.md")
lacks "aucune règle de bascule dans son skill" "$simple" "un contexte ne fait"
lacks "… ni en anglais" "$simple" "one context does"
lacks "… ni script d'état cité" "$simple" "scripts/"
lacks "son README n'en dit rien" "$(cat "$s/README.md")" "hooks/scripts/"
finish
