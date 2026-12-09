#!/usr/bin/env bash
# forge.sh relay — the chain of fresh `claude -p` sessions, one step of the plan per session.
# A session of the relay is a spend: none is launched here. A fake `claude`
# (tests/helpers/fake-claude.sh), installed first in PATH for the whole suite, plays the sessions
# and logs each call: the real binary is never run.
# - The refusals, each with nothing launched: no memory, no valid approval, no « relais payant »
#   line that says « Oui » in the cadrage, no cap, a cap above the one of the cadrage, an option
#   that would undo what the relay guarantees, no claude.
# - The announcement of the maximum cost before the first session, and --dry-run.
# - One fresh session per step: the prompt is the brief of forge.sh handoff, the options given
#   after « -- » arrive as they are, the costs are summed, no session identifier reaches the memory.
# - Each session carries PLUGIN_FORGE_RELAY=1 in its environment, and the wake-up hook
#   (hooks/scripts/wake.sh) stays mute there: a session of the relay already has its brief.
# - Criterion « contexte c »: no next step before the boundary — a session that does not finish
#   its step is followed by a session for the SAME step, then the step is blocked and the chain
#   stops; the count is read on the disk, so it holds from one run of the relay to the next.
# Everything is built under a temporary directory: no real plugin is read.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="relais de sessions claude -p"
isolate
# The tool prints resolved paths: the suite compares with resolved ones.
base=$(cd "$TMP" && pwd -P)
root=$(cd "$PLUGIN_ROOT" && pwd -P)

# The fake claude, first in PATH from here to the end: no call below can reach the real one.
REAL_PATH=$PATH
bin=$base/bin
mkdir -p "$bin"
cp "$PLUGIN_ROOT/tests/helpers/fake-claude.sh" "$bin/claude"
chmod +x "$bin/claude"
export PATH="$bin:$PATH"
export FAKE_CLAUDE_LOG="$base/appels.jsonl"
# The identifiers of the fake sessions all carry this mark.
SESSION_MARK=0000-4000-8000

