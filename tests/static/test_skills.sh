#!/usr/bin/env bash
# The six skills of plugin-forge: header, key rules first, every path and every forge.sh command
# they cite exists, their triggers hold, the single approval is worded as the hooks read it.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/components-form.sh"
SUITE="skills"

AUTO=(new change check)
MANUAL=(release reaudit marketplace)
REFS=(docs/QUESTIONS.md docs/PARCOURS.md)
# A skill comes back whole after a compaction only under 5,000 tokens: 4 characters a token.
MAX_CHARS=20000

# The commands the tool lists, and « help » itself, which lists them.
commands=$(bash "$PLUGIN_ROOT/scripts/forge.sh" help 2>/dev/null | awk 'NR > 1 { print $1 } END { print "help" }')
[[ -n $commands ]] && pass "forge.sh help liste ses commandes" || fail "forge.sh help liste ses commandes"

# cited_commands <file>: every « forge.sh <command> » the file cites.
cited_commands() { grep -oE 'forge\.sh"? [a-z][a-z-]+' "$1" | awk '{ print $NF }' | sort -u; }

# check_commands <label> <file>: each cited command exists.
check_commands() {
  local unknown='' name
  while IFS= read -r name; do
    [[ -z $name ]] || grep -qx "$name" <<<"$commands" || unknown+="$name "
  done < <(cited_commands "$2")
  [[ -z $unknown ]] && pass "$1 : chaque commande forge.sh citée existe" || fail "$1 : chaque commande forge.sh citée existe" "inconnue(s) : $unknown"
}

for skill in "${AUTO[@]}" "${MANUAL[@]}"; do
  file=$PLUGIN_ROOT/skills/$skill/SKILL.md
  if [[ ! -f $file ]]; then fail "skill $skill : skills/$skill/SKILL.md présent"; continue; fi
  pass "skill $skill : skills/$skill/SKILL.md présent"
  same "skill $skill : name est le nom du dossier" "$(fm_value "$file" name)" "$skill"
  [[ -n $(fm_value "$file" description) ]] && pass "skill $skill : description" || fail "skill $skill : description"
  first=$(awk 'f < 2 && $0 == "---" { f++; next } f == 2 && /^#+ / { print; exit }' "$file")
  same "skill $skill : les règles clés en tête" "$first" "## Key rules"
  size=$(wc -c <"$file")
  ((size <= MAX_CHARS)) && pass "skill $skill : revient entier après une compaction ($size caractères)" \
    || fail "skill $skill : revient entier après une compaction" "$size caractères, $MAX_CHARS au plus"
  errors=$(cited_paths "$PLUGIN_ROOT" "$file")
  [[ -z $errors ]] && pass "skill $skill : chaque chemin cité existe" || fail "skill $skill : chaque chemin cité existe" "$errors"
  grep -q '${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh' "$file" && pass "skill $skill : appelle l'outil par \${CLAUDE_PLUGIN_ROOT}" \
    || fail "skill $skill : appelle l'outil par \${CLAUDE_PLUGIN_ROOT}"
  check_commands "skill $skill" "$file"
  has "skill $skill : parle français avec Soon" "$(<"$file")" "French"
done

for skill in "${AUTO[@]}"; do
  file=$PLUGIN_ROOT/skills/$skill/SKILL.md
  [[ -f $file ]] || continue
  same "skill $skill : Claude peut le lancer" "$(fm_value "$file" disable-model-invocation)" ""
  [[ -s $PLUGIN_ROOT/tests/triggers/$skill.txt ]] && pass "skill $skill : tests/triggers/$skill.txt" || fail "skill $skill : tests/triggers/$skill.txt"
  cases=("$PLUGIN_ROOT"/evals/"$skill"-*/prompt.md)
  [[ -f ${cases[0]} ]] && pass "skill $skill : un cas d'évaluation écrit" || fail "skill $skill : un cas d'évaluation écrit" "evals/$skill-<cas>/prompt.md attendu"
done
for skill in "${MANUAL[@]}"; do
  file=$PLUGIN_ROOT/skills/$skill/SKILL.md
  [[ -f $file ]] || continue
  same "skill $skill : sur demande seulement" "$(fm_value "$file" disable-model-invocation)" "true"
done

# The discipline of questions and the path are written once, and the skills that ask read them.
for ref in "${REFS[@]}"; do
  if [[ -s $PLUGIN_ROOT/$ref ]]; then
    pass "$ref présent"
    check_commands "$ref" "$PLUGIN_ROOT/$ref"
  else fail "$ref présent"; fi
