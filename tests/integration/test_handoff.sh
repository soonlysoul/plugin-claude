#!/usr/bin/env bash
# forge.sh handoff — the switch to a fresh context at a step boundary.
# Criterion « contexte c »: the switch comes at the threshold — the step boundary, read on the
# disk — and not before: refused while a step is in progress, the brief of the next step once it
# is closed, the report once the plan is finished; `step done` and `resume` announce the boundary.
# Criterion « contexte b »: after a simulated switch the work resumes from the disk — two
# processes that share nothing but the disk and the text of the brief: no question is asked
# again, no fact is lost, and the second one carries the next step to its end with nothing but
# what the brief names.
# Under the launcher — which gives its sessions its run folder in PLUGIN_FORGE_ATELIER — the
# boundary a session reaches is noted there by `step done`, in the file `frontiere`, and the line
# says to commit and to end the turn; without the launcher nothing is noted, and the line adds
# that a /clear of Soon's is enough. `resume` says the same and never notes anything.
# Everything is built under a temporary directory: no real plugin is read.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="bascule à la frontière d'étape"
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
# red <dir> <n> / green <dir> <n>: the test of the step, journaled, before and after its work.
red() { forge run "$1" "$2" -- bash "tests/etape-$2.sh" >/dev/null; }
green() { : >"$1/src/etape-$2.txt"; forge run "$1" "$2" -- bash "tests/etape-$2.sh" >/dev/null; }
# handoff <dir>: OUT and RC of forge.sh handoff.
handoff() { OUT=$(forge handoff "$1" 2>&1); RC=$?; }
# switches <dir> [n]: how many « bascule » facts the journal carries — for step n when given.
switches() { grep -c "^2026-12-07 | bascule | forge.sh handoff | - | consigne de l'étape ${2:+$2 donnée}" "$1/docs/memoire/JOURNAL.md"; }
# lines <text>: its number of lines.
lines() { grep -c '' <<<"$1"; }
# expect_brief <label> <n> <title>: exit 0 and the brief of that step.
expect_brief() {
  if [[ $RC == 0 && $OUT == *"consigne de l'étape $2 "*$'\n'"étape $2 : $3"$'\n'"- but : "* ]]; then pass "$1"
  else fail "$1" "attendu la consigne de l'étape $2, sortie 0 ; obtenu exit $RC ; ${OUT:0:300}"; fi
}
# expect_bounded <label>: a brief of 60 lines and 12,000 bytes at most, no character cut in half.
expect_bounded() {
  local LC_ALL=C count
  count=$(lines "$OUT")
  if [[ $RC == 0 && -n $OUT ]] && ((${#OUT} <= 12000 && count <= 60)) \
    && jq -e -Rs 'contains("\ufffd") | not' <<<"$OUT" >/dev/null 2>&1; then pass "$1"
  else fail "$1" "attendu 60 lignes et 12 000 octets au plus, sans caractère coupé ; obtenu exit $RC, ${#OUT} octets, $count lignes"; fi
}

echo "-- la commande"
has "forge.sh help liste handoff" "$(forge help)" $'\n''  handoff <dir> — '
handoff "$base"
same "sans mémoire : refus, sortie 2" "$RC" "2"
has "sans mémoire : le refus habituel de l'outil" "$OUT" "refusé : pas de mémoire"
bare=$base/plugin-sans-plan
mkdir -p "$bare"
forge memory-init "$bare" créer plugin-sans-plan >/dev/null
handoff "$bare"
same "plan sans étape : refus, sortie 2" "$RC" "2"
has "plan sans étape : le refus le dit" "$OUT" "refusé : "
has "plan sans étape : … et renvoie à plan-add" "$OUT" "plan-add"
OUT=$(forge handoff "$bare" --force 2>&1); RC=$?
same "un argument de trop : refus, sortie 2" "$RC" "2"
has "un argument de trop : l'usage est rappelé" "$OUT" "refusé : usage : handoff <dir>"
rm "$bare/docs/memoire/PLAN.md"
handoff "$bare"
same "sans PLAN.md : refus, sortie 2" "$RC" "2"
has "sans PLAN.md : le refus nomme le fichier" "$OUT" "PLAN.md"
same "un refus n'écrit rien au journal" "$(grep -c '^[0-9]' "$bare/docs/memoire/JOURNAL.md")" "0"

echo "-- critère c : la bascule se déclenche à la frontière d'étape, et pas avant"
c=$base/plugin-essai
mkdir -p "$c"
managed "$c" plugin-essai
approve "$c"
forge state "$c" phase=travail >/dev/null
m=$c/docs/memoire
# Before any step: the first step goes to a fresh context.
handoff "$c"
expect_brief "avant toute étape : la consigne de l'étape 1" 1 "Charpente"
same "la bascule est journalisée, sous l'étiquette « bascule »" "$(switches "$c" 1)" "1"
has "à la frontière, resume annonce la bascule" "$(forge resume "$c")" "frontière d'étape : l'étape 1 revient à un contexte neuf — forge.sh handoff $c"
# In the middle of a step: refused.
forge step "$c" start 1 >/dev/null
handoff "$c"
same "étape en cours : refus, sortie 2" "$RC" "2"
has "étape en cours : le refus nomme l'étape" "$OUT" "refusé : étape 1 en cours"
has "étape en cours : la bascule se fait à la frontière d'étape" "$OUT" "la bascule se fait à la frontière d'étape"
has "étape en cours : un contexte neuf reprend l'étape" "$OUT" "reprend l'étape (forge.sh resume $c)"
lacks "étape en cours : aucune consigne n'est donnée" "$OUT" "- but : "
lacks "étape en cours : resume n'annonce pas de bascule" "$(forge resume "$c")" "frontière d'étape"
red "$c" 1
handoff "$c"
same "test vu rouge, étape en cours : toujours refusé" "$RC" "2"
green "$c" 1
handoff "$c"
same "test vert mais étape non close : toujours refusé, pas avant le seuil" "$RC" "2"
same "un refus ne journalise aucune bascule" "$(switches "$c")" "1"
# The step is closed: the boundary.
OUT=$(forge step "$c" done 1 2>&1)
has "step done garde sa ligne" "$OUT" "étape 1 : fait — étape suivante : 2. Skill review"
has "step done annonce la frontière" "$OUT" "frontière d'étape : l'étape 2 revient à un contexte neuf — forge.sh handoff $c"
same "step done : une seule ligne de plus" "$(lines "$OUT")" "2"
handoff "$c"
expect_brief "étape finie : la consigne de l'étape suivante" 2 "Skill review"
expect_bounded "consigne bornée"
brief=$OUT
has "consigne : le nom du plugin et son dossier" "$brief" "plugin : plugin-essai — dossier $c"
has "consigne : le mode et la phase" "$brief" "mode : créer — phase : travail"
has "consigne : le but de l'étape" "$brief" "- but : relire une migration avant qu'elle tourne"
has "consigne : les fichiers de l'étape" "$brief" "- fichiers : src/etape-2.txt"
has "consigne : le test de l'étape" "$brief" "- test : tests/etape-2.sh"
has "consigne : la vérification de l'étape" "$brief" "- vérification : bash tests/etape-2.sh puis bash tests/run-all.sh"
has "consigne : le message de commit de l'étape" "$brief" "- commit : feat: skill review"
lacks "consigne : pas les champs d'une autre étape" "$brief" "un plugin chargeable"
lacks "consigne : … ni ceux de la suivante" "$brief" "refuser DROP TABLE"
has "consigne : l'accord est valide" "$brief" "accord : valide"
lacks "consigne : sous accord valide, pas de mode hypothèses" "$brief" "mode hypothèses"
has "consigne : rien à redemander" "$brief" "à demander : rien à redemander"
has "consigne : les blocages" "$brief" "blocages : aucun"
has "consigne : les derniers faits du journal" "$brief" "- 2026-12-07 | 1 | bash tests/etape-1.sh | 0 | étape 1 : 1 réussi, 0 échoué"
has "consigne : … le rouge d'avant aussi" "$brief" "- 2026-12-07 | 1 | bash tests/etape-1.sh | 1 | étape 1 : 0 réussi, 1 échoué"
has "consigne : où est le reste — le journal" "$brief" "JOURNAL.md"
has "consigne : où est le reste — les décisions" "$brief" "DECISIONS.md"
has "consigne : … sous la mémoire du plugin" "$brief" "$c/docs/memoire/"
has "instructions : l'outil" "$brief" "\`forge.sh\` stands for \`bash $root/scripts/forge.sh\`"
has "instructions : le parcours, section 4" "$brief" "$root/docs/PARCOURS.md, section 4"
has "instructions : ouvrir l'étape" "$brief" "\`forge.sh step $c start 2\`"
has "instructions : le test d'abord, vu rouge avant le travail" "$brief" "seen red: \`forge.sh run $c 2 -- "
has "instructions : la suite entière" "$brief" "\`forge.sh run $c 2 -- bash tests/run-all.sh\`"
has "instructions : un sous-agent ne commite rien et rend compte" "$brief" "A subagent commits nothing and reports"
has "instructions : la session principale relit, lance la suite, clôt et commite" "$brief" "the main session reads its work again, runs the suite, marks the step done and commits"
has "instructions : une session neuve sous accord valide clôt l'étape et commite" "$brief" "\`forge.sh step $c done 2\`"
has "instructions : … avec le message de l'étape" "$brief" "commits with the step's message"
has "instructions : ce contexte fait cette étape, puis s'arrête" "$brief" "This context does this one step, then stops"
has "instructions : la suivante revient à un autre contexte neuf" "$brief" "\`forge.sh handoff $c\`"
has "instructions : rien de consigné n'est redemandé" "$brief" "\`forge.sh cadrage-pending $c\`"
same "la bascule vers l'étape 2 est au journal" "$(switches "$c" 2)" "1"
handoff "$c"
same "un second appel à la même frontière rend la même consigne" "$OUT" "$brief"
same "… sans journaliser deux fois" "$(switches "$c" 2)" "1"
same "une ligne « bascule » par frontière passée" "$(switches "$c")" "2"
ko "la ligne « bascule » ne vaut pas preuve : step done exige toujours un rouge puis un vert" forge step "$c" done 2
ok "mémoire en forme après la bascule" forge memory-check "$c"
OUT=$(forge resume "$c")
has "resume, à la frontière : l'étape suivante" "$OUT" "étape suivante : 2. Skill review"
has "resume, à la frontière : annonce la bascule" "$OUT" "frontière d'étape : l'étape 2 revient à un contexte neuf — forge.sh handoff $c"
has "resume, après la bascule : elle est le dernier fait du journal" "$OUT" \
  "dernier fait du journal : 2026-12-07 | bascule | forge.sh handoff | - | consigne de l'étape 2 donnée à un contexte neuf : Skill review"
same "resume --read-only dit la même chose" "$(forge resume "$c" --read-only)" "$OUT"
lacks "ETAT.md ne prend pas de ligne" "$(cat "$m/ETAT.md")" "handoff"
ok "ETAT.md reste dans sa forme, 40 lignes au plus" forge memory-check "$c"
forge state "$c" phase=bilan >/dev/null
lacks "resume, hors de la phase travail : pas d'annonce" "$(forge resume "$c")" "frontière d'étape"
forge state "$c" phase=travail >/dev/null
# A blocked step is skipped: the next one left to do goes to the fresh context.
OUT=$(forge step "$c" block 2 "gh introuvable" 2>&1)
has "step block garde sa ligne" "$OUT" "étape 2 : bloqué — gh introuvable"
lacks "step block n'annonce rien : la suite dépend-elle de l'étape bloquée, l'outil ne le sait pas" "$OUT" "frontière d'étape"
handoff "$c"
expect_brief "une étape bloquée est sautée : la consigne de l'étape 3" 3 "Hook garde-sql"
has "la consigne dit le blocage" "$OUT" "blocages : étape 2 : gh introuvable"
lacks "la consigne ne confie pas l'étape bloquée" "$OUT" "étape 2 : Skill review"
same "la bascule vers l'étape 3 est au journal" "$(switches "$c" 3)" "1"
# No step left to do: no brief.
forge step "$c" start 3 >/dev/null
red "$c" 3
green "$c" 3
OUT=$(forge step "$c" done 3 2>&1)
has "step done, dernière étape à faire : sa ligne" "$OUT" "étape 3 : fait"
lacks "step done, plus d'étape à faire : pas d'annonce" "$OUT" "handoff"
before=$(switches "$c")
handoff "$c"
same "plus d'étape à faire, une bloquée : sortie 0" "$RC" "0"
same "plus d'étape à faire : une seule ligne" "$(lines "$OUT")" "1"
has "plus d'étape à faire : l'étape bloquée est nommée" "$OUT" "étape 2 : gh introuvable"
has "plus d'étape à faire : le bilan vient ensuite" "$OUT" "bilan ($root/docs/PARCOURS.md, section 5)"
lacks "plus d'étape à faire : aucune consigne" "$OUT" "- but : "
same "plus d'étape à faire : rien n'est journalisé" "$(switches "$c")" "$before"
lacks "plus d'étape à faire : resume n'annonce pas de bascule" "$(forge resume "$c")" "frontière d'étape"
# The blocked step is taken again and closed: the plan is finished.
forge step "$c" start 2 >/dev/null
handoff "$c"
same "étape reprise, en cours : refus" "$RC" "2"
red "$c" 2
green "$c" 2
OUT=$(forge step "$c" done 2 2>&1)
lacks "step done, plan fini : pas d'annonce" "$OUT" "handoff"
handoff "$c"
same "plan fini : sortie 0" "$RC" "0"
same "plan fini : une seule ligne" "$(lines "$OUT")" "1"
has "plan fini : la ligne le dit" "$OUT" "plan fini"
has "plan fini : les étapes sont comptées" "$OUT" "3 étape(s)"
has "plan fini : le bilan vient ensuite" "$OUT" "bilan ($root/docs/PARCOURS.md, section 5)"
lacks "plan fini : aucune consigne" "$OUT" "- but : "
same "plan fini : rien n'est journalisé" "$(switches "$c")" "$before"
# A new plan: the switches of the old one do not count for it.
forge state "$c" phase=terminé >/dev/null
forge plan-new "$c" modifier >/dev/null
forge plan-add "$c" "Correctif" "corriger la relecture" "src/etape-1.txt" "tests/etape-1.sh" "bash tests/run-all.sh" "fix: relecture" >/dev/null
handoff "$c"
expect_brief "nouveau plan : la consigne de sa première étape" 1 "Correctif"
has "nouveau plan : son accord est en attente" "$OUT" "accord : en attente"
same "nouveau plan : sa bascule est journalisée, celle de l'ancien ne compte pas" "$(switches "$c" 1)" "2"
ok "mémoire en forme en fin de parcours" forge memory-check "$c"

echo "-- step done à la frontière : sans lanceur, puis sous le lanceur"
# The launcher gives its sessions its run folder — an existing directory — in
# PLUGIN_FORGE_ATELIER; the platform names the session in CLAUDE_CODE_SESSION_ID.
atelier=$base/atelier
session=11111111-aaaa-4bbb-8ccc-000000000001 fresh=22222222-aaaa-4bbb-8ccc-000000000002
# The plugin every case starts from: approved, at work, step 1 in progress, its test seen red then green.
t=$base/plugin-lanceur
mkdir -p "$t"
managed "$t" plugin-lanceur
approve "$t"
forge state "$t" phase=travail >/dev/null
forge step "$t" start 1 >/dev/null
red "$t" 1
green "$t" 1
# at <name>: x, a copy of that plugin, and an empty run folder.
at() {
  x=$base/$1
  rm -rf "$x" "$atelier"
  cp -R "$t" "$x"
  mkdir -p "$atelier"
}
# under <arguments of the tool...>: the tool, run by that session of the launcher.
under() { PLUGIN_FORGE_ATELIER="$atelier" CLAUDE_CODE_SESSION_ID="$session" bash "$FORGE" "$@"; }
# noted: the note of the run folder, each line break shown as « | »; nothing when there is none.
noted() { [[ ! -f $atelier/frontiere ]] || tr '\n' '|' <"$atelier/frontiere"; }
# paths <dir>: every path under it: what a new file would add.
paths() { (cd "$1" && find . | sort); }
plain() { printf "frontière d'étape : l'étape %s revient à un contexte neuf — forge.sh handoff %s" "$1" "$2"; }
alone=" ; après un /clear de Soon, à tout moment, le travail continue seul : une session neuve prend la relève (forge.sh takeover)"
yielding() { printf "frontière d'étape : sous le lanceur, commiter l'étape, puis finir le tour — le lanceur ferme cette session et en ouvre une neuve, qui prend l'étape %s (forge.sh takeover %s)" "$1" "$2"; }

# Without the launcher: the line of before, and what a /clear does; nothing is written anywhere new.
at plugin-sans-lanceur
before=$(paths "$base")
OUT=$(CLAUDE_CODE_SESSION_ID="$session" bash "$FORGE" step "$x" done 1 2>&1)
same "sans lanceur : step done garde sa ligne" "$(sed -n 1p <<<"$OUT")" "étape 1 : fait — étape suivante : 2. Skill review"
same "sans lanceur : la ligne de frontière, mot pour mot" "$(sed -n 2p <<<"$OUT")" "$(plain 2 "$x")$alone"
same "sans lanceur : une seule ligne de plus" "$(lines "$OUT")" "2"
same "sans lanceur : rien n'est noté, aucun fichier n'apparaît nulle part" "$(paths "$base")" "$before"
same "sans lanceur : resume dit la même ligne" "$(forge resume "$x" | sed -n 3p)" "$(plain 2 "$x")$alone"
# A variable that names no existing directory is not the launcher.
for folder in "" "$base/atelier-disparu" "$x/tests/etape-1.sh"; do
  at plugin-faux-lanceur
  before=$(paths "$base")
  OUT=$(PLUGIN_FORGE_ATELIER="$folder" CLAUDE_CODE_SESSION_ID="$session" bash "$FORGE" step "$x" done 1 2>&1)
  same "PLUGIN_FORGE_ATELIER=« ${folder#"$base"/} », pas un dossier : la ligne sans lanceur" "$(sed -n 2p <<<"$OUT")" "$(plain 2 "$x")$alone"
  same "… et rien n'est noté ni créé" "$(paths "$base")" "$before"
done
# Without a valid approval nothing is committed and nothing goes on alone: the line of before, as it was.
at plugin-sans-lanceur-ni-accord
sed -i 's/^- accord : .*$/- en attente/' "$x/docs/memoire/PLAN.md"
ko "l'accord est en attente" forge accord "$x"
OUT=$(forge step "$x" done 1 2>&1)
same "sans lanceur ni accord : la ligne de frontière d'avant, telle quelle" "$(sed -n 2p <<<"$OUT")" "$(plain 2 "$x")"

# Under the launcher: the boundary this session reached is noted, and the line says what to do.
at plugin-sous-lanceur
OUT=$(under step "$x" done 1 2>&1)
same "sous le lanceur : step done garde sa ligne" "$(sed -n 1p <<<"$OUT")" "étape 1 : fait — étape suivante : 2. Skill review"
same "sous le lanceur : la ligne de frontière, mot pour mot" "$(sed -n 2p <<<"$OUT")" "$(yielding 2 "$x")"
same "sous le lanceur : une seule ligne de plus" "$(lines "$OUT")" "2"
same "sous le lanceur : la note — le dossier du plugin, la session, l'étape suivante" "$(noted)" "$x|$session|2|"
same "… en trois lignes" "$(grep -c '' "$atelier/frontiere")" "3"
same "… seule dans le dossier du lanceur : aucun fichier temporaire n'y reste" "$(ls -A "$atelier")" "frontiere"
lacks "rien de la note ne va dans la mémoire du plugin" "$(cat "$x"/docs/memoire/*.md)" "$session"
ok "la mémoire reste en forme" forge memory-check "$x"
# resume shares the line: for the session of the note the same words, for any other the line
# without the launcher — and it never writes the note.
kept=$(cksum <"$atelier/frontiere")
: >"$base/apres-la-note"
same "resume, par la session de la note : la même ligne" "$(under resume "$x" | sed -n 3p)" "$(yielding 2 "$x")"
same "resume --read-only, par la session de la note : la même ligne" "$(under resume "$x" --read-only | sed -n 3p)" "$(yielding 2 "$x")"
same "resume, par une autre session du lanceur : la ligne sans lanceur" \
  "$(PLUGIN_FORGE_ATELIER="$atelier" CLAUDE_CODE_SESSION_ID="$fresh" bash "$FORGE" resume "$x" | sed -n 3p)" "$(plain 2 "$x")$alone"
same "resume, sous le lanceur sans identifiant de session : la ligne sans lanceur" \
  "$(PLUGIN_FORGE_ATELIER="$atelier" bash "$FORGE" resume "$x" | sed -n 3p)" "$(plain 2 "$x")$alone"
same "resume ne touche pas à la note" "$(cksum <"$atelier/frontiere") $(find "$atelier" -newer "$base/apres-la-note")" "$kept "
rm "$atelier/frontiere"
same "resume, à une frontière sous le lanceur, sans note : la ligne sans lanceur" "$(under resume "$x" | sed -n 3p)" "$(plain 2 "$x")$alone"
same "… et resume ne note rien : seul step done dit que cette session a atteint la frontière" "$(ls -A "$atelier")" ""
# The next steps under the launcher: a step that starts leaves no note, a blocked one notes
# nothing, the next boundary replaces the note, the last step leaves none.
OUT=$(under step "$x" done 1 2>&1)
same "step done relancé à la même frontière : la même note" "$(noted)" "$x|$session|2|"
OUT=$(under step "$x" start 2 2>&1)
same "step start garde sa ligne" "$OUT" "étape 2 : en cours — étape suivante : 2. Skill review"
same "step start retire la note : la session n'est plus à une frontière" "$(ls -A "$atelier")" ""
red "$x" 2
green "$x" 2
OUT=$(PLUGIN_FORGE_ATELIER="$atelier" CLAUDE_CODE_SESSION_ID="$fresh" bash "$FORGE" step "$x" done 2 2>&1)
same "la frontière suivante, par une autre session : sa ligne" "$(sed -n 2p <<<"$OUT")" "$(yielding 3 "$x")"
same "… et sa note" "$(noted)" "$x|$fresh|3|"
same "resume, par la session d'avant : la note n'est plus la sienne" "$(under resume "$x" | sed -n 3p)" "$(plain 3 "$x")$alone"
OUT=$(under step "$x" start 3 2>&1)
red "$x" 3
green "$x" 3
printf '%s\n%s\n%s\n' "$x" "$session" 3 >"$atelier/frontiere"
OUT=$(under step "$x" done 3 2>&1)
same "plan fini sous le lanceur : step done ne dit que sa ligne" "$OUT" "étape 3 : fait — étape suivante : bilan — plus d'étape à faire"
same "plan fini sous le lanceur : aucune note, et celle qui restait est retirée" "$(ls -A "$atelier")" ""
at plugin-bloque-sous-lanceur
OUT=$(under step "$x" block 1 "prérequis absent" 2>&1)
lacks "step block sous le lanceur n'annonce rien" "$OUT" "frontière d'étape"
same "step block sous le lanceur ne note rien" "$(ls -A "$atelier")" ""
# Without a session identifier the note carries an empty line: nothing says whose boundary it
# is, the launcher will not switch, and the line is the one without the launcher.
at plugin-sans-session
OUT=$(PLUGIN_FORGE_ATELIER="$atelier" bash "$FORGE" step "$x" done 1 2>&1)
same "sous le lanceur, sans CLAUDE_CODE_SESSION_ID : une ligne de session vide" "$(noted)" "$x||2|"
same "… et la ligne sans lanceur" "$(sed -n 2p <<<"$OUT")" "$(plain 2 "$x")$alone"
# Without a valid approval the boundary is noted all the same — it is a fact, and the Stop hook
# checks the approval —, and the line stays the one of before: nothing is committed.
at plugin-sous-lanceur-sans-accord
sed -i 's/^- accord : .*$/- en attente/' "$x/docs/memoire/PLAN.md"
OUT=$(under step "$x" done 1 2>&1)
same "sous le lanceur, sans accord : la frontière est notée" "$(noted)" "$x|$session|2|"
same "… et la ligne de frontière d'avant, telle quelle" "$(sed -n 2p <<<"$OUT")" "$(plain 2 "$x")"
# A run folder that cannot be written: the step is closed all the same, and nothing is promised.
at plugin-lanceur-fige
chmod 555 "$atelier"
if (: >"$atelier/essai-d-ecriture") 2>/dev/null; then
  rm -f "$atelier/essai-d-ecriture"
  skip "dossier du lanceur impossible à écrire" "ce compte écrit partout, les droits n'y font rien"
else
  OUT=$(under step "$x" done 1 2>&1); RC=$?
  same "dossier du lanceur impossible à écrire : step done clôt l'étape, sortie 0" "$RC | $(sed -n 1p <<<"$OUT")" "0 | étape 1 : fait — étape suivante : 2. Skill review"
  same "… sans rien promettre : la ligne sans lanceur" "$(sed -n 2p <<<"$OUT")" "$(plain 2 "$x")$alone"
  same "… en deux lignes, sans un mot d'erreur" "$(lines "$OUT")" "2"
fi
chmod 755 "$atelier"

echo "-- sans accord valide : mode hypothèses"
h=$base/plugin-hypotheses
mkdir -p "$h"
managed "$h" plugin-hypotheses
forge state "$h" phase=travail >/dev/null
handoff "$h"
expect_brief "accord en attente : la consigne est donnée" 1 "Charpente"
has "accord en attente : la consigne le dit" "$OUT" "accord : en attente"
has "accord en attente : mode hypothèses" "$OUT" "mode hypothèses"
has "accord en attente : rien n'est commité, rien n'est poussé" "$OUT" "rien n'est commité, rien n'est poussé"
lacks "accord en attente : pas de commit dans les instructions" "$OUT" "commits with the step's message"
has "accord en attente : les instructions le disent aussi" "$OUT" "commits nothing, pushes nothing"
approve "$h"
handoff "$h"
has "accord donné : valide" "$OUT" "accord : valide"
forge cadrage-set "$h" besoin dit "relire et réécrire les migrations" >/dev/null
handoff "$h"
has "cadrage changé depuis l'accord : périmé" "$OUT" "accord : périmé"
has "accord périmé : mode hypothèses" "$OUT" "mode hypothèses"
has "accord périmé : rien n'est commité, rien n'est poussé" "$OUT" "rien n'est commité, rien n'est poussé"
same "trois appels à la même frontière : une seule ligne au journal" "$(switches "$h")" "1"
# Lines still to ask: the brief lists them, and nothing else is to be asked.
i=$base/plugin-interview
mkdir -p "$i"
forge memory-init "$i" créer plugin-interview >/dev/null
forge cadrage-set "$i" besoin dit "relire les migrations SQL" >/dev/null
forge plan-add "$i" "Charpente" but fichiers tests/x.sh "bash tests/run-all.sh" "feat: charpente" >/dev/null
handoff "$i"
asked=$(grep '^à demander : ' <<<"$OUT")
has "lignes encore à demander : comptées" "$asked" "11 ligne(s)"
has "lignes encore à demander : nommées" "$asked" "critères de succès"
lacks "une ligne consignée n'est pas à redemander" "$asked" "besoin"
lacks "lignes encore à demander : la consigne ne dit pas « rien à redemander »" "$OUT" "rien à redemander"

echo "-- critère b : après une bascule simulée, le travail reprend depuis le disque"
# Two contexts: two processes without a common environment. The first one does the interview, the
# plan and step 1, then takes the brief at the boundary; the second one receives the text of the
# brief — a file, its only argument — and knows nothing else but the disk.
b=$base/plugin-relais
mkdir -p "$b"
step_tests "$b"
cat >"$base/contexte-1.sh" <<'CONTEXT'
#!/usr/bin/env bash
# First context. Arguments: the tool, the plugin's folder, the file that receives the brief.
tool=$1 d=$2 brief=$3
forge() { bash "$tool" "$@"; }
forge memory-init "$d" créer plugin-relais
forge state "$d" phase=interview
forge cadrage-set "$d" besoin dit "relire les migrations SQL avant qu'elles tournent"
forge cadrage-set "$d" utilisateurs dit Soon
forge cadrage-set "$d" "phrases déclencheuses" dit "« relis cette migration »"
forge cadrage-set "$d" "phrases proches à ne pas déclencher" dit "« écris une migration »"
forge cadrage-set "$d" "hors périmètre" dit "écrire une migration"
forge cadrage-set "$d" "critères de succès" dit "un DROP TABLE est signalé"
forge cadrage-set "$d" composants dit "skill review ; hook garde-sql"
forge cadrage-set "$d" "mémoire à l'usage" dit aucune
forge cadrage-set "$d" "évals payantes" dit "« Non »"
forge cadrage-set "$d" "langue du plugin" dit français
forge cadrage-set "$d" nom dit plugin-relais
forge cadrage-set "$d" "visibilité du dépôt" dit privé
forge decide "$d" "Quel moteur SQL ?" PostgreSQL MySQL "le seul que Soon emploie" Soon oui
forge journal "$d" inventaire "gh --version" 0 "gh 2.63.0 trouvé"
forge journal "$d" interview "question sur le moteur" - "Soon : PostgreSQL seulement"
forge state "$d" phase=plan
forge plan-add "$d" "Charpente" "un plugin chargeable" "src/etape-1.txt" "tests/etape-1.sh" "bash tests/run-all.sh" "feat: charpente du plugin"
forge plan-add "$d" "Skill review" "relire une migration avant qu'elle tourne" "src/etape-2.txt" "tests/etape-2.sh" "bash tests/run-all.sh" "feat: skill review"
forge plan-add "$d" "Hook garde-sql" "refuser DROP TABLE" "src/etape-3.txt" "tests/etape-3.sh" "bash tests/run-all.sh" "feat: hook garde-sql"
forge plan-note "$d" hypothèse "les migrations sont sous db/migrate"
forge journal "$d" cadrage "relecture du cadrage" 0 "12 lignes dites, aucune à demander"
# Soon's « Oui », as the approval hook leaves it in PLAN.md.
line=$(forge accord-line "$d")
sed -i "s/^- en attente\$/${line//\//\\/}/" "$d/docs/memoire/PLAN.md"
forge journal "$d" accord "Approuver le plan" 0 "Soon : « Oui », sans note"
forge state "$d" phase=travail
forge step "$d" start 1
forge run "$d" 1 -- bash tests/etape-1.sh
: >"$d/src/etape-1.txt"
forge run "$d" 1 -- bash tests/etape-1.sh
forge journal "$d" 1 "relecture de l'étape" 0 "le fichier de chaque étape vit sous src/"
forge step "$d" done 1
# The boundary: the brief of the next step, for the context that follows.
forge handoff "$d" >"$brief"
CONTEXT
cat >"$base/contexte-2.sh" <<'CONTEXT'
#!/usr/bin/env bash
# Second context. Its only argument: the file that holds the text of the brief. Everything it
# uses — the tool, the folder, the step, its test, its file — is read in that text.
brief=$(<"$1")
tool=$(sed -n 's/.*`forge\.sh` stands for `bash \([^`]*\)`.*/\1/p' <<<"$brief" | head -n 1)
d=$(sed -n 's/^plugin : .* — dossier //p' <<<"$brief" | head -n 1)
n=$(sed -n 's/^étape \([0-9][0-9]*\) : .*/\1/p' <<<"$brief" | head -n 1)
test=$(sed -n 's/^- test : //p' <<<"$brief" | head -n 1)
file=$(sed -n 's/^- fichiers : //p' <<<"$brief" | head -n 1)
[[ -f $tool && -d $d && -n $n && -n $test && -n $file ]] || { echo "consigne illisible"; exit 1; }
forge() { bash "$tool" "$@"; }
echo "outil=$tool"
echo "dossier=$d"
echo "étape=$n"
echo "à-demander=$(forge cadrage-pending "$d" | head -n 1)"
echo "reprise=$(forge resume "$d" | grep '^étape suivante : ')"
forge step "$d" start "$n" >/dev/null 2>&1; echo "start=$?"
forge run "$d" "$n" -- bash "$test" >/dev/null 2>&1; echo "rouge=$?"
: >"$d/$file"
forge run "$d" "$n" -- bash "$test" >/dev/null 2>&1; echo "vert=$?"
forge step "$d" done "$n" 2>&1; echo "done=$?"
CONTEXT
# context <script> <arguments...>: a process that shares nothing with this one but the disk — and
# the clock and the isolation of the suite, which are not a context.
context() {
  env -i PATH="$PATH" HOME="$base/user-home" FORGE_TODAY="$FORGE_TODAY" FORGE_NOW="$FORGE_NOW" PLUGIN_FORGE_HOME="$PLUGIN_FORGE_HOME" \
    PLUGIN_FORGE_MARKETPLACE="$PLUGIN_FORGE_MARKETPLACE" PLUGIN_FORGE_INSTALLED="$PLUGIN_FORGE_INSTALLED" \
    PLUGIN_FORGE_SKILL_DIRS="$PLUGIN_FORGE_SKILL_DIRS" bash "$@"
}
context "$base/contexte-1.sh" "$FORGE" "$b" "$base/consigne.txt" >"$base/contexte-1.log" 2>&1
same "contexte 1 : la consigne est prise à la frontière, sortie 0" "$?" "0"
brief=$(cat "$base/consigne.txt" 2>/dev/null)
m=$b/docs/memoire
has "la consigne est celle de l'étape 2" "$brief" $'\n'"étape 2 : Skill review"$'\n'
# No question asked again: every answer of the first context is on the disk, and the brief says so.
same "les 12 réponses du contexte 1 sont au cadrage" "$(grep -c ' — \[dit\] 2026-12-07$' "$m/CADRAGE.md")" "12"
has "la consigne dit qu'il n'y a rien à redemander" "$brief" "à demander : rien à redemander"
# No fact lost: the facts and the decision of the first context are on the disk, the last ones in
# the brief, which says where the rest is.
journal=$(cat "$m/JOURNAL.md")
for fact in "gh 2.63.0 trouvé" "Soon : PostgreSQL seulement" "12 lignes dites, aucune à demander" "Soon : « Oui », sans note" \
  "| 1 | bash tests/etape-1.sh | 1 | étape 1 : 0 réussi, 1 échoué" "| 1 | bash tests/etape-1.sh | 0 | étape 1 : 1 réussi, 0 échoué" \
  "le fichier de chaque étape vit sous src/"; do
  has "fait du contexte 1 sur le disque : $fact" "$journal" "$fact"
done
has "la décision du contexte 1 est sur le disque" "$(cat "$m/DECISIONS.md")" "## 2026-12-07 — Quel moteur SQL ?"
for fact in "12 lignes dites, aucune à demander" "Soon : « Oui », sans note" "| 1 | bash tests/etape-1.sh | 1 | étape 1 : 0 réussi, 1 échoué" \
  "| 1 | bash tests/etape-1.sh | 0 | étape 1 : 1 réussi, 0 échoué" "le fichier de chaque étape vit sous src/"; do
  has "dernier fait dans la consigne : $fact" "$brief" "$fact"
done
has "la consigne dit combien de faits elle porte" "$brief" "derniers faits du journal (5 sur 7)"
lacks "un fait plus ancien n'est pas dans la consigne" "$brief" "gh 2.63.0 trouvé"
has "… la consigne dit où il est" "$brief" "$m/ : JOURNAL.md"
has "la consigne dit où sont les décisions" "$brief" "DECISIONS.md (1 décision(s))"
has "la consigne porte l'hypothèse du plan" "$brief" "- hypothèse : les migrations sont sous db/migrate"
# The resume hook, for a session that starts there, names the same step and the same switch.
run_hook "$SCRIPTS/resume.sh" "$(jq -nc --arg d "$b" '{session_id: "test", cwd: $d, hook_event_name: "SessionStart", source: "startup"}')" -i "PATH=$PATH"
has "le hook de reprise nomme la même étape que la consigne" "$HOOK_STDOUT" "étape suivante : 2. Skill review"
has "le hook de reprise annonce la même bascule" "$HOOK_STDOUT" "frontière d'étape : l'étape 2 revient à un contexte neuf — forge.sh handoff $b"
cadrage=$(cksum <"$m/CADRAGE.md")
decisions=$(cksum <"$m/DECISIONS.md")
facts=$(grep -c '^[0-9]' "$m/JOURNAL.md")
# The second context: the brief, the disk, nothing else.
result=$(context "$base/contexte-2.sh" "$base/consigne.txt" 2>&1)
has "contexte 2 : l'outil vient de la consigne" "$result" "outil=$root/scripts/forge.sh"
has "contexte 2 : le dossier vient de la consigne" "$result" "dossier=$b"
has "contexte 2 : l'étape vient de la consigne" "$result" "étape=2"
has "contexte 2 : cadrage-pending ne trouve aucune question à reposer" "$result" "à-demander=0 ligne(s) à demander"
has "contexte 2 : resume nomme la même étape que la consigne" "$result" "reprise=étape suivante : 2. Skill review"
has "contexte 2 : il ouvre l'étape" "$result" "start=0"
has "contexte 2 : le test de la consigne est vu rouge" "$result" "rouge=1"
has "contexte 2 : … puis vert" "$result" "vert=0"
has "contexte 2 : il mène l'étape à son terme" "$result" "done=0"
has "contexte 2 : step done lui annonce la frontière suivante" "$result" "frontière d'étape : l'étape 3 revient à un contexte neuf — forge.sh handoff $b"
same "l'étape 2 est faite, sur le disque" "$(sed -n '/^### 2\. /,/^### 3\. /s/^- statut : //p' "$m/PLAN.md")" "fait"
journal=$(cat "$m/JOURNAL.md")
has "le rouge du contexte 2 est au journal" "$journal" "| 2 | bash tests/etape-2.sh | 1 | étape 2 : 0 réussi, 1 échoué"
has "le vert du contexte 2 est au journal" "$journal" "| 2 | bash tests/etape-2.sh | 0 | étape 2 : 1 réussi, 0 échoué"
same "aucune question répétée : le cadrage n'a pas bougé" "$(cksum <"$m/CADRAGE.md")" "$cadrage"
same "aucune décision perdue ni refaite" "$(cksum <"$m/DECISIONS.md")" "$decisions"
same "aucun fait perdu : le journal n'a fait que grandir, de deux faits" "$(grep -c '^[0-9]' "$m/JOURNAL.md")" "$((facts + 2))"
ok "l'accord donné au contexte 1 vaut toujours" forge accord "$b"
ok "mémoire en forme après la bascule" forge memory-check "$b"
handoff "$b"
expect_brief "à la frontière suivante : la consigne de l'étape 3" 3 "Hook garde-sql"
has "… qui porte le dernier fait du contexte 2" "$OUT" "| 2 | bash tests/etape-2.sh | 0 | étape 2 : 1 réussi, 0 échoué"
[[ ! -e $base/user-home ]] && pass "rien n'est créé dans le dossier personnel" || fail "rien n'est créé dans le dossier personnel"

echo "-- consigne bornée"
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
handoff "$g"
same "champs démesurés : la consigne est donnée, sortie 0" "$RC" "0"
has "champs démesurés : le début du nom est là" "$OUT" $'\n'"plugin : plugin-gros ééé"
has "champs démesurés : … le dossier reste entier" "$OUT" "é… — dossier $g"$'\n'
has "champs démesurés : le début du titre est là" "$OUT" $'\n'"étape 1 : Titre ééé"
expect_bounded "champs démesurés : consigne bornée"
for field in but fichiers test vérification commit; do
  has "champs démesurés : le début du champ $field est là" "$OUT" "- $field : $field ééé"
done
has "champs démesurés : la coupe est dite" "$OUT" "é…"
has "champs démesurés : les hypothèses les plus récentes, comptées" "$OUT" "dernières hypothèses du plan (8 sur 12)"
has "champs démesurés : la dernière hypothèse est là" "$OUT" "- hypothèse : hypothèse 12 éé"
lacks "champs démesurés : une hypothèse plus ancienne reste sur le disque" "$OUT" "- hypothèse : hypothèse 4 éé"
has "champs démesurés : les derniers faits, comptés" "$OUT" "derniers faits du journal (5 sur 8)"
has "champs démesurés : le dernier fait est là" "$OUT" "- 2026-12-07 | 1 | commande 8 | 1 | xéé"
has "champs démesurés : les blocages sont là" "$OUT" "blocages : étape 2 : blocage 2 éé"
has "champs démesurés : les lignes à demander sont comptées" "$OUT" "à demander : 42 ligne(s)"
has "champs démesurés : les instructions restent entières" "$OUT" "This context does this one step, then stops"
has "champs démesurés : … jusqu'à la dernière" "$(tail -n 1 <<<"$OUT")" "\`forge.sh handoff $g\`"
same "champs démesurés : la bascule est journalisée, sur une ligne en forme" "$(switches "$g" 1)" "1"
ok "champs démesurés : la mémoire reste en forme" forge memory-check "$g"
finish
