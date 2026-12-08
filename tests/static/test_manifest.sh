#!/usr/bin/env bash
# The manifests and root files of the plugin: what every plugin of the model carries.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="manifestes et fichiers racine"
pj="$PLUGIN_ROOT/.claude-plugin/plugin.json" mj="$PLUGIN_ROOT/.claude-plugin/marketplace.json"

ok "plugin.json est un objet JSON" jq -e 'type == "object"' "$pj"
name=$(jq -r '.name // ""' "$pj" 2>/dev/null)
if [[ $name =~ ^plugin-[a-z0-9]+(-[a-z0-9]+)*$ ]]; then pass "nom plugin-<domaine> : $name"; else fail "nom plugin-<domaine>" "trouvé « $name »"; fi
ok "version SemVer" jq -e '.version | type == "string" and test("^(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?$")' "$pj"
ok "description présente" jq -e '.description | type == "string" and length > 0' "$pj"
ok "auteur Soon, sans e-mail" jq -e '.author == {name: "Soon"}' "$pj"
ok "licence déclarée" jq -e '.license | type == "string" and length > 0' "$pj"
ok "homepage et repository : le dépôt dédié" jq -e --arg r "https://github.com/soonlysoul/$name" '.homepage == $r and .repository == $r' "$pj"

ok "marketplace locale : une entrée, source ./" jq -e --arg n "$name" \
  '.owner.name == "Soon" and (.plugins | length == 1) and .plugins[0].name == $n and .plugins[0].source == "./"
   and (.plugins[0] | has("version") | not)' "$mj"

[[ -s $PLUGIN_ROOT/LICENSE ]] && pass "LICENSE présent" || fail "LICENSE présent"
[[ -s $PLUGIN_ROOT/README.md ]] && pass "README.md présent" || fail "README.md présent"
[[ -f $PLUGIN_ROOT/.gitignore ]] && pass ".gitignore présent" || fail ".gitignore présent"
version=$(jq -r '.version // ""' "$pj" 2>/dev/null)
if grep -qF "## [$version]" "$PLUGIN_ROOT/CHANGELOG.md" 2>/dev/null; then pass "CHANGELOG.md porte la version $version"; else fail "CHANGELOG.md porte la version « $version »"; fi
[[ ! -e $PLUGIN_ROOT/CLAUDE.md ]] && pass "pas de CLAUDE.md à la racine" || fail "pas de CLAUDE.md à la racine"
finish