# step_tests <dir>: the tests of the three steps of a throwaway plugin, each red until the file
# its step names exists.
step_tests() {
  local n
  mkdir -p "$1/tests" "$1/src"
  for n in 1 2 3; do
    printf '#!/usr/bin/env bash\nif [[ -f src/etape-%d.txt ]]; then echo "étape %d : 1 réussi, 0 échoué"; exit 0; fi\necho "étape %d : 0 réussi, 1 échoué"\nexit 1\n' \
      "$n" "$n" "$n" >"$1/tests/etape-$n.sh"
  done
}
# managed <dir> <name>: a managed plugin — a complete cadrage, a plan of three steps, no approval.
managed() {
  mkdir -p "$1"
  step_tests "$1"
  forge memory-init "$1" créer "$2" >/dev/null
  forge cadrage-assume "$1" besoin=b "nom=$2" composants=c "critères de succès=k" "phrases déclencheuses=p" \
    "phrases proches à ne pas déclencher=q" >/dev/null
  forge plan-add "$1" "Charpente" "un plugin chargeable" "src/etape-1.txt" "tests/etape-1.sh" "bash tests/run-all.sh" "feat: charpente du plugin" >/dev/null
  forge plan-add "$1" "Skill review" "relire une migration avant qu'elle tourne" "src/etape-2.txt" "tests/etape-2.sh" \
    "bash tests/etape-2.sh puis bash tests/run-all.sh" "feat: skill review" >/dev/null
  forge plan-add "$1" "Hook garde-sql" "refuser DROP TABLE" "src/etape-3.txt" "tests/etape-3.sh" "bash tests/run-all.sh" "feat: hook garde-sql" >/dev/null
}
# paid <dir> [value]: the line Soon gives at the interview, with its cap.
paid() { forge cadrage-set "$1" "relais payant" dit "${2:-« Oui », plafond 2 \$ par session}" --section Contraintes >/dev/null; }
# approve <dir>: the approval line, as Soon's « Oui » leaves it in PLAN.md.
approve() {
  local line
  line=$(forge accord-line "$1")
  sed -i "s/^- en attente\$/${line//\//\\/}/" "$1/docs/memoire/PLAN.md"
}
# ready <dir> <name>: a plugin a relay may run on — the paid line, then the approval, at work.
ready() {
  managed "$1" "$2"
  paid "$1"
  approve "$1"
  forge state "$1" phase=travail >/dev/null
}
# relay <arguments...>: OUT and RC of forge.sh relay.
relay() { OUT=$(forge relay "$@" 2>&1); RC=$?; }
# play <modes> [costs]: what the fake does from its next call on; its log starts empty.
play() {
  rm -f "$FAKE_CLAUDE_LOG"
  export FAKE_CLAUDE_MODE=$1 FAKE_CLAUDE_COSTS=${2:-0.25}
}
# calls: how many times the fake was called since play.
calls() { if [[ -s $FAKE_CLAUDE_LOG ]]; then grep -c '' "$FAKE_CLAUDE_LOG"; else echo 0; fi; }
# call <k> <jq filter>: read in the record of the k-th call.
call() { sed -n "${1}p" "$FAKE_CLAUDE_LOG" | jq -rc "$2"; }
# prompt <k>: the prompt of the k-th call; named_step <k>: the step(s) it names, one per line.
prompt() { call "$1" '.args[1]'; }
named_step() { prompt "$1" | sed -n 's/^étape \([0-9][0-9]*\) : .*/\1/p'; }
# statuses <dir>: the status of each step, in order.
statuses() { sed -n 's/^- statut : //p' "$1/docs/memoire/PLAN.md" | paste -sd ';' - | sed 's/;/ ; /g'; }
# facts <dir> <label>: the journal facts under a label, without their date.
facts() { awk -F ' [|] ' -v label="$2" '$2 == label { sub(/^[^|]* [|] /, ""); print }' "$1/docs/memoire/JOURNAL.md"; }
# last <text>: its last line.
last() { tail -n 1 <<<"$1"; }
# expect_bounded <label> <text>: the bound of a brief — 60 lines and 12,000 bytes at most, no
# character cut in half.
expect_bounded() {
  local LC_ALL=C count
  count=$(grep -c '' <<<"$2")
  if [[ -n $2 ]] && ((${#2} <= 12000 && count <= 60)) && jq -e -Rs 'contains("�") | not' <<<"$2" >/dev/null 2>&1; then pass "$1"
  else fail "$1" "attendu 60 lignes et 12 000 octets au plus, sans caractère coupé ; obtenu ${#2} octets, $count lignes"; fi
}

echo "-- la commande"
has "forge.sh help liste relay" "$(forge help)" $'\n''  relay <dir> --budget <dollars par session> '
# Nothing below runs unless the fake answers to the name: a session of the real one is a spend.
if [[ $(command -v claude) != "$bin/claude" ]]; then
  fail "le claude du PATH est le faux" "trouvé « $(command -v claude) » — la suite s'arrête là : aucune session ne doit partir"
  finish
  exit 1
fi
pass "le claude du PATH est le faux"

echo "-- refus : rien n'est lancé"
play done
relay "$base" --budget 2
same "sans mémoire : refus, sortie 2" "$RC" "2"
has "sans mémoire : le refus habituel de l'outil" "$OUT" "refusé : pas de mémoire"
# No valid approval.
u=$base/plugin-sans-accord
managed "$u" plugin-sans-accord
paid "$u"
forge state "$u" phase=travail >/dev/null
relay "$u" --budget 2 -- --permission-mode acceptEdits
same "accord en attente : refus, sortie 2" "$RC" "2"
has "accord en attente : le refus le dit" "$OUT" "refusé : accord en attente"
relay "$u" -- --continue
has "accord en attente, sans plafond, option interdite : l'accord est dit d'abord" "$OUT" "refusé : accord en attente"
approve "$u"
forge cadrage-set "$u" besoin dit "relire et réécrire les migrations" >/dev/null
relay "$u" --budget 2 -- --permission-mode acceptEdits
same "accord périmé : refus, sortie 2" "$RC" "2"
has "accord périmé : le refus le dit" "$OUT" "refusé : accord périmé"
# No « relais payant » line, or one that does not say « Oui ».
l=$base/plugin-sans-ligne
managed "$l" plugin-sans-ligne
approve "$l"
forge state "$l" phase=travail >/dev/null
relay "$l" --budget 2 -- --permission-mode acceptEdits
same "sans la ligne « relais payant » : refus, sortie 2" "$RC" "2"
has "sans la ligne « relais payant » : le refus la nomme" "$OUT" "refusé : relais payant"
has "sans la ligne « relais payant » : « Non » par défaut" "$OUT" "« Non » par défaut"
relay "$l" -- --continue
has "sans ligne, sans plafond, option interdite : la ligne est dite d'abord" "$OUT" "refusé : relais payant"
n=$base/plugin-non
managed "$n" plugin-non
paid "$n" "« Non »"
approve "$n"
relay "$n" --budget 2 -- --permission-mode acceptEdits
same "ligne « relais payant : « Non » » : refus, sortie 2" "$RC" "2"
has "ligne « relais payant : « Non » » : le refus la nomme" "$OUT" "refusé : relais payant"
# No cap, or a cap that is not one.
d=$base/plugin-essai
ready "$d" plugin-essai
m=$d/docs/memoire
relay "$d" -- --permission-mode acceptEdits
same "sans --budget : refus, sortie 2" "$RC" "2"
has "sans --budget : le refus nomme le plafond" "$OUT" "refusé : plafond absent : --budget"
relay "$d" --budget
same "--budget sans valeur : refus, sortie 2" "$RC" "2"
has "--budget sans valeur : le refus nomme le plafond" "$OUT" "refusé : plafond absent : --budget"
relay "$d" -- --continue
has "sans plafond, option interdite : le plafond est dit d'abord" "$OUT" "refusé : plafond absent"
for bad in 0 0.0 -1 abc 2,5 '2 $' 1e3 .5 02 2.; do
  relay "$d" --budget "$bad" -- --permission-mode acceptEdits
  same "--budget « $bad » : refus, sortie 2" "$RC" "2"
  has "--budget « $bad » : pas un nombre positif" "$OUT" "refusé : --budget « $bad » n'est pas un nombre positif"
done
# The cap Soon gave with the line bounds the cap of a session.
relay "$d" --budget 3 -- --permission-mode acceptEdits
same "--budget au-dessus du plafond du cadrage : refus, sortie 2" "$RC" "2"
has "--budget au-dessus du plafond du cadrage : le refus dit les deux" "$OUT" "refusé : --budget 3 dépasse le plafond du cadrage (« Oui », plafond 2 \$ par session)"
relay "$d" --budget 2.01 -- --permission-mode acceptEdits
same "--budget d'un centime au-dessus du plafond du cadrage : refus aussi" "$RC" "2"
v=$base/plugin-virgule
managed "$v" plugin-virgule
paid "$v" "« Oui », plafond de 1,50 \$ par session"
approve "$v"
relay "$v" --budget 2 -- --permission-mode acceptEdits
has "plafond du cadrage écrit « de 1,50 \$ » : --budget 2 le dépasse" "$OUT" "refusé : --budget 2 dépasse le plafond du cadrage"
relay "$v" --budget 1.5 --dry-run
has "plafond du cadrage écrit « de 1,50 \$ » : --budget 1.5 passe" "$OUT" "relais : au plus 6 session(s) × 1.5 \$ = 9 \$"
w=$base/plugin-sans-chiffre
managed "$w" plugin-sans-chiffre
paid "$w" "« Oui »"
approve "$w"
relay "$w" --budget 50 --dry-run
same "ligne « Oui » sans plafond chiffré : --budget seul fait le plafond" "$RC" "0"
has "ligne « Oui » sans plafond chiffré : l'annonce la redit telle quelle" "$OUT" "relais payant, au cadrage : « Oui »"
for bad in 0 abc 1.5 -2; do
  relay "$d" --budget 2 --max "$bad" -- --permission-mode acceptEdits
  same "--max « $bad » : refus, sortie 2" "$RC" "2"
  has "--max « $bad » : pas un nombre de sessions" "$OUT" "refusé : --max « $bad » n'est pas un nombre de sessions"
done
relay "$d" --budget 2 --force
same "un argument inconnu avant « -- » : refus, sortie 2" "$RC" "2"
has "un argument inconnu avant « -- » : l'usage est rappelé" "$OUT" "refusé : usage : relay <dir> --budget"
# An option that would undo what the relay guarantees.
for opt in --continue -c --resume -r --fork-session --session-id --from-pr --teleport --max-budget-usd --output-format -p --print \
  --bare --safe-mode --resume=abc --max-budget-usd=9 --session-id=x --output-format=text; do
  relay "$d" --budget 2 -- --permission-mode acceptEdits "$opt"
  same "option $opt : refus, sortie 2" "$RC" "2"
  has "option $opt : le refus la nomme" "$OUT" "refusé : option « ${opt%%=*} » refusée"
done
relay "$d" --budget 2 -- --continue
has "option --continue : toujours une session neuve" "$OUT" "une session du relais est toujours une session neuve"
relay "$d" --budget 2 -- --max-budget-usd 50
has "option --max-budget-usd : le relais la pose lui-même" "$OUT" "le relais la pose lui-même"
relay "$d" --budget 2 -- --bare
has "option --bare : elle couperait la garde" "$OUT" "la garde"
# No claude in PATH: every tool of the machine but claude, as links in one directory.
farm=$base/sans-claude
mkdir -p "$farm"
IFS=: read -ra dirs <<<"$REAL_PATH"
for dir in "${dirs[@]}"; do
  [[ $dir == /* && -d $dir ]] && ln -s "$dir"/* "$farm/" 2>/dev/null
done
rm -f "$farm/claude"
# The relay is tried under that PATH only once it is proven to hold no claude at all.
if [[ -z $(PATH="$farm" "$BASH" -c 'command -v claude') ]]; then
  pass "le PATH sans claude n'en porte aucun"
  OUT=$(PATH="$farm" "$BASH" "$FORGE" relay "$d" --budget 2 -- --permission-mode acceptEdits 2>&1); RC=$?
  same "claude introuvable : refus, sortie 2" "$RC" "2"
  has "claude introuvable : le refus le dit" "$OUT" "refusé : claude est requis et introuvable dans le PATH"
  OUT=$(PATH="$farm" "$BASH" "$FORGE" relay "$d" --budget 2 --dry-run 2>&1); RC=$?
  same "claude introuvable, --dry-run : refus aussi" "$RC" "2"
  OUT=$(PATH="$farm" "$BASH" "$FORGE" relay "$d" --budget 2 -- --continue 2>&1)
  has "claude introuvable, option interdite : l'option est dite d'abord" "$OUT" "refusé : option « --continue » refusée"
else
  fail "le PATH sans claude n'en porte aucun" "il en reste un : les refus « claude introuvable » ne sont pas essayés"
fi
same "aucun refus n'a lancé de session" "$(calls)" "0"
same "un refus n'écrit rien au journal" "$(grep -c '^[0-9]' "$m/JOURNAL.md")" "0"
same "un refus ne touche pas au plan" "$(statuses "$d")" "à faire ; à faire ; à faire"

echo "-- l'annonce du coût maximal, et --dry-run"
relay "$d" --budget 2 --dry-run -- --permission-mode acceptEdits --allowedTools "Bash(git diff *),Read"
same "--dry-run : sortie 0" "$RC" "0"
has "annonce : le coût maximal, deux sessions au plus par étape" "$OUT" "relais : au plus 6 session(s) × 2 \$ = 12 \$"
has "annonce : les étapes à faire" "$OUT" "3 étape(s) à faire"
has "annonce : une session neuve par étape" "$OUT" "une session claude -p neuve par étape"
has "annonce : la ligne du cadrage" "$OUT" "relais payant, au cadrage : « Oui », plafond 2 \$ par session"
has "annonce : le plafond de chaque session est une estimation de claude" "$OUT" "estimation"
lacks "annonce : une option de permission est passée, pas d'alerte" "$OUT" "aucune option de permission"
has "--dry-run : rien n'est lancé, et c'est dit" "$OUT" "rien n'est lancé"
has "--dry-run : la ligne de commande de la première session" "$OUT" \
  " --output-format json --max-budget-usd 2 --permission-mode acceptEdits --allowedTools 'Bash(git diff *),Read'"
has "--dry-run : … qui commence par claude -p et nomme l'étape" "$OUT" "claude -p <consigne de l'étape 1 : Charpente"
has "--dry-run : … avec la marque que le relais donne à ses sessions" "$OUT" "  PLUGIN_FORGE_RELAY=1 claude -p <consigne de l'étape 1 : Charpente"
lacks "--dry-run : la consigne est abrégée" "$OUT" "Instructions for the context"
same "--dry-run : aucun appel" "$(calls)" "0"
same "--dry-run : rien au journal, pas même la bascule" "$(grep -c '^[0-9]' "$m/JOURNAL.md")" "0"
relay "$d" --budget 0.5 --max 3 --dry-run
has "annonce : --max et un plafond à décimales" "$OUT" "relais : au plus 3 session(s) × 0.5 \$ = 1.5 \$"
has "annonce : sans option de permission, l'alerte" "$OUT" "relais : aucune option de permission"
has "annonce : … une session claude -p démarre en mode Manuel" "$OUT" "mode Manuel"
has "annonce : … les options viennent de Soon" "$OUT" "viennent de Soon"
relay "$d" --budget=2 --max=4 --dry-run -- --model sonnet --plugin-dir "$root"
has "annonce : la forme --budget=… et --max=…" "$OUT" "relais : au plus 4 session(s) × 2 \$ = 8 \$"
has "annonce : --model et --plugin-dir ne sont pas des permissions, l'alerte reste" "$OUT" "relais : aucune option de permission"
for opt in --allowedTools --allowed-tools --permission-mode=acceptEdits --dangerously-skip-permissions; do
  relay "$d" --budget 2 --dry-run -- "$opt" Read
  lacks "annonce : $opt vaut option de permission" "$OUT" "aucune option de permission"
done

echo "-- une session neuve par étape"
opts=(--permission-mode acceptEdits --allowedTools "Bash(git diff *),Read" --model sonnet --plugin-dir "$root")
play done "0.25 0.5 1.125"
relay "$d" --budget 2 -- "${opts[@]}"
same "plan de trois étapes, sessions qui font leur étape : sortie 0" "$RC" "0"
same "exactement trois sessions" "$(calls)" "3"
expected=$(jq -nc '$ARGS.positional' --args -- -p --output-format json --max-budget-usd 2 "${opts[@]}")
for k in 1 2 3; do
  same "session $k : lancée depuis le dossier du plugin" "$(call "$k" .cwd)" "$d"
  same "session $k : claude -p, sortie JSON, plafond, puis les options de Soon telles quelles" "$(call "$k" '.args | del(.[1])')" "$expected"
  same "session $k : marquée session du relais dans son environnement" "$(call "$k" '.env.PLUGIN_FORGE_RELAY')" "1"
  same "session $k : ni --continue ni --resume" "$(call "$k" '[.args[] | select(. == "--continue" or . == "-c" or . == "--resume" or . == "-r")] | length')" "0"
  same "session $k : sa consigne nomme une seule étape, l'étape $k" "$(named_step "$k")" "$k"
  has "session $k : la consigne est celle de l'étape $k" "$(prompt "$k" | head -n 1)" "consigne de l'étape $k "
  has "session $k : la consigne dit d'ouvrir l'étape" "$(prompt "$k")" "\`forge.sh step $d start $k\`"
  has "session $k : … et de s'arrêter après elle" "$(prompt "$k")" "This context does this one step, then stops"
done
same "l'argument à espaces arrive entier" "$(call 1 '.args[9]')" "Bash(git diff *),Read"
has "consigne 1 : le but de l'étape" "$(prompt 1)" "- but : un plugin chargeable"
lacks "consigne 1 : pas les champs d'une autre étape" "$(prompt 1)" "relire une migration avant qu'elle tourne"
has "consigne 1 : l'accord est valide" "$(prompt 1)" "accord : valide"
has "consigne 2 : le test de l'étape" "$(prompt 2)" "- test : tests/etape-2.sh"
has "consigne 2 : elle porte le dernier fait de la session d'avant" "$(prompt 2)" "| relais | claude -p — session 1, étape 1 | 0 | coût 0.25 \$ ; étape 1 : fait"
same "le plan finit fait" "$(statuses "$d")" "fait ; fait ; fait"
has "le relais dit le plan terminé" "$OUT" "relais : plan terminé"
has "… et renvoie au bilan" "$OUT" "bilan ($root/docs/PARCOURS.md, section 5)"
same "dernière ligne : le nombre de sessions et le coût total" "$(last "$OUT")" "relais : 3 session(s), coût total 1.875 \$"
[[ ${OUT%%relais : session 1 *} == *"relais : au plus 6 session(s) × 2 \$ = 12 \$"* ]] \
  && pass "l'annonce du coût maximal vient avant la première session" || fail "l'annonce du coût maximal vient avant la première session" "${OUT:0:400}"
lacks "avec des options de permission, pas d'alerte" "$OUT" "aucune option de permission"
same "une ligne « relais » par session, avec son rang, son étape, son code, son coût et le statut d'après" "$(facts "$d" relais)" \
  "relais | claude -p — session 1, étape 1 | 0 | coût 0.25 \$ ; étape 1 : fait
relais | claude -p — session 2, étape 2 | 0 | coût 0.5 \$ ; étape 2 : fait
relais | claude -p — session 3, étape 3 | 0 | coût 1.125 \$ ; étape 3 : fait"
same "une ligne « bascule » par frontière, comme handoff" "$(facts "$d" bascule)" \
  "bascule | forge.sh relay | - | consigne de l'étape 1 donnée à un contexte neuf : Charpente
bascule | forge.sh relay | - | consigne de l'étape 2 donnée à un contexte neuf : Skill review
bascule | forge.sh relay | - | consigne de l'étape 3 donnée à un contexte neuf : Hook garde-sql"
has "les faits de chaque session sont au journal : le rouge" "$(cat "$m/JOURNAL.md")" "| 2 | bash tests/etape-2.sh | 1 | étape 2 : 0 réussi, 1 échoué"
has "les faits de chaque session sont au journal : le vert" "$(cat "$m/JOURNAL.md")" "| 3 | bash tests/etape-3.sh | 0 | étape 3 : 1 réussi, 0 échoué"
lacks "la sortie du relais ne porte aucun identifiant de session" "$OUT" "$SESSION_MARK"
ok "mémoire en forme après la chaîne" forge memory-check "$d"
ok "l'accord vaut toujours" forge accord "$d"
# Nothing left: no session, no spend.
play done
relay "$d" --budget 2 -- "${opts[@]}"
same "plan déjà terminé : sortie 0" "$RC" "0"
same "plan déjà terminé : aucune session" "$(calls)" "0"
has "plan déjà terminé : la ligne le dit" "$OUT" "relais : plan terminé"
same "plan déjà terminé : dernière ligne" "$(last "$OUT")" "relais : 0 session(s), coût total 0 \$"

echo "-- la consigne est celle de handoff ; le compte des sessions se lit sur le disque"
t=$base/plugin-jumeau
ready "$t" plugin-jumeau
brief=$(forge handoff "$t")
play idle
relay "$t" --budget 2 --max 1 -- --permission-mode acceptEdits
same "la consigne d'une étape à faire est celle de forge.sh handoff, octet pour octet" "$(prompt 1)" "$brief"
same "--max 1, session qui ne finit pas : sortie 1" "$RC" "1"
same "--max 1 : une seule session" "$(calls)" "1"
has "--max 1 : le plafond de sessions est nommé" "$OUT" "plafond de 1 session(s) atteint"
has "annonce : --max 1" "$OUT" "relais : au plus 1 session(s) × 2 \$ = 2 \$"
same "une session sans avancer ne bloque pas encore l'étape" "$(statuses "$t")" "à faire ; à faire ; à faire"
same "la bascule déjà journalisée par handoff ne l'est pas deux fois" "$(facts "$t" bascule | grep -c .)" "1"
play idle
relay "$t" --budget 2 --max 1 -- --permission-mode acceptEdits
same "relancé : une session" "$(calls)" "1"
same "relancé : seconde session de suite sans finir la même étape, lue au journal — l'étape est bloquée" "$(statuses "$t")" \
  "bloqué — relais : deux sessions sans finir l'étape ; à faire ; à faire"
same "relancé : sortie 1" "$RC" "1"
# Soon takes the blocked step again: the count starts again, and the brief is the one of a resumed step.
forge step "$t" start 1 >/dev/null
play idle
relay "$t" --budget 2 --max 1 -- --permission-mode acceptEdits
same "étape reprise par Soon : une session sans finir ne la bloque pas, le compte repart" "$(statuses "$t")" "en cours ; à faire ; à faire"
has "étape en cours : la consigne est une reprise" "$(prompt 1 | head -n 1)" "reprise — consigne de l'étape 1, déjà en cours"
same "étape en cours : la consigne ne nomme que cette étape" "$(named_step 1)" "1"
same "une étape en cours n'est pas une frontière : pas de bascule de plus" "$(facts "$t" bascule | grep -c .)" "1"
ok "mémoire en forme" forge memory-check "$t"

echo "-- critère c : pas d'étape suivante avant la frontière"
c=$base/plugin-seuil
ready "$c" plugin-seuil
play idle 0.5
relay "$c" --budget 2 -- --permission-mode acceptEdits
same "sessions qui ne font rien : la chaîne s'arrête, sortie 1" "$RC" "1"
same "deux sessions, pas une de plus" "$(calls)" "2"
same "la première session est pour l'étape 1" "$(named_step 1)" "1"
same "la seconde session est pour la MÊME étape" "$(named_step 2)" "1"
same "après deux sessions sans finir, l'étape est bloquée ; la suivante n'a pas commencé" "$(statuses "$c")" \
  "bloqué — relais : deux sessions sans finir l'étape ; à faire ; à faire"
same "aucun fait de l'étape 2 au journal" "$(facts "$c" 2 | grep -c .)" "0"
same "aucune bascule vers l'étape 2 : une seule frontière passée, journalisée une fois" "$(facts "$c" bascule)" \
  "bascule | forge.sh relay | - | consigne de l'étape 1 donnée à un contexte neuf : Charpente"
has "le relais dit l'arrêt et l'étape bloquée" "$OUT" "relais : arrêt — deux sessions de suite sans finir l'étape 1"
same "dernière ligne : deux sessions, leur coût" "$(last "$OUT")" "relais : 2 session(s), coût total 1 \$"
same "les deux sessions sont au journal, avec le statut d'après" "$(facts "$c" relais)" \
  "relais | claude -p — session 1, étape 1 | 0 | coût 0.5 \$ ; étape 1 : à faire
relais | claude -p — session 2, étape 1 | 0 | coût 0.5 \$ ; étape 1 : bloqué — relais : deux sessions sans finir l'étape"
has "le blocage est au point de reprise" "$(forge resume "$c")" "étape 1 : relais : deux sessions sans finir l'étape"
ok "mémoire en forme après le blocage" forge memory-check "$c"
# Relaunched by Soon: the blocked step is left aside, and said; the others get their session.
play done
relay "$c" --budget 2 -- --permission-mode acceptEdits
has "relancé : l'annonce compte les étapes qui restent" "$OUT" "relais : au plus 4 session(s) × 2 \$ = 8 \$"
has "relancé : l'annonce dit l'étape bloquée, laissée de côté" "$OUT" "laissée(s) de côté : étape 1 : relais : deux sessions sans finir l'étape"
same "relancé : une session par étape restante" "$(calls)" "2"
same "relancé : l'étape 2 puis l'étape 3" "$(named_step 1) $(named_step 2)" "2 3"
same "relancé : plus d'étape à faire, une bloquée — sortie 1" "$RC" "1"
has "relancé : la fin nomme l'étape bloquée" "$OUT" "relais : plus d'étape à faire — bloquée(s) : étape 1 : "
same "relancé : le plan" "$(statuses "$c")" "bloqué — relais : deux sessions sans finir l'étape ; fait ; fait"

echo "-- une session qui laisse son étape en cours : la suivante la reprend"
s=$base/plugin-reprise
ready "$s" plugin-reprise
play "start done"
relay "$s" --budget 2 -- --permission-mode acceptEdits
same "étape ouverte puis finie par la session suivante : sortie 0" "$RC" "0"
same "quatre sessions : deux pour l'étape 1, une pour chacune des autres" "$(calls)" "4"
same "les étapes nommées, dans l'ordre" "$(named_step 1) $(named_step 2) $(named_step 3) $(named_step 4)" "1 1 2 3"
has "session 1 : la consigne de la frontière" "$(prompt 1)" "- Start the step: "
has "session 2 : la consigne dit l'étape déjà en cours" "$(prompt 2 | head -n 1)" "reprise — consigne de l'étape 1, déjà en cours"
has "session 2 : … à reprendre" "$(prompt 2)" "The step is already under way"
lacks "session 2 : … sans la rouvrir" "$(prompt 2)" "- Start the step: "
has "session 2 : … les champs de l'étape y sont" "$(prompt 2)" "- test : tests/etape-1.sh"
has "session 2 : … le rouge de la session d'avant aussi" "$(prompt 2)" "| 1 | bash tests/etape-1.sh | 1 | étape 1 : 0 réussi, 1 échoué"
has "session 2 : … et la session d'avant elle-même" "$(prompt 2)" "| relais | claude -p — session 1, étape 1 | 0 | coût 0.25 \$ ; étape 1 : en cours"
has "session 2 : … elle s'arrête après son étape" "$(prompt 2)" "This context does this one step, then stops"
same "aucune étape bloquée, le plan finit fait" "$(statuses "$s")" "fait ; fait ; fait"
same "une bascule par frontière, pas pour la reprise" "$(facts "$s" bascule | grep -c .)" "3"
same "dernière ligne" "$(last "$OUT")" "relais : 4 session(s), coût total 1 \$"
expect_bounded "session 1 : consigne bornée" "$(prompt 1)"
expect_bounded "session 2 : la consigne d'une reprise est bornée aussi" "$(prompt 2)"
# Oversized fields, hypotheses and journal facts, two-byte characters: the brief of a resumed
# step keeps the bound of a brief.
big=$base/plugin-gros
mkdir -p "$big"
long=$(printf 'é%.0s' {1..5000})
forge memory-init "$big" créer "plugin-gros $long" >/dev/null
forge plan-add "$big" "Titre $long" "but $long" "fichiers $long" "test $long" "vérification $long" "commit $long" >/dev/null
for k in {1..12}; do forge plan-note "$big" hypothèse "hypothèse $k $long" >/dev/null; done
for k in {1..8}; do
  pad=""; ((k % 2)) || pad=x
  printf '2026-12-07 | 1 | commande %d | 1 | %s%s\n' "$k" "$pad" "$long$long"
done >>"$big/docs/memoire/JOURNAL.md"
paid "$big"
approve "$big"
forge step "$big" start 1 >/dev/null
play idle
relay "$big" --budget 2 --max 1 -- --permission-mode acceptEdits
same "champs démesurés, étape en cours : une session" "$(calls)" "1"
has "champs démesurés : la consigne est une reprise" "$(prompt 1 | head -n 1)" "reprise — consigne de l'étape 1, déjà en cours"
has "champs démesurés : le début du titre est là" "$(prompt 1)" $'\n'"étape 1 : Titre ééé"
expect_bounded "champs démesurés : la consigne d'une reprise reste bornée" "$(prompt 1)"
has "champs démesurés : les instructions restent entières, jusqu'à la dernière" "$(prompt 1 | tail -n 1)" "\`forge.sh handoff $big\`"

echo "-- une session qui bloque son étape arrête la chaîne"
b=$base/plugin-bloque
ready "$b" plugin-bloque
play block
export FAKE_CLAUDE_REASON="gh introuvable"
relay "$b" --budget 2 -- --permission-mode acceptEdits
same "étape bloquée par sa session : sortie 1" "$RC" "1"
same "étape bloquée par sa session : la chaîne s'arrête aussitôt" "$(calls)" "1"
has "étape bloquée par sa session : l'étape et la raison sont dites" "$OUT" "relais : arrêt — étape 1 bloquée : gh introuvable"
has "étape bloquée par sa session : la suite revient à Soon" "$OUT" "Soon"
same "étape bloquée par sa session : la suivante n'a pas commencé" "$(statuses "$b")" "bloqué — gh introuvable ; à faire ; à faire"
same "étape bloquée par sa session : dernière ligne" "$(last "$OUT")" "relais : 1 session(s), coût total 0.25 \$"
same "étape bloquée par sa session : au journal" "$(facts "$b" relais)" \
  "relais | claude -p — session 1, étape 1 | 0 | coût 0.25 \$ ; étape 1 : bloqué — gh introuvable"

echo "-- --max : le plafond de sessions"
x=$base/plugin-plafond
ready "$x" plugin-plafond
play done
relay "$x" --budget 2 --max 1 -- --permission-mode acceptEdits
same "--max 1 sur un plan de trois étapes : une session" "$(calls)" "1"
same "--max 1 : sortie 1" "$RC" "1"
has "--max 1 : le plafond est nommé" "$OUT" "relais : arrêt — plafond de 1 session(s) atteint (--max)"
has "--max 1 : … et l'étape qui reste" "$OUT" "étape 2"
same "--max 1 : l'étape 1 est faite, la suivante n'a pas commencé" "$(statuses "$x")" "fait ; à faire ; à faire"
same "--max 1 : dernière ligne" "$(last "$OUT")" "relais : 1 session(s), coût total 0.25 \$"
play done
relay "$x" --budget 2 -- --permission-mode acceptEdits
has "relancé : deux étapes restent, quatre sessions au plus" "$OUT" "relais : au plus 4 session(s) × 2 \$ = 8 \$"
same "relancé : une session par étape restante, sortie 0" "$RC $(calls)" "0 2"

echo "-- une session en erreur est une session qui n'a pas fini son étape"
e=$base/plugin-erreur
ready "$e" plugin-erreur
play error
relay "$e" --budget 2
same "sortie illisible, code non nul, deux fois : deux sessions, puis l'arrêt" "$RC $(calls)" "1 2"
same "… l'étape est bloquée" "$(statuses "$e")" "bloqué — relais : deux sessions sans finir l'étape ; à faire ; à faire"
lacks "… sans erreur de lecture montrée à Soon" "$OUT" "parse error"
has "… la dernière ligne de la session est montrée à Soon" "$OUT" "relais : dernière ligne de la session 1 : Error: the fake session failed before any result"
[[ ${OUT%%relais : session 1 *} == *"relais : aucune option de permission"* ]] \
  && pass "sans option après « -- » : l'alerte vient avant la première session" || fail "sans option après « -- » : l'alerte vient avant la première session" "${OUT:0:400}"
same "sans option après « -- » : la session part avec les seules options du relais" "$(call 1 '.args | del(.[1])')" \
  '["-p","--output-format","json","--max-budget-usd","2"]'
same "… au journal : le code de sortie, le coût inconnu" "$(facts "$e" relais | head -n 1)" \
  "relais | claude -p — session 1, étape 1 | 1 | coût inconnu, sortie illisible ; étape 1 : à faire"
same "… dernière ligne : le coût inconnu est dit" "$(last "$OUT")" "relais : 2 session(s), coût total 0 \$ — 2 au coût inconnu (sortie illisible)"
g=$base/plugin-erreur-puis-fait
ready "$g" plugin-erreur-puis-fait
play "error done" 0.5
relay "$g" --budget 2 -- --permission-mode acceptEdits
same "une erreur, puis des sessions qui font leur étape : la chaîne va au bout" "$RC $(calls)" "0 4"
same "… le plan finit fait" "$(statuses "$g")" "fait ; fait ; fait"
same "… dernière ligne" "$(last "$OUT")" "relais : 4 session(s), coût total 1.5 \$ — 1 au coût inconnu (sortie illisible)"
f=$base/plugin-echec
ready "$f" plugin-echec
play "failed done" "0.1 0.2"
relay "$f" --budget 2 -- --permission-mode acceptEdits
same "un résultat en erreur (is_error), puis des sessions qui font leur étape : la chaîne va au bout" "$RC $(calls)" "0 4"
same "… au journal : le code de sortie, le coût lu, l'erreur dite" "$(facts "$f" relais | head -n 1)" \
  "relais | claude -p — session 1, étape 1 | 1 | coût 0.1 \$, erreur dite par la session ; étape 1 : à faire"
same "… dernière ligne : son coût compte" "$(last "$OUT")" "relais : 4 session(s), coût total 0.7 \$"

echo "-- le hook de réveil se tait dans une session du relais"
# A session of the relay starts in what the wake-up hook waits for: a managed repository at work,
# under a valid approval — and under the launcher when Soon runs the relay from one of its
# sessions. The mark the relay gives its sessions keeps the hook mute: the session has its brief.
WAKE="$SCRIPTS/wake.sh"
COUNTER=.git/plugin-forge-reveil
k=$base/plugin-reveil
ready "$k" plugin-reveil
git_init "$k"
mkdir -p "$base/atelier"
# woken <source> <cwd> [env assignments...]: the wake-up hook on a SessionStart input, without its wait.
woken() {
  local input
  input=$(jq -nc --arg s "$1" --arg d "$2" '{session_id: "test", cwd: $d, hook_event_name: "SessionStart", source: $s}')
  shift 2
  run_hook "$WAKE" "$input" PLUGIN_FORGE_WAKE_DELAY=0 "$@"
}
play idle
PLUGIN_FORGE_ATELIER="$base/atelier" relay "$k" --budget 2 --max 1 -- --permission-mode acceptEdits
same "une session du relais est partie" "$(calls)" "1"
mark=$(call 1 '.env.PLUGIN_FORGE_RELAY')
same "elle porte PLUGIN_FORGE_RELAY=1" "$mark" "1"
same "elle est partie du dossier du plugin" "$(call 1 .cwd)" "$k"
# The hook, on the start of that session: its folder, the mark it received, the launcher's folder.
woken startup "$(call 1 .cwd)" "PLUGIN_FORGE_RELAY=$mark" "PLUGIN_FORGE_ATELIER=$base/atelier"
expect_silent_allow "au démarrage d'une session du relais, le hook de réveil se tait"
woken clear "$(call 1 .cwd)" "PLUGIN_FORGE_RELAY=$mark"
expect_silent_allow "… et après un /clear dans une telle session aussi"
[[ ! -e $k/$COUNTER ]] && pass "… aucun réveil n'est compté" || fail "… aucun réveil n'est compté" "$(cat "$k/$COUNTER" 2>/dev/null | tr '\n' '|')"
# The same start without the mark wakes the session up: the mark is what keeps the hook mute.
woken startup "$(call 1 .cwd)" "PLUGIN_FORGE_ATELIER=$base/atelier"
if [[ $HOOK_STATUS == 2 && -z $HOOK_STDOUT && $HOOK_STDERR == *"forge.sh takeover $k"* ]]; then pass "le contrôle mord : sans la marque, le même démarrage réveille la session"
else fail "le contrôle mord : sans la marque, le même démarrage réveille la session" "exit $HOOK_STATUS ; stderr : ${HOOK_STDERR:0:300}"; fi
rm -f "$k/$COUNTER"

echo "-- aucun identifiant de session dans la mémoire"
found=$(grep -rlE "$SESSION_MARK|session_id|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}" "$base"/plugin-*/docs/memoire 2>/dev/null)
same "aucun identifiant de session sous docs/memoire/" "$found" ""
# The check above proves something only if a session does print one.
has "le faux claude en imprime bien un à chaque session" "$(FAKE_CLAUDE_MODE=idle claude -p x)" "\"session_id\":\"00000000-$SESSION_MARK-"
same "le claude du PATH est resté le faux jusqu'au bout" "$(command -v claude)" "$bin/claude"
finish
