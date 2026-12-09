#!/usr/bin/env bash
# forge.sh takeover — the takeover of a fresh session: the command a session runs first when it
# wakes up after a /clear of Soon's, or when the launcher opened it.
# - It checks by itself what lets a session go on alone — the phase of the autonomous work and a
#   valid approval — and refuses otherwise: it says why, starts nothing and writes nothing.
# - Under them it gives the brief of the step to take: the one in progress, resumed, else the next
#   one at the step boundary; no step left, it points to the report.
# - The brief addresses a session that does the step itself, marks it done and commits it; what
#   comes next depends on where the session comes from: under the launcher (PLUGIN_FORGE_ATELIER)
#   it ends its turn, without it the following steps go to subagents.
# - That holds while another step is left to do. When the step taken is the last one left, no
#   boundary follows it: the brief says, with the launcher and without it alike, that the session
#   goes on by itself — the end conditions, the delivery, the report — and does not end its turn.
# - One journal line per state, under « relève »: run again in the same state, the command says
#   the same thing and writes nothing more. The brief is bounded like the one of forge.sh handoff.
# Everything is built under a temporary directory: no real plugin is read.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="relève d'une session neuve"
isolate
# The tool prints resolved paths: the suite compares with resolved ones.
base=$(cd "$TMP" && pwd -P)
root=$(cd "$PLUGIN_ROOT" && pwd -P)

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
# approve <dir>: the approval line, as Soon's « Oui » leaves it in PLAN.md.
approve() {
  local line
  line=$(forge accord-line "$1")
  sed -i "s/^- en attente\$/${line//\//\\/}/" "$1/docs/memoire/PLAN.md"
}
# ready <dir> <name>: a plugin a fresh session may take over — approved, at work.
ready() {
  managed "$1" "$2"
  approve "$1"
  forge state "$1" phase=travail >/dev/null
}
# red <dir> <n> / green <dir> <n>: the test of the step, journaled, before and after its work.
red() { forge run "$1" "$2" -- bash "tests/etape-$2.sh" >/dev/null; }
green() { : >"$1/src/etape-$2.txt"; forge run "$1" "$2" -- bash "tests/etape-$2.sh" >/dev/null; }
# takeover <dir>: OUT and RC of forge.sh takeover in a session without the launcher — after a
# /clear. launched <dir>: the same in a session the launcher opened, which carries its run folder.
takeover() { OUT=$(env -u PLUGIN_FORGE_ATELIER bash "$FORGE" takeover "$1" 2>&1); RC=$?; }
launched() { OUT=$(PLUGIN_FORGE_ATELIER="$base/atelier" bash "$FORGE" takeover "$1" 2>&1); RC=$?; }
# The two of them, as a label names them.
declare -A WHERE=([takeover]="sans lanceur" [launched]="sous le lanceur")
# traces <dir> [start]: how many « relève » facts the journal carries — those whose decisive line
# starts that way, when given.
traces() { grep -c "^2026-12-07 | relève | forge.sh takeover | - | ${2:-}" "$1/docs/memoire/JOURNAL.md"; }
# snapshot <dir>: every file with its checksum, and every path: what a write would change.
snapshot() { (cd "$1" && find . -type f -exec cksum {} + | sort -k 3 && find . | sort); }
# lines <text>: its number of lines. first <text> / last <text>: its first line, its last one.
lines() { grep -c '' <<<"$1"; }
first() { head -n 1 <<<"$1"; }
last() { tail -n 1 <<<"$1"; }
# instructions <text>: of a brief, the instructions, without their heading.
instructions() { sed '1,/^Instructions for /d' <<<"$1"; }
# The last instruction of a brief follows what the plan leaves once the step taken is done.
# handed_on <call> <dir>: another step is left to do, a boundary follows — the line of a session
# the launcher opened, which ends its turn, or the one of a session after a /clear, which gives
# the following steps to subagents. Both word for word: they are older than the line below.
handed_on() {
  if [[ $1 == launched ]]; then printf '%s' "- Then it ends its turn, right after the commit: the launcher closes this session and opens a fresh one for the next step."
  else printf '%s' "- Then it is the main session again: each following step goes to a fresh subagent, one at a time, on the brief of \`forge.sh handoff $2\`."; fi
}
# goes_on: no other step is left to do, no boundary follows — one line, the same with the launcher
# and without it: the session goes on by itself to the report.
goes_on="- Then it goes on by itself: this step is the last one left to do. After the commit come the end conditions, the delivery and the report — $root/docs/PARCOURS.md, sections 4 and 5 — and it does not end its turn before them: no step is left to hand over, to the launcher or to a subagent."
# expect_handed_on <label> <call> <dir>: the brief in OUT ends on the line of a boundary.
expect_handed_on() {
  same "$1 : une autre étape reste à faire, la dernière ligne est celle d'une frontière" "$(last "$OUT")" "$(handed_on "$2" "$3")"
  lacks "$1 : … la consigne ne dit pas que la session poursuit elle-même" "$OUT" "goes on by itself"
}
# expect_goes_on <label>: the brief in OUT ends on the line of the last step left to do, and says
# nowhere to end the turn after the commit, nor to hand a following step over.
expect_goes_on() {
  same "$1 : aucune autre étape à faire, la session poursuit elle-même jusqu'au bilan" "$(last "$OUT")" "$goes_on"
  lacks "$1 : … la consigne ne dit pas de finir le tour après le commit" "$OUT" "ends its turn, right after the commit"
  lacks "$1 : … ni de confier une étape suivante à un sous-agent" "$OUT" "each following step goes to a fresh subagent"
}
# expect_brief <label> <n> <title>: exit 0 and the takeover brief of that step.
expect_brief() {
  if [[ $RC == 0 && $OUT == "relève — consigne de l'étape $2"*$'\n'"étape $2 : $3"$'\n'"- but : "* ]]; then pass "$1"
  else fail "$1" "attendu la consigne de relève de l'étape $2, sortie 0 ; obtenu exit $RC ; ${OUT:0:300}"; fi
}
# expect_bounded <label>: a brief of 60 lines and 12,000 bytes at most, no character cut in half.
expect_bounded() {
  local LC_ALL=C count
  count=$(lines "$OUT")
  if [[ $RC == 0 && -n $OUT ]] && ((${#OUT} <= 12000 && count <= 60)) \
    && jq -e -Rs 'contains("�") | not' <<<"$OUT" >/dev/null 2>&1; then pass "$1"
  else fail "$1" "attendu 60 lignes et 12 000 octets au plus, sans caractère coupé ; obtenu exit $RC, ${#OUT} octets, $count lignes"; fi
}
# refused <label> <dir> <start of the refusal>: with the launcher and without it, the command
# refuses — exit 2, « refusé : … », no brief — and writes nothing. OUT keeps the last refusal.
refused() {
  local before call
  before=$(snapshot "$2")
  for call in takeover launched; do
    "$call" "$2"
    if [[ $RC == 2 && $OUT == "refusé : $3"* && $OUT != *"- but : "* && $OUT != *"Instructions for "* ]]; then pass "$1 : refus, sortie 2, aucune consigne (${WHERE[$call]})"
    else fail "$1 : refus, sortie 2, aucune consigne (${WHERE[$call]})" "attendu « refusé : $3 », sortie 2 ; obtenu exit $RC ; ${OUT:0:300}"; fi
  done
  same "$1 : rien n'est écrit" "$(snapshot "$2")" "$before"
}

echo "-- la commande"
has "forge.sh help liste takeover" "$(forge help)" $'\n''  takeover <dir> — '
takeover "$base"
same "sans mémoire : refus, sortie 2" "$RC" "2"
has "sans mémoire : le refus habituel de l'outil" "$OUT" "refusé : pas de mémoire"
bare=$base/plugin-sans-plan
mkdir -p "$bare"
forge memory-init "$bare" créer plugin-sans-plan >/dev/null
approve "$bare"
forge state "$bare" phase=travail >/dev/null
OUT=$(forge takeover "$bare" --force 2>&1); RC=$?
same "un argument de trop : refus, sortie 2" "$RC" "2"
has "un argument de trop : l'usage est rappelé" "$OUT" "refusé : usage : takeover <dir>"
refused "plan sans étape" "$bare" "le plan de $bare n'a aucune étape"
has "plan sans étape : le refus renvoie à plan-add" "$OUT" "plan-add"
mv "$bare/docs/memoire/PLAN.md" "$base/PLAN.md"
refused "sans PLAN.md" "$bare" "pas de docs/memoire/PLAN.md dans $bare"
mv "$base/PLAN.md" "$bare/docs/memoire/PLAN.md"
mv "$bare/docs/memoire/CADRAGE.md" "$base/CADRAGE.md"
refused "sans CADRAGE.md" "$bare" "pas de docs/memoire/CADRAGE.md dans $bare"
mv "$base/CADRAGE.md" "$bare/docs/memoire/CADRAGE.md"
same "un refus n'écrit rien au journal" "$(grep -c '^[0-9]' "$bare/docs/memoire/JOURNAL.md")" "0"

echo "-- hors de la phase travail : rien ne démarre seul"
r=$base/plugin-phases
ready "$r" plugin-phases
for phase in inventaire interview plan accord bilan terminé; do
  forge state "$r" "phase=$phase" >/dev/null
  refused "phase $phase, accord valide" "$r" "phase « $phase »"
  has "phase $phase : rien ne démarre seul hors du travail autonome" "$OUT" "rien ne démarre seul"
  has "phase $phase : le refus renvoie au point de reprise" "$OUT" "forge.sh resume $r"
done
same "hors de la phase travail : aucune relève au journal" "$(traces "$r")" "0"
forge state "$r" phase=travail >/dev/null
takeover "$r"
expect_brief "le même plugin, en phase travail : la consigne est donnée" 1 "Charpente"

echo "-- sans accord valide : rien n'est lancé"
a=$base/plugin-accord
managed "$a" plugin-accord
forge state "$a" phase=travail >/dev/null
refused "accord en attente" "$a" "accord en attente"
has "accord en attente : rien n'est lancé" "$OUT" "rien n'est lancé"
has "accord en attente : seul le « Oui » de Soon lance le travail" "$OUT" "« Oui » de Soon"
approve "$a"
takeover "$a"
expect_brief "accord donné : la consigne est donnée" 1 "Charpente"
same "accord donné : la relève est au journal" "$(traces "$a")" "1"
forge cadrage-set "$a" besoin dit "relire et réécrire les migrations" >/dev/null
refused "accord périmé" "$a" "accord périmé"
has "accord périmé : rien n'est lancé" "$OUT" "rien n'est lancé"
has "accord périmé : le plan est à représenter à Soon" "$OUT" "« Approuver le plan ? »"
same "accord périmé : aucune relève de plus au journal" "$(traces "$a")" "1"

echo "-- à la frontière d'étape : la consigne de l'étape suivante, pour la session qui la fait"
c=$base/plugin-essai
ready "$c" plugin-essai
# others: everything of the plugin but its journal — what a takeover must leave as it is.
others() { snapshot "$c" | grep -v 'JOURNAL\.md'; }
untouched=$(others)
takeover "$c"
expect_brief "avant toute étape : la consigne de l'étape 1" 1 "Charpente"
same "première ligne : une relève, d'où vient la session, par quelle commande" "$(first "$OUT")" \
  "relève — consigne de l'étape 1 pour une session neuve, après /clear ou une reprise, lue sur le disque par forge.sh takeover"
expect_bounded "consigne bornée"
brief=$OUT
has "consigne : le nom du plugin et son dossier" "$brief" "plugin : plugin-essai — dossier $c"
has "consigne : le mode et la phase" "$brief" "mode : créer — phase : travail"
has "consigne : le but de l'étape" "$brief" "- but : un plugin chargeable"
has "consigne : les fichiers de l'étape" "$brief" "- fichiers : src/etape-1.txt"
has "consigne : le test de l'étape" "$brief" "- test : tests/etape-1.sh"
has "consigne : la vérification de l'étape" "$brief" "- vérification : bash tests/run-all.sh"
has "consigne : le message de commit de l'étape" "$brief" "- commit : feat: charpente du plugin"
lacks "consigne : pas les champs d'une autre étape" "$brief" "relire une migration avant qu'elle tourne"
has "consigne : l'accord est valide" "$brief" "accord : valide"
lacks "consigne : pas de mode hypothèses" "$brief" "mode hypothèses"
has "consigne : rien à redemander" "$brief" "à demander : rien à redemander"
has "consigne : les blocages" "$brief" "blocages : aucun"
has "consigne : où est le reste" "$brief" "$c/docs/memoire/ : JOURNAL.md, DECISIONS.md"
has "instructions : l'outil" "$brief" "\`forge.sh\` stands for \`bash $root/scripts/forge.sh\`"
has "instructions : le parcours, section 4" "$brief" "$root/docs/PARCOURS.md, section 4"
has "instructions : rien de consigné n'est redemandé" "$brief" "\`forge.sh cadrage-pending $c\`"
has "instructions : ouvrir l'étape" "$brief" "- Start the step: \`forge.sh step $c start 1\`"
has "instructions : le test d'abord, vu rouge avant le travail" "$brief" "seen red: \`forge.sh run $c 1 -- "
has "instructions : la suite entière" "$brief" "\`forge.sh run $c 1 -- bash tests/run-all.sh\`"
# The role of a fresh session that takes over.
role=$(instructions "$brief")
has "rôle : d'abord un mot à Soon, en français, deux lignes au plus" "$(first "$role")" "- First, a word to Soon, in French, two lines at most"
has "rôle : … où en est le travail et ce qui démarre" "$(first "$role")" "where the work stands and what starts"
has "rôle : … sans demander de confirmation" "$(first "$role")" "No confirmation is asked"
has "rôle : … l'accord est sur le disque, la commande l'a contrôlé" "$(first "$role")" "the approval is on the disk, and \`forge.sh takeover\` has just checked it"
has "rôle : la session est neuve, elle fait cette étape elle-même" "$role" "- This session is fresh: it does this one step itself"
has "rôle : … la marque faite" "$role" "marks it done — \`forge.sh step $c done 1\`"
has "rôle : … et la commite avec le message de l'étape, sous l'accord valide" "$role" "commits with the step's message, under the valid approval"
has "rôle, sans lanceur : elle redevient la session principale" "$(last "$role")" "- Then it is the main session again"
has "rôle, sans lanceur : chaque étape suivante va à un sous-agent neuf" "$(last "$role")" "each following step goes to a fresh subagent"
has "rôle, sans lanceur : … sur la consigne de forge.sh handoff" "$(last "$role")" "the brief of \`forge.sh handoff $c\`"
lacks "rôle, sans lanceur : rien sur le lanceur" "$brief" "launcher"
lacks "rôle : pas la ligne du sous-agent de handoff" "$brief" "A subagent commits nothing and reports"
lacks "rôle : pas la ligne « ce contexte s'arrête » de handoff" "$brief" "then stops"
same "rôle : dix lignes d'instructions, comme la consigne de handoff" "$(lines "$role")" "10"
# The trace: one journal line, and nothing else written.
same "la relève est journalisée, sous l'étiquette « relève »" \
  "$(traces "$c" "étape 1 à faire, prise par une session neuve, après /clear ou une reprise : Charpente")" "1"
same "la relève n'écrit que le journal" "$(others)" "$untouched"
has "resume : la relève est le dernier fait du journal" "$(forge resume "$c" --read-only)" \
  "dernier fait du journal : 2026-12-07 | relève | forge.sh takeover | - | étape 1 à faire, prise par une session neuve"
ok "mémoire en forme après la relève" forge memory-check "$c"
# Run again in the same state: the same brief, nothing more on the disk.
written=$(snapshot "$c")
takeover "$c"
same "relancée dans le même état : la même consigne, exactement" "$OUT" "$brief"
same "… sans rien journaliser de plus" "$(traces "$c")" "1"
same "… sans rien écrire du tout" "$(snapshot "$c")" "$written"
# The session the launcher opened.
launched "$c"
expect_brief "sous le lanceur : la consigne de la même étape" 1 "Charpente"
same "sous le lanceur : la première ligne dit d'où vient la session" "$(first "$OUT")" \
  "relève — consigne de l'étape 1 pour une session neuve, ouverte par le lanceur, lue sur le disque par forge.sh takeover"
expect_bounded "sous le lanceur : consigne bornée"
role=$(instructions "$OUT")
has "rôle, sous le lanceur : d'abord un mot à Soon" "$(first "$role")" "- First, a word to Soon, in French, two lines at most"
has "rôle, sous le lanceur : la session fait l'étape elle-même, la marque faite et la commite" "$role" \
  "- This session is fresh: it does this one step itself, marks it done — \`forge.sh step $c done 1\` — and commits with the step's message, under the valid approval"
has "rôle, sous le lanceur : elle finit son tour juste après le commit" "$(last "$role")" "- Then it ends its turn, right after the commit"
has "rôle, sous le lanceur : le lanceur ferme la session et en ouvre une neuve pour l'étape suivante" "$(last "$role")" \
  "the launcher closes this session and opens a fresh one for the next step"
lacks "rôle, sous le lanceur : pas de sous-agent pour la suite" "$OUT" "fresh subagent"
lacks "rôle, sous le lanceur : pas de forge.sh handoff" "$OUT" "forge.sh handoff"
lacks "rôle, sous le lanceur : elle ne redevient pas la session principale" "$OUT" "main session again"
same "sous le lanceur : seules la première et la dernière ligne changent" "$(sed '1d;$d' <<<"$OUT")" "$(sed '1d;$d' <<<"$brief")"
same "sous le lanceur, même état : rien de plus au journal" "$(traces "$c")" "1"
OUT=$(PLUGIN_FORGE_ATELIER='' bash "$FORGE" takeover "$c" 2>&1)
same "PLUGIN_FORGE_ATELIER vide : pas de lanceur, la consigne d'après /clear" "$OUT" "$brief"
# A switch journaled at the same boundary changes nothing to the brief of the takeover.
handed=$(forge handoff "$c" 2>&1)
has "forge.sh handoff, à la même frontière : sa consigne à lui" "$(first "$handed")" "bascule — consigne de l'étape 1 pour un contexte neuf"
lacks "la consigne de handoff laisse de côté les lignes « relève »" "$handed" "| relève |"
has "… et dit toujours le rôle d'un sous-agent" "$handed" "A subagent commits nothing and reports"
takeover "$c"
same "la consigne de relève ne change pas avec la trace d'une bascule" "$OUT" "$brief"
ko "la ligne « relève » ne vaut pas preuve : step done exige toujours un rouge puis un vert" forge step "$c" done 1

echo "-- étape en cours : la consigne de reprise de cette étape"
forge step "$c" start 1 >/dev/null
takeover "$c"
expect_brief "étape en cours : la consigne de cette étape" 1 "Charpente"
same "étape en cours : la première ligne dit qu'elle est déjà en cours" "$(first "$OUT")" \
  "relève — consigne de l'étape 1, déjà en cours, pour une session neuve, après /clear ou une reprise, lue sur le disque par forge.sh takeover"
expect_bounded "étape en cours : consigne bornée"
resumed=$OUT
has "étape en cours : elle est reprise, pas rouverte" "$resumed" "- The step is already under way"
has "étape en cours : … le journal et git status disent ce qui est fait" "$resumed" "Do not start it again; the journal and \`git status\` say what is already done"
lacks "étape en cours : la consigne ne dit pas d'ouvrir l'étape" "$resumed" "- Start the step: "
has "étape en cours : le test d'abord, s'il n'a pas été vu rouge" "$resumed" "when the journal shows no red run of the step's test"
role=$(instructions "$resumed")
has "étape en cours : d'abord un mot à Soon" "$(first "$role")" "- First, a word to Soon, in French, two lines at most"
has "étape en cours : la session finit l'étape elle-même et la commite" "$role" \
  "- This session is fresh: it does this one step itself, marks it done — \`forge.sh step $c done 1\` — and commits with the step's message, under the valid approval"
has "étape en cours, sans lanceur : la suite va à des sous-agents" "$(last "$role")" "the brief of \`forge.sh handoff $c\`"
same "étape en cours : un autre état, sa ligne au journal" \
  "$(traces "$c" "étape 1 en cours, reprise par une session neuve, après /clear ou une reprise : Charpente")" "1"
same "étape en cours : deux lignes « relève » en tout, une par état" "$(traces "$c")" "2"
takeover "$c"
same "étape en cours, relancée : la même consigne, exactement" "$OUT" "$resumed"
same "… sans rien journaliser de plus" "$(traces "$c")" "2"
launched "$c"
same "étape en cours, sous le lanceur : la première ligne" "$(first "$OUT")" \
  "relève — consigne de l'étape 1, déjà en cours, pour une session neuve, ouverte par le lanceur, lue sur le disque par forge.sh takeover"
has "étape en cours, sous le lanceur : elle finit son tour après le commit" "$(last "$OUT")" "- Then it ends its turn, right after the commit"
same "étape en cours, sous le lanceur : même état, rien de plus au journal" "$(traces "$c")" "2"
# The work goes on in the step: its facts enter the brief, the state is the same.
red "$c" 1
takeover "$c"
has "un fait de plus dans l'étape : la consigne le porte" "$OUT" "- 2026-12-07 | 1 | bash tests/etape-1.sh | 1 | étape 1 : 0 réussi, 1 échoué"
same "… le même état : rien de plus au journal" "$(traces "$c")" "2"
green "$c" 1
forge step "$c" done 1 >/dev/null
# The step is closed: the boundary, the next step.
takeover "$c"
expect_brief "étape close : la consigne de l'étape suivante" 2 "Skill review"
same "étape close : la première ligne" "$(first "$OUT")" \
  "relève — consigne de l'étape 2 pour une session neuve, après /clear ou une reprise, lue sur le disque par forge.sh takeover"
has "étape close : le but de l'étape suivante" "$OUT" "- but : relire une migration avant qu'elle tourne"
lacks "étape close : pas les champs de l'étape faite" "$OUT" "un plugin chargeable"
has "étape close : ouvrir l'étape suivante" "$OUT" "- Start the step: \`forge.sh step $c start 2\`"
has "étape close : … la clore" "$OUT" "\`forge.sh step $c done 2\`"
has "étape close : la consigne porte le rouge de l'étape faite" "$OUT" "- 2026-12-07 | 1 | bash tests/etape-1.sh | 1 | étape 1 : 0 réussi, 1 échoué"
has "étape close : … et son vert" "$OUT" "- 2026-12-07 | 1 | bash tests/etape-1.sh | 0 | étape 1 : 1 réussi, 0 échoué"
lacks "les lignes « relève » restent hors des derniers faits" "$OUT" "| relève |"
lacks "… comme les lignes « bascule »" "$OUT" "| bascule |"
has "… et ne sont pas comptées" "$OUT" "derniers faits du journal (2 sur 2)"
same "étape close : la relève de l'étape 2 est au journal" \
  "$(traces "$c" "étape 2 à faire, prise par une session neuve, après /clear ou une reprise : Skill review")" "1"
same "trois états, trois lignes « relève »" "$(traces "$c")" "3"
handed=$(forge handoff "$c" 2>&1)
lacks "forge.sh handoff : trois lignes « relève » au journal, aucune dans sa consigne" "$handed" "| relève |"
has "forge.sh handoff : … ni dans son compte des faits" "$handed" "derniers faits du journal (2 sur 2)"
ok "mémoire en forme" forge memory-check "$c"

echo "-- plus d'étape : la suite est le bilan"
# A blocked step is skipped: the next one left to do is taken.
forge step "$c" block 2 "gh introuvable" >/dev/null
takeover "$c"
expect_brief "une étape bloquée est sautée : la consigne de l'étape 3" 3 "Hook garde-sql"
has "la consigne dit le blocage" "$OUT" "blocages : étape 2 : gh introuvable"
lacks "la consigne ne donne pas l'étape bloquée" "$OUT" "étape 2 : Skill review"
# A blocked step is not a step left to do: step 3 is the last one, no boundary follows it.
expect_goes_on "une étape faite, une bloquée, l'étape 3 à faire, sans lanceur"
launched "$c"
expect_goes_on "une étape faite, une bloquée, l'étape 3 à faire, sous le lanceur"
forge step "$c" start 3 >/dev/null
red "$c" 3
green "$c" 3
forge step "$c" done 3 >/dev/null
written=$(snapshot "$c")
takeover "$c"
same "plus d'étape à faire, une bloquée : sortie 0" "$RC" "0"
same "plus d'étape à faire : une seule ligne" "$(lines "$OUT")" "1"
has "plus d'étape à faire : une relève, d'où vient la session, l'étape bloquée nommée" "$OUT" \
  "relève — session neuve, après /clear ou une reprise — plus d'étape à faire — bloquée(s) : étape 2 : gh introuvable"
has "plus d'étape à faire : le bilan vient ensuite" "$OUT" "la suite est le bilan ($root/docs/PARCOURS.md, section 5)"
has "plus d'étape à faire : la fin que donne forge.sh handoff" "$OUT" "$(forge handoff "$c")"
lacks "plus d'étape à faire : aucune consigne" "$OUT" "- but : "
launched "$c"
same "plus d'étape à faire, sous le lanceur : sortie 0" "$RC" "0"
has "plus d'étape à faire, sous le lanceur : la ligne dit d'où vient la session" "$OUT" \
  "relève — session neuve, ouverte par le lanceur — plus d'étape à faire — bloquée(s) : étape 2 : gh introuvable"
same "plus d'étape à faire : rien n'est écrit, rien n'est journalisé" "$(snapshot "$c")" "$written"
# The blocked step is taken again, then closed: the plan is finished.
forge step "$c" start 2 >/dev/null
takeover "$c"
same "étape bloquée reprise : la consigne de reprise de l'étape 2" "$(first "$OUT")" \
  "relève — consigne de l'étape 2, déjà en cours, pour une session neuve, après /clear ou une reprise, lue sur le disque par forge.sh takeover"
same "étape bloquée reprise : son état est journalisé" "$(traces "$c" "étape 2 en cours, reprise par une session neuve")" "1"
expect_goes_on "étape bloquée reprise, les deux autres faites, sans lanceur"
red "$c" 2
green "$c" 2
forge step "$c" done 2 >/dev/null
written=$(snapshot "$c")
takeover "$c"
same "plan fini : sortie 0" "$RC" "0"
same "plan fini : une seule ligne" "$(lines "$OUT")" "1"
has "plan fini : une relève, d'où vient la session, les étapes comptées" "$OUT" \
  "relève — session neuve, après /clear ou une reprise — plan fini : 3 étape(s), toutes faites"
has "plan fini : le bilan vient ensuite" "$OUT" "la suite est le bilan ($root/docs/PARCOURS.md, section 5)"
has "plan fini : la fin que donne forge.sh handoff" "$OUT" "$(forge handoff "$c")"
lacks "plan fini : aucune consigne" "$OUT" "- but : "
same "plan fini : rien n'est écrit, rien n'est journalisé" "$(snapshot "$c")" "$written"
forge state "$c" phase=bilan >/dev/null
refused "plan fini, phase bilan" "$c" "phase « bilan »"
# A new plan: the takeovers of the old one do not count for it, and it wants its own approval.
forge state "$c" phase=terminé >/dev/null
forge plan-new "$c" modifier >/dev/null
forge plan-add "$c" "Correctif" "corriger la relecture" "src/etape-1.txt" "tests/etape-1.sh" "bash tests/run-all.sh" "fix: relecture" >/dev/null
forge state "$c" phase=travail >/dev/null
refused "nouveau plan, pas encore approuvé" "$c" "accord en attente"
approve "$c"
takeover "$c"
expect_brief "nouveau plan approuvé : la consigne de sa première étape" 1 "Correctif"
expect_goes_on "nouveau plan d'une seule étape, sans lanceur"
same "nouveau plan : sa relève est journalisée, celle de l'ancien ne compte pas" "$(traces "$c" "étape 1 à faire, prise par une session neuve")" "2"
takeover "$c"
same "nouveau plan, relancée : rien de plus au journal" "$(traces "$c" "étape 1 à faire, prise par une session neuve")" "2"
ok "mémoire en forme en fin de parcours" forge memory-check "$c"

echo "-- sous le lanceur dès la première relève"
l=$base/plugin-lanceur
ready "$l" plugin-lanceur
launched "$l"
expect_brief "sous le lanceur : la consigne de l'étape 1" 1 "Charpente"
same "sous le lanceur : le journal dit d'où vient la session" \
  "$(traces "$l" "étape 1 à faire, prise par une session neuve, ouverte par le lanceur : Charpente")" "1"
brief=$OUT
launched "$l"
same "sous le lanceur, relancée : la même consigne, exactement" "$OUT" "$brief"
same "… sans rien journaliser de plus" "$(traces "$l")" "1"
forge step "$l" start 1 >/dev/null
launched "$l"
same "sous le lanceur, étape en cours : le journal dit la reprise" \
  "$(traces "$l" "étape 1 en cours, reprise par une session neuve, ouverte par le lanceur : Charpente")" "1"
[[ ! -e $base/atelier ]] && pass "la relève n'écrit rien dans le dossier du lanceur" || fail "la relève n'écrit rien dans le dossier du lanceur"

echo "-- dernière étape à faire : la session poursuit jusqu'au bilan"
# Once the last step left to do is done no boundary follows: forge.sh step done notes nothing for
# the launcher, and the Stop hook lays no mark. A session told to end its turn there would sit
# idle before the end conditions, the delivery and the report: its brief tells it to go on.
d=$base/plugin-fin
ready "$d" plugin-fin
# Steps 1 and 2 leave a step to do after them: to do or in progress, the line of a boundary.
for n in 1 2; do
  for status in "à faire" "en cours"; do
    [[ $status == "à faire" ]] || forge step "$d" start "$n" >/dev/null
    for call in takeover launched; do
      "$call" "$d"
      expect_handed_on "étape $n $status sur trois, ${WHERE[$call]}" "$call" "$d"
    done
  done
  red "$d" "$n"
  green "$d" "$n"
  forge step "$d" done "$n" >/dev/null
done
same "deux étapes prises puis reprises : quatre lignes « relève », une par état" "$(traces "$d")" "4"
# Step 3 is the last one left to do.
takeover "$d"
expect_brief "dernière étape à faire : la consigne de l'étape 3" 3 "Hook garde-sql"
expect_bounded "dernière étape à faire : consigne bornée"
expect_goes_on "dernière étape à faire, sans lanceur"
final=$OUT
ending=$(last "$final")
has "dernière étape à faire : la ligne dit que cette étape est la dernière à faire" "$ending" "this step is the last one left to do"
has "dernière étape à faire : … que la session poursuit elle-même" "$ending" "- Then it goes on by itself"
has "dernière étape à faire : … renvoie aux conditions de fin, à la livraison et au bilan" "$ending" "the end conditions, the delivery and the report"
has "dernière étape à faire : … au parcours de plugin-forge, sections 4 et 5" "$ending" "$root/docs/PARCOURS.md, sections 4 and 5"
has "dernière étape à faire : … et dit de ne pas finir le tour avant" "$ending" "it does not end its turn before them"
role=$(instructions "$final")
has "dernière étape à faire : la session fait l'étape elle-même, la marque faite et la commite" "$role" \
  "- This session is fresh: it does this one step itself, marks it done — \`forge.sh step $d done 3\` — and commits with the step's message, under the valid approval"
has "dernière étape à faire : d'abord un mot à Soon" "$(first "$role")" "- First, a word to Soon, in French, two lines at most"
same "dernière étape à faire : dix lignes d'instructions, comme toute consigne" "$(lines "$role")" "10"
lacks "dernière étape à faire : rien sur forge.sh handoff, aucune étape à confier" "$final" "forge.sh handoff"
same "dernière étape à faire : sa relève est journalisée, comme celle de toute étape" \
  "$(traces "$d" "étape 3 à faire, prise par une session neuve, après /clear ou une reprise : Hook garde-sql")" "1"
launched "$d"
expect_brief "dernière étape à faire, sous le lanceur : la consigne de l'étape 3" 3 "Hook garde-sql"
expect_bounded "dernière étape à faire, sous le lanceur : consigne bornée"
expect_goes_on "dernière étape à faire, sous le lanceur"
same "dernière étape à faire, sous le lanceur : seule la première ligne change" "$(sed 1d <<<"$OUT")" "$(sed 1d <<<"$final")"
same "dernière étape à faire, sous le lanceur : même état, rien de plus au journal" "$(traces "$d")" "5"
# Run again in the same state: the same brief, nothing more on the disk.
written=$(snapshot "$d")
takeover "$d"
same "dernière étape à faire, relancée : la même consigne, exactement" "$OUT" "$final"
same "… sans rien journaliser de plus" "$(traces "$d")" "5"
same "… sans rien écrire du tout" "$(snapshot "$d")" "$written"
# forge.sh handoff gives that step to a subagent, which stops after it: its brief does not change.
handed=$(forge handoff "$d" 2>&1)
same "forge.sh handoff, à la dernière étape : sa dernière ligne reste celle d'un sous-agent" "$(last "$handed")" \
  "- This context does this one step, then stops: the next step belongs to another fresh context — \`forge.sh handoff $d\`."
lacks "forge.sh handoff, à la dernière étape : pas la ligne de la relève" "$handed" "goes on by itself"
takeover "$d"
same "la consigne de la dernière étape ne change pas avec la trace d'une bascule" "$OUT" "$final"
# The last step, in progress: it is resumed, and the session still goes on by itself after it.
forge step "$d" start 3 >/dev/null
for call in takeover launched; do
  "$call" "$d"
  has "dernière étape en cours, ${WHERE[$call]} : la consigne est une reprise" "$(first "$OUT")" "relève — consigne de l'étape 3, déjà en cours, pour une session neuve"
  has "dernière étape en cours, ${WHERE[$call]} : elle est reprise, pas rouverte" "$OUT" "- The step is already under way"
  expect_bounded "dernière étape en cours, ${WHERE[$call]} : consigne bornée"
  expect_goes_on "dernière étape en cours, ${WHERE[$call]}"
done
same "dernière étape en cours : son état est journalisé une fois" \
  "$(traces "$d" "étape 3 en cours, reprise par une session neuve, après /clear ou une reprise : Hook garde-sql")" "1"
same "dernière étape : six lignes « relève », une par état" "$(traces "$d")" "6"
ok "dernière étape : mémoire en forme" forge memory-check "$d"
# A step taken out of order: what counts is a step left to do, before it or after it — a blocked
# one is not left to do, nothing takes it next.
o=$base/plugin-ordre
ready "$o" plugin-ordre
forge step "$o" start 3 >/dev/null
for call in takeover launched; do
  "$call" "$o"
  expect_brief "étape 3 en cours avant les deux autres, ${WHERE[$call]} : la consigne de l'étape 3" 3 "Hook garde-sql"
  expect_handed_on "étape 3 en cours, étapes 1 et 2 à faire, ${WHERE[$call]}" "$call" "$o"
done
forge step "$o" block 1 "gh introuvable" >/dev/null
for call in takeover launched; do
  "$call" "$o"
  expect_handed_on "étape 3 en cours, étape 1 bloquée, étape 2 à faire, ${WHERE[$call]}" "$call" "$o"
done
forge step "$o" block 2 "dépend de l'étape 1" >/dev/null
for call in takeover launched; do
  "$call" "$o"
  expect_brief "étape 3 en cours, les deux autres bloquées, ${WHERE[$call]} : la consigne de l'étape 3" 3 "Hook garde-sql"
  expect_goes_on "étape 3 en cours, étapes 1 et 2 bloquées, ${WHERE[$call]}"
done
same "étape prise hors de l'ordre : un seul état, une seule ligne « relève »" "$(traces "$o")" "1"

echo "-- relève bornée"
# Oversized fields, hypotheses, blockers, lines to ask and journal facts: two-byte characters,
# after labels of even and odd lengths, so that a cut counted in bytes would fall inside one.
g=$base/plugin-gros
mkdir -p "$g"
long=$(printf 'é%.0s' {1..5000})
forge memory-init "$g" créer "plugin-gros $long" >/dev/null
forge plan-add "$g" "Titre $long" "but $long" "fichiers $long" "test $long" "vérification $long" "commit $long" >/dev/null
for n in 2 3 4; do
  forge plan-add "$g" "Étape $n" but fichiers tests/x.sh "bash tests/run-all.sh" "feat: étape $n" >/dev/null
  forge step "$g" block "$n" "blocage $n $long" >/dev/null
done
for n in {1..12}; do forge plan-note "$g" hypothèse "hypothèse $n $long" >/dev/null; done
for n in {1..30}; do printf -- '- question %d %s : à demander\n' "$n" "${long:0:300}"; done >>"$g/docs/memoire/CADRAGE.md"
for n in {1..8}; do
  shift=""; ((n % 2)) || shift=x
  printf '2026-12-07 | 1 | commande %d | 1 | %s%s\n' "$n" "$shift" "$long$long"
done >>"$g/docs/memoire/JOURNAL.md"
approve "$g"
# Step 1 is the last one left to do — steps 2 to 4 are blocked: the brief ends on its longest
# last line, which names the folder of plugin-forge, and keeps the bound.
for call in takeover launched; do
  "$call" "$g"
  expect_bounded "champs démesurés, dernière étape à faire, ${WHERE[$call]} : consigne bornée"
  same "champs démesurés, dernière étape à faire, ${WHERE[$call]} : la dernière instruction reste entière" "$(last "$OUT")" "$goes_on"
done
# Another step is left to do after it: the brief of a boundary.
forge plan-add "$g" "Étape 5" but fichiers tests/x.sh "bash tests/run-all.sh" "feat: étape 5" >/dev/null
for call in takeover launched; do
  "$call" "$g"
  same "champs démesurés, ${WHERE[$call]} : la consigne est donnée, sortie 0" "$RC" "0"
  expect_bounded "champs démesurés, ${WHERE[$call]} : consigne bornée"
done
takeover "$g"
has "champs démesurés : la première ligne reste entière" "$(first "$OUT")" \
  "relève — consigne de l'étape 1 pour une session neuve, après /clear ou une reprise, lue sur le disque par forge.sh takeover"
has "champs démesurés : le début du nom est là" "$OUT" $'\n'"plugin : plugin-gros ééé"
has "champs démesurés : … le dossier reste entier" "$OUT" "é… — dossier $g"$'\n'
has "champs démesurés : le début du titre est là" "$OUT" $'\n'"étape 1 : Titre ééé"
for field in but fichiers test vérification commit; do
  has "champs démesurés : le début du champ $field est là" "$OUT" "- $field : $field ééé"
done
has "champs démesurés : la coupe est dite" "$OUT" "é…"
has "champs démesurés : les hypothèses les plus récentes, comptées" "$OUT" "dernières hypothèses du plan (8 sur 12)"
has "champs démesurés : les derniers faits, comptés" "$OUT" "derniers faits du journal (5 sur 8)"
has "champs démesurés : le dernier fait est là" "$OUT" "- 2026-12-07 | 1 | commande 8 | 1 | xéé"
has "champs démesurés : les blocages sont là" "$OUT" "blocages : étape 2 : blocage 2 éé"
has "champs démesurés : les lignes à demander sont comptées" "$OUT" "à demander : 42 ligne(s)"
has "champs démesurés : les instructions restent entières, de la première" "$(first "$(instructions "$OUT")")" "- First, a word to Soon, in French, two lines at most"
has "champs démesurés : … à la dernière" "$(last "$OUT")" "the brief of \`forge.sh handoff $g\`"
same "champs démesurés : la relève est journalisée une fois, sur une ligne en forme" "$(traces "$g" "étape 1 à faire, prise par une session neuve, après /clear ou une reprise : Titre ééé")" "1"
same "champs démesurés : le titre est coupé au journal, la coupe dite" "$(grep -c '^2026-12-07 | relève | .* : Titre é*…$' "$g/docs/memoire/JOURNAL.md")" "1"
ok "champs démesurés : la mémoire reste en forme" forge memory-check "$g"
# The brief of a resumed step keeps the bound.
forge step "$g" start 1 >/dev/null
for call in takeover launched; do
  "$call" "$g"
  has "champs démesurés, étape en cours, ${WHERE[$call]} : la consigne est une reprise" "$(first "$OUT")" "relève — consigne de l'étape 1, déjà en cours, pour une session neuve"
  expect_bounded "champs démesurés, étape en cours, ${WHERE[$call]} : consigne bornée"
done
# The step resumed is the last one left to do: the longest brief of all keeps the bound.
forge step "$g" block 5 "blocage 5 $long" >/dev/null
for call in takeover launched; do
  "$call" "$g"
  has "champs démesurés, dernière étape en cours, ${WHERE[$call]} : la consigne est une reprise" "$(first "$OUT")" "relève — consigne de l'étape 1, déjà en cours, pour une session neuve"
  expect_bounded "champs démesurés, dernière étape en cours, ${WHERE[$call]} : consigne bornée"
  same "champs démesurés, dernière étape en cours, ${WHERE[$call]} : la dernière instruction reste entière" "$(last "$OUT")" "$goes_on"
done
# No step left, oversized blockers: the one line is cut too.
forge step "$g" block 1 "blocage 1 $long" >/dev/null
takeover "$g"
same "champs démesurés, plus d'étape à faire : une seule ligne" "$(lines "$OUT")" "1"
expect_bounded "champs démesurés, plus d'étape à faire : ligne bornée"
same "champs démesurés : une ligne « relève » par état" "$(traces "$g")" "2"
ok "champs démesurés : la mémoire reste en forme en fin de parcours" forge memory-check "$g"
finish
