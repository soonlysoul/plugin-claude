#!/usr/bin/env bash
# Reprendre (acceptance criterion d): after a cut, the work resumes from the disk — ETAT.md and
# the files it summarizes — at the right step, and no answer already written is asked again.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="reprendre après une coupure"
isolate
d=$TMP/plugin-essai; mkdir -p "$d"; m=$d/docs/memoire
# A « cut »: every command below runs in a fresh process that knows nothing but the disk.
cut() { env -i PATH="$PATH" HOME="$TMP/home" FORGE_TODAY="$FORGE_TODAY" FORGE_NOW="$FORGE_NOW" PLUGIN_FORGE_HOME="$PLUGIN_FORGE_HOME" \
  PLUGIN_FORGE_MARKETPLACE="$PLUGIN_FORGE_MARKETPLACE" PLUGIN_FORGE_INSTALLED="$PLUGIN_FORGE_INSTALLED" bash "$FORGE" "$@"; }

ko "resume sans mémoire : rien à reprendre" forge resume "$d"

# Cut during the interview: three answers given, the rest still to ask.
forge memory-init "$d" créer plugin-essai >/dev/null
forge state "$d" phase=interview >/dev/null
forge cadrage-set "$d" besoin dit "relire les migrations SQL" >/dev/null
forge cadrage-set "$d" utilisateurs dit Soon >/dev/null
forge cadrage-set "$d" "langue du plugin" dit français >/dev/null
OUT=$(cut resume "$d"); rc=$?
same "resume après une coupure pendant l'interview" "$rc" "0"
has "mode et phase lus sur le disque" "$OUT" "mode créer, phase interview"
asked=$(grep '^à demander : ' <<<"$OUT")
for key in besoin utilisateurs "langue du plugin"; do
  lacks "ligne consignée, pas redemandée : $key" "$asked" "$key"
done
for key in "phrases déclencheuses" "critères de succès" nom; do
  has "ligne encore à demander : $key" "$asked" "$key"
done
same "cadrage-pending ne liste que les questions ouvertes" "$(cut cadrage-pending "$d" | head -n 1)" "8 ligne(s) à demander"
OUT=$(cut inventory "$d")
has "inventory trouve la mémoire et renvoie à la reprise" "$OUT" "reprendre"
lacks "inventory ne propose pas de repartir de zéro" "$OUT" "à créer"
cut cadrage-set "$d" nom dit plugin-essai >/dev/null
same "une réponse de plus, une question de moins" "$(cut cadrage-pending "$d" | head -n 1)" "7 ligne(s) à demander"

# Cut during the work: step 1 done, step 2 started, its test seen red.
forge cadrage-assume "$d" "phrases déclencheuses=« relis »" "phrases proches à ne pas déclencher=« écris »" \
  "critères de succès=un DROP TABLE est signalé" "composants=skill review" >/dev/null
for step in Charpente "Skill review" "Hook garde-sql"; do
  forge plan-add "$d" "$step" "but" "fichiers" "tests/x.sh" "bash tests/run-all.sh" "feat: $step" >/dev/null
done
line=$(forge accord-line "$d"); sed -i "s/^- en attente\$/${line//\//\\/}/" "$m/PLAN.md"
forge run "$d" 1 -- false >/dev/null; forge run "$d" 1 -- true >/dev/null
forge step "$d" done 1 >/dev/null
forge step "$d" start 2 >/dev/null
forge run "$d" 2 -- bash -c 'echo "1 réussi, 2 échoués"; exit 1' >/dev/null
OUT=$(cut resume "$d")
has "phase travail" "$OUT" "phase travail"
has "étape à reprendre : celle qui était en cours" "$OUT" "étape suivante : 2. Skill review"
has "l'accord donné avant la coupure vaut toujours" "$OUT" "accord : valide"
has "plus rien à demander" "$OUT" "à demander : rien"
has "dernière vérification verte" "$OUT" "dernière vérification verte : 2026-12-07, étape 1"
has "le dernier fait du journal est rappelé" "$OUT" "1 réussi, 2 échoués"
# The red seen before the cut counts: the green after it closes the step.
cut run "$d" 2 -- true >/dev/null
OUT=$(cut step "$d" done 2); rc=$?
same "l'étape se termine après la coupure, sans refaire le rouge" "$rc" "0"
has "étape suivante après la reprise" "$(cut resume "$d")" "étape suivante : 3. Hook garde-sql"

# A cut between two writes: PLAN.md says step 3 is done, ETAT.md was not rewritten. The plan wins.
sed -i '/^### 3\. /,$s/^- statut : à faire$/- statut : fait/' "$m/PLAN.md"
has "ETAT.md en retard sur le plan" "$(cat "$m/ETAT.md")" "- étape suivante : 3. Hook garde-sql"
OUT=$(cut resume "$d")
has "resume relit le plan, pas un ETAT.md en retard" "$OUT" "étape suivante : bilan"
has "ETAT.md remis d'accord avec le plan" "$(cat "$m/ETAT.md")" "- étape suivante : bilan"

# A blocker written before the cut is still there after it.
forge state "$d" "block=gh introuvable : la PR attend" >/dev/null
has "blocage relu après la coupure" "$(cut resume "$d")" "gh introuvable"
# A cadrage that changed since the approval: the resume says the approval is stale.
cut cadrage-set "$d" besoin dit "relire et réécrire les migrations" >/dev/null
has "accord périmé signalé à la reprise" "$(cut resume "$d")" "accord : périmé"
ok "mémoire en forme après la reprise" forge memory-check "$d"
finish
