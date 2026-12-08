#!/usr/bin/env bash
# forge.sh plan-new: a plugin whose plan is finished gets a new plan for its next change. The old
# plan is kept, its approval and its red-then-green proofs do not carry over.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="nouveau plan sur un plugin déjà géré"
isolate
d=$TMP/plugin-essai; mkdir -p "$d"; m=$d/docs/memoire
forge memory-init "$d" créer plugin-essai >/dev/null
forge plan-add "$d" "Charpente" "un plugin chargeable" "plugin.json" "tests/static/test_manifest.sh" "bash tests/run-all.sh" "feat: charpente" >/dev/null
forge plan-add "$d" "Skill" "un skill" "skills/x/SKILL.md" "tests/static/test_skills.sh" "bash tests/run-all.sh" "feat: skill" >/dev/null
line=$(forge accord-line "$d")
sed -i "s/^- en attente\$/${line//\//\\/}/" "$m/PLAN.md"
forge run "$d" 1 -- false >/dev/null; forge run "$d" 1 -- true >/dev/null
forge step "$d" done 1 >/dev/null

ko "plan-new refuse tant que le plan garde une étape à faire" forge plan-new "$d" modifier
has "le refus renvoie à la reprise" "$OUT" "resume"
forge run "$d" 2 -- false >/dev/null; forge run "$d" 2 -- true >/dev/null
forge step "$d" done 2 >/dev/null
forge state "$d" phase=terminé >/dev/null
old=$(sha256sum <"$m/PLAN.md")
ok "plan-new ouvre un nouveau plan" forge plan-new "$d" modifier
same "l'ancien plan est gardé, octet pour octet" "$(sha256sum <"$m/plans/PLAN-2026-12-07.md")" "$old"
has "nouveau plan en attente d'accord" "$(cat "$m/PLAN.md")" "- en attente"
lacks "nouveau plan sans étape" "$(cat "$m/PLAN.md")" "### "
ko "l'accord de l'ancien plan ne vaut pas pour le nouveau" forge accord "$d"
has "mode du nouveau travail" "$(cat "$m/ETAT.md")" "- mode : modifier"
has "phase revenue à l'inventaire" "$(cat "$m/ETAT.md")" "- phase : inventaire"
has "le journal garde la trace" "$(cat "$m/JOURNAL.md")" "| plan | forge.sh plan-new"
ok "mémoire en forme" forge memory-check "$d"
forge plan-add "$d" "Correctif" "corriger" "skills/x/SKILL.md" "tests/static/test_skills.sh" "bash tests/run-all.sh" "fix: correctif" >/dev/null
has "le nouveau plan numérote depuis 1" "$(cat "$m/PLAN.md")" "### 1. Correctif"
ko "les preuves rouge-vert de l'ancien plan ne valent pas pour le nouveau" forge step "$d" done 1
forge run "$d" 1 -- false >/dev/null; forge run "$d" 1 -- true >/dev/null
ok "step done après un rouge puis vert du nouveau plan" forge step "$d" done 1
ok "un second plan le même jour ne recouvre pas le premier" forge plan-new "$d" modifier
same "premier plan archivé intact" "$(sha256sum <"$m/plans/PLAN-2026-12-07.md")" "$old"
[[ -f $m/plans/PLAN-2026-12-07-2.md ]] && pass "second plan archivé à côté" || fail "second plan archivé à côté"
forge plan-add "$d" "Autre" "autre" "a" "t" "v" "feat: autre" >/dev/null
ok "plan-new --abandon laisse un plan inachevé, à la demande de Soon" forge plan-new "$d" modifier --abandon
has "l'abandon est au journal" "$(cat "$m/JOURNAL.md")" "abandonnée"
finish
