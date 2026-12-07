#!/usr/bin/env bash
# forge.sh triggers: the static, free check of what triggers each skill. It rules defects out;
# it does not prove the skill fires.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/plugin.sh"
SUITE="déclencheurs des skills"
isolate
export PLUGIN_FORGE_SKILL_DIRS="$TMP/installes"
d=$TMP/plugin-essai
make_plugin "$d"
add_skill "$d" review

ok "skill dont la description cite ses phrases : vert" forge triggers "$d"
has "skill nommé" "$OUT" "review"
skill=$d/skills/review/SKILL.md triggers=$d/tests/triggers/review.txt

case_ko() { # <label> <expected word> <snippet>
  local copy=$TMP/copie
  rm -rf "$copy"; cp -r "$d" "$copy"
  (cd "$copy" && eval "$3") >/dev/null 2>&1
  OUT=$(forge triggers "$copy" 2>&1); local rc=$?
  if [[ $rc == 1 && $OUT == *"$2"* ]]; then pass "défaut relevé : $1"
  else fail "défaut relevé : $1" "attendu exit 1 et « $2 », obtenu exit $rc : ${OUT:0:300}"; fi
}
case_ko "fichier de phrases absent" "tests/triggers/review.txt" "rm tests/triggers/review.txt"
case_ko "aucune phrase attendue" "aucune phrase" "sed -i '/^+ /d' tests/triggers/review.txt"
case_ko "aucune phrase proche" "phrase proche" "sed -i '/^- /d' tests/triggers/review.txt"
case_ko "phrase attendue que la description ne cite pas" "ne cite pas" "echo '+ vérifie ce schéma' >> tests/triggers/review.txt"
case_ko "phrase proche citée par la description" "phrase proche" "echo '- relis cette migration' >> tests/triggers/review.txt"
case_ko "ligne hors forme dans le fichier" "hors forme" "echo 'relis' >> tests/triggers/review.txt"
case_ko "description sans frontière" "frontière" "sed -i 's/ Not for writing a migration\\.//' skills/review/SKILL.md"
case_ko "description trop longue" "1 536" "sed -i \"s/^description: /description: \$(printf 'x%.0s' \$(seq 1 1600)) /\" skills/review/SKILL.md"
case_ko "phrase citée aussi par un autre skill du plugin" "aussi citée" "mkdir -p skills/audit && sed 's/^name: review/name: audit/' skills/review/SKILL.md > skills/audit/SKILL.md && cp tests/triggers/review.txt tests/triggers/audit.txt"

# A skill installed elsewhere that quotes the same phrase is a conflict; the plugin's own copy is not.
mkdir -p "$TMP/installes/cache/soon/plugin-autre/1.0.0/skills/relire"
printf -- '---\nname: relire\ndescription: Use when Soon says "relis cette migration".\n---\n' >"$TMP/installes/cache/soon/plugin-autre/1.0.0/skills/relire/SKILL.md"
ko "phrase déjà prise par un skill installé" forge triggers "$d"
has "skill installé nommé" "$OUT" "plugin-autre"
rm -rf "$TMP/installes/cache/soon/plugin-autre"
mkdir -p "$TMP/installes/cache/soon/plugin-essai/0.1.0/skills/review"
cp "$skill" "$TMP/installes/cache/soon/plugin-essai/0.1.0/skills/review/SKILL.md"
ok "la copie installée du même plugin n'est pas un conflit" forge triggers "$d"

# A manual skill is not triggered by a phrase: nothing to check.
mkdir -p "$d/skills/publier"
printf -- '---\nname: publier\ndescription: Publish on explicit request.\ndisable-model-invocation: true\n---\n\n## Key rules\n\n- On request only.\n' >"$d/skills/publier/SKILL.md"
ok "un skill manuel n'a pas de phrases à contrôler" forge triggers "$d"
has "skill manuel dit" "$OUT" "publier"
ok "un seul skill peut être contrôlé" forge triggers "$d" review
ko "skill inconnu refusé" forge triggers "$d" absent
finish
