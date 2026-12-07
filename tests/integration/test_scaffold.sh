#!/usr/bin/env bash
# forge.sh scaffold: the frame of a plugin of the model, which passes its own suite.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="charpente d'un plugin généré"
isolate
d=$TMP/plugin-essai

ko "nom hors forme refusé" forge scaffold "$TMP/x" essai "Un essai."
ko "nom qui se lit comme un plugin d'Anthropic refusé" forge scaffold "$TMP/y" plugin-claude "Un essai."
[[ ! -e $TMP/x/.claude-plugin && ! -e $TMP/y/.claude-plugin ]] && pass "un refus n'écrit rien" || fail "un refus n'écrit rien"
ok "scaffold pose la charpente" forge scaffold "$d" plugin-essai "Relit les migrations SQL."
for f in .claude-plugin/plugin.json .claude-plugin/marketplace.json LICENSE README.md CHANGELOG.md .gitignore \
  tests/run-all.sh tests/lib.sh tests/memory-form.sh tests/components-form.sh tests/static/test_manifest.sh \
  tests/static/test_memory.sh tests/static/test_components.sh docs/memoire/ETAT.md docs/memoire/CADRAGE.md; do
  [[ -s $d/$f ]] && pass "$f écrit" || fail "$f écrit"
done
has "licence MIT au nom de Soon, année du jour" "$(cat "$d/LICENSE")" "Copyright (c) 2026 Soon"
has "la suite d'un plugin généré alerte sans échouer au-delà du budget" "$(cat "$d/tests/run-all.sh")" "OVER_BUDGET=alert"
has "README en français par défaut" "$(cat "$d/README.md")" "## Dépannage"
[[ ! -d $d/.git ]] && pass "scaffold ne crée pas de dépôt et ne commite rien" || fail "scaffold ne crée pas de dépôt et ne commite rien"
ko "scaffold refuse un plugin existant" forge scaffold "$d" plugin-essai "Autre."

ko "charpente neuve : le README reste à compléter" forge check "$d"
same "c'est le seul écart" "$(grep -c '^\[' <<<"$OUT")" "1"
has "écart du README" "$OUT" "[racine] README.md"
sed -i -E 's/^(À compléter).*/Demande « relis cette migration ».\n/' "$d/README.md"
ok "README complété : aucun écart" forge check "$d"

if command -v claude >/dev/null 2>&1; then
  ok "validation stricte du plugin généré" claude plugin validate "$d" --strict
  OUT=$(bash "$d/tests/run-all.sh" 2>&1); rc=$?
  same "la suite du plugin généré est verte" "$rc" "0"
  has "verdict de la suite" "$(tail -n 1 <<<"$OUT")" "suite verte"
else
  skip "validation stricte et suite du plugin généré" "claude introuvable"
fi

# The scaffold keeps a memory and a README that already exist.
e=$TMP/plugin-depot; mkdir -p "$e"
printf '# plugin-depot\n\nDéjà écrit par Soon.\n' >"$e/README.md"
forge memory-init "$e" créer plugin-depot >/dev/null
forge cadrage-set "$e" besoin dit "un besoin déjà dit" >/dev/null
ok "scaffold dans un dépôt qui a déjà sa mémoire" forge scaffold "$e" plugin-depot "Un essai." --lang anglais
has "mémoire gardée" "$(cat "$e/docs/memoire/CADRAGE.md")" "un besoin déjà dit"
has "README de Soon gardé" "$(cat "$e/README.md")" "Déjà écrit par Soon."
finish