done
for skill in new change; do
  file=$PLUGIN_ROOT/skills/$skill/SKILL.md
  [[ -f $file ]] || continue
  text=$(<"$file")
  for ref in "${REFS[@]}"; do has "skill $skill : lit $ref" "$text" "\${CLAUDE_PLUGIN_ROOT}/$ref"; done
  has "skill $skill : la question de l'accord, mot pour mot" "$text" "Approuver le plan ?"
  has "skill $skill : la reprise en fait partie" "$text" "forge.sh resume"
  # The two cases, the switch and the session change are pinned in test_parcours.sh.
  has "skill $skill : sans AskUserQuestion, l'accord sur le disque décide" "$text" "Without \`AskUserQuestion\`"
  has "skill $skill : sans AskUserQuestion ni accord valide, rien n'est commité" "$text" "commit nothing, push nothing"
  has "skill $skill : la relève d'une session réveillée en fait partie" "$text" "forge.sh takeover <dir>"
  has "skill $skill : le lanceur se pose avec l'outil" "$text" "forge.sh atelier-install <dir>"
done
# new and change say the session change with the same words: the key rule « One context, one
# step » is one text, whatever its number.
switch_rule() { awk '/^## / { n++ } n == 1 && /^[0-9]+\. \*\*One context, one step/ { sub(/^[0-9]+\. /, ""); print }' "$PLUGIN_ROOT/skills/$1/SKILL.md" 2>/dev/null; }
[[ -n $(switch_rule new) ]] && same "skills new et change : la même règle clé « One context, one step »" "$(switch_rule change)" "$(switch_rule new)" \
  || fail "skills new et change : la même règle clé « One context, one step »" "règle introuvable dans skills/new/SKILL.md"

# The approval, as accord.sh and guard.sh read it.
if [[ -s $PLUGIN_ROOT/docs/QUESTIONS.md ]]; then
  text=$(<"$PLUGIN_ROOT/docs/QUESTIONS.md")
  has "QUESTIONS : la question de l'accord" "$text" "Approuver le plan ?"
  has "QUESTIONS : options « Non » puis « Oui »" "$text" "« Non » puis « Oui »"
  has "QUESTIONS : le chemin du plan dans l'option « Oui »" "$text" "docs/memoire/PLAN.md"
  has "QUESTIONS : une question par appel" "$text" "One question per call"
  has "QUESTIONS : 5 à 10 questions" "$text" "5 to 10 questions"
  has "QUESTIONS : jamais de réponse remplie par Claude" "$text" "Never set \`answers\`"
  has "QUESTIONS : l'arrêt de l'interview" "$text" "ça suffit, génère"
  has "QUESTIONS : l'option recommandée" "$text" "(Recommandé)"
  has "QUESTIONS : sans AskUserQuestion, sous accord valide, le travail continue" "$text" "commits each step"
  has "QUESTIONS : sans AskUserQuestion ni accord valide, rien n'est commité" "$text" "commit nothing, push nothing"
fi
if [[ -s $PLUGIN_ROOT/docs/PARCOURS.md ]]; then
  text=$(<"$PLUGIN_ROOT/docs/PARCOURS.md")
  for part in "## 0. Inventory, without a question" "## 1. Interview" "## 2. Cadrage, puis plan" "## 3. Un seul accord" "## 4. Travail autonome" "## 5. Bilan"; do
    has "PARCOURS : $part" "$text" "$part"
  done
  has "PARCOURS : jamais de test contourné" "$text" "never weaken, skip or disable a test"
  has "PARCOURS : les cas de blocage" "$text" "fails twice the same way"
  has "PARCOURS : le dépôt neuf porte un README seul sur main" "$text" "gh repo create soonlysoul/<nom> --private --add-readme"
  has "PARCOURS : la mise au modèle en commits séparés" "$text" "forge.sh conform <dir> --commit"
  has "PARCOURS : les gestes qui restent à Soon" "$text" "These stay Soon's"
  has "PARCOURS : la relève d'une session réveillée" "$text" "forge.sh takeover <dir>"
  has "PARCOURS : le lanceur se pose avec l'outil" "$text" "forge.sh atelier-install <dir>"
  has "PARCOURS : le /clear de Soon reprend seul" "$text" "the work goes on alone"
fi

