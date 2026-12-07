#!/usr/bin/env bash
# plugin-forge keeps its own model: no gap, a memory in form, a README Soon can read whole —
# what the plugin does, that it succeeds plugin-plugin, the limits of its guard — and a CHANGELOG
# that names what the version carries.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="plugin-forge suit son propre modèle"
isolate
export PLUGIN_FORGE_SKILL_DIRS="$TMP/aucun-skill-installe"

same "check : aucun écart au modèle" "$(forge check "$PLUGIN_ROOT" 2>&1)" "aucun écart au modèle"
ok "mémoire en forme" forge memory-check "$PLUGIN_ROOT"
ok "déclencheurs en ordre" forge triggers "$PLUGIN_ROOT"
ok "base de faits en forme" forge facts check

readme=$(<"$PLUGIN_ROOT/README.md")
has "README : succède à plugin-plugin (critère i)" "$readme" 'succède à `plugin-plugin`'
has "README : le remplacement dans la marketplace reste à Soon" "$readme" "reste une décision de Soon"
lacks "README : plus rien « à venir »" "$readme" "à venir"
for section in "## Installation" "## Usage" "## Dépendances" "## Sécurité" "## Dépannage" "## Licence"; do
  has "README : section $section" "$readme" $'\n'"$section"$'\n'
done
for skill in new change check release reaudit; do has "README : /plugin-forge:$skill" "$readme" "/plugin-forge:$skill"; done
has "README : la ligne d'installation" "$readme" "/plugin install plugin-forge@soon"
has "README : la mémoire par plugin" "$readme" "docs/memoire/"
has "README : les leçons transverses" "$readme" "LECONS.md"
has "README : ce que la garde refuse" "$readme" "pousser sur \`main\`"
has "README : les limites de la garde" "$readme" "contournement délibéré"
has "README : le secours de l'accord" "$readme" "accord-line"
has "README : le renommage du dépôt" "$readme" "gh repo rename"
words=$(wc -w <"$PLUGIN_ROOT/README.md")
((words >= 400)) && pass "README : un vrai mode d'emploi ($words mots)" || fail "README : un vrai mode d'emploi" "$words mots, 400 au moins"
commands=$(forge help | awk 'NR > 1 { print $1 } END { print "help" }')
unknown=''
while IFS= read -r name; do
  [[ -z $name ]] || grep -qx "$name" <<<"$commands" || unknown+="$name "
done < <(grep -oE 'forge\.sh [a-z][a-z-]+' "$PLUGIN_ROOT/README.md" | awk '{ print $NF }' | sort -u)
same "README : chaque commande forge.sh citée existe" "$unknown" ""

changelog=$(<"$PLUGIN_ROOT/CHANGELOG.md")
version=$(jq -r .version "$PLUGIN_ROOT/.claude-plugin/plugin.json")
has "CHANGELOG : l'entrée de la version du manifeste" "$changelog" "## [$version]"
for word in "skills" "garde" "mémoire" "plugin-plugin" "base de faits"; do has "CHANGELOG : dit « $word »" "$changelog" "$word"; done

if command -v claude >/dev/null 2>&1; then
  ok "validation stricte verte (critère f)" claude plugin validate "$PLUGIN_ROOT" --strict
  lacks "validation : le README n'est plus jugé trop court" "$OUT" "README_TRIVIAL"
  ok "coût en contexte sous 1 000 tokens (critère f)" forge cost "$PLUGIN_ROOT"
else
  skip "validation stricte et coût" "claude introuvable"
fi
finish