# What each skill must keep after a compaction.
rule() { # <skill> <label> <needle>, read in the key rules alone
  local file=$PLUGIN_ROOT/skills/$1/SKILL.md rules
  [[ -f $file ]] || return 0
  rules=$(awk '/^## / { n++ } n == 1' "$file")
  has "skill $1, règles clés : $2" "$rules" "$3"
}
rule new "le disque fait foi" "ETAT.md"
rule new "jamais de réponse remplie par Claude" "never fill in the answer"
rule new "jamais de test contourné" "Never weaken, skip or disable a test"
rule new "la relève d'une session réveillée" "forge.sh takeover <dir>"
rule new "sous le lanceur : commiter l'étape, puis finir le tour" "commit the step, then end the turn"
rule new "jamais d'arrêt pour demander un /clear" "never stop to ask for a \`/clear\`"
rule change "l'audit d'abord" "AUDIT.md"
rule change "la mise au modèle en commits séparés et premiers" "chore(modele)"
rule change "jamais de test contourné" "Never weaken, skip or disable a test"
rule change "la relève d'une session réveillée" "forge.sh takeover <dir>"
rule change "sous le lanceur : commiter l'étape, puis finir le tour" "commit the step, then end the turn"
rule change "jamais d'arrêt pour demander un /clear" "never stop to ask for a \`/clear\`"
rule check "lecture seule" "Read-only"
rule release "sur demande explicite" "explicit"
rule release "étiquette et fusions restent à Soon" "never merge, never tag"
rule reaudit "le modèle ne change pas sans Soon" "never edit the model"
rule marketplace "sur demande explicite" "explicit"
rule marketplace "fusion, étiquette et push sur main restent à Soon" "never merge, never tag, never push to \`main\`"
rule marketplace "les gestes de Soon viennent de l'outil" "forge.sh market-commands"
rule marketplace "copie ouverte après l'accord" "forge.sh market-open"
rule marketplace "copie refermée" "forge.sh market-close"
rule marketplace "jamais la copie que Claude Code tient" "~/.claude/plugins/"
rule marketplace "l'état d'abord" "forge.sh market-status"
rule marketplace "un seul accord, mot pour mot" "« Approuver le plan ? »"
rule marketplace "l'option « Oui » nomme le plan du catalogue" "docs/memoire/PLAN.md"
rule marketplace "jamais de réponse remplie par Claude" "never fill in the answer"
rule marketplace "le disque fait foi" "forge.sh resume"
rule marketplace "une PR regroupe les changements" "one pull request"
rule marketplace "une PR en conflit mise à jour sans push forcé" "never by a forced push"
rule marketplace "une description vient du plugin.json" "forge.sh market-sync"
rule marketplace "sans AskUserQuestion, rien ne change" "Without \`AskUserQuestion\`"

# marketplace: the frontier with release and change, the references it reads.
if [[ -f $PLUGIN_ROOT/skills/marketplace/SKILL.md ]]; then
  file=$PLUGIN_ROOT/skills/marketplace/SKILL.md
  description=$(fm_value "$file" description)
  has "skill marketplace : sa commande dans la description" "$description" "/plugin-forge:marketplace"
  has "skill marketplace : pas pour publier (release)" "$description" "(release)"
  has "skill marketplace : pas pour changer un plugin (change)" "$description" "(change)"
  for ref in docs/QUESTIONS.md docs/MODELE.md; do has "skill marketplace : lit $ref" "$(<"$file")" "\${CLAUDE_PLUGIN_ROOT}/$ref"; done
fi

# Triggers: quoted phrases, near phrases left out, no phrase shared between two skills.
# Installed skills are left out: the suite reads no real plugin.
if out=$(PLUGIN_FORGE_SKILL_DIRS='' bash "$PLUGIN_ROOT/scripts/forge.sh" triggers "$PLUGIN_ROOT" 2>&1) && [[ $out != *"aucun skill"* ]]; then
  pass "déclencheurs : chaque phrase attendue citée, aucune phrase proche"
else fail "déclencheurs : chaque phrase attendue citée, aucune phrase proche" "${out:0:600}"; fi

# Form of the skills and of the eval cases, as check reads it.
errors=$(components_form_errors "$PLUGIN_ROOT" | grep -E '^\[(skills|chemins|composants)\]')
[[ -z $errors ]] && pass "forme des skills et des cas d'évaluation" || fail "forme des skills et des cas d'évaluation" "$errors"

# The fixtures of the eval cases: each seeds a plugin that strays from the model. Run here for
# free, in a temporary folder; the cases themselves are never run by the suite.
for fixture in "$PLUGIN_ROOT"/evals/*/fixture.sh; do
  [[ -f $fixture ]] || continue
  name=$(basename "$(dirname "$fixture")")
  grep -q "scaffold_script: fixture.sh" "$(dirname "$fixture")/case.yaml" 2>/dev/null \
    && pass "cas $name : case.yaml nomme son fixture" || fail "cas $name : case.yaml nomme son fixture"
  new_tmp
  if (cd "$TMP" && HOME=$TMP bash "$fixture") >/dev/null 2>&1; then pass "cas $name : le fixture pose son plugin"
  else fail "cas $name : le fixture pose son plugin"; continue; fi
  bash "$PLUGIN_ROOT/scripts/forge.sh" check "$TMP/demo" >/dev/null 2>&1
  same "cas $name : le plugin posé s'écarte du modèle" "$?" "1"
done
finish
