#!/usr/bin/env bash
# Publier: the rehearsal, the version from the commits, the CHANGELOG, the entry of the
# marketplace soon — on a throwaway plugin and a fake marketplace. Everything stays local: a
# publication leaves by branches and pull requests, the tag and the merges are Soon's.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/plugin.sh"
. "$PLUGIN_ROOT/tests/helpers/fake-gh.sh"
SUITE="préparer une publication"
isolate
GUARD="$SCRIPTS/guard.sh"
# GitHub is a fake gh, first in PATH: release-check reads the open PRs of the catalogue there,
# never on the network.
github=$TMP/github
fake_gh "$github"
d=$TMP/plugin-essai; m=$d/docs/memoire
make_plugin "$d" plugin-essai
add_skill "$d" review
git -C "$d" add -A; git -C "$d" commit -q -m "feat: skill review"
commits() { git -C "$d" rev-list --count HEAD; }
commit() { echo "$1" >>"$d/skills/review/SKILL.md"; git -C "$d" add -A; git -C "$d" commit -q -m "$1"; }

# The fake marketplace soon: a catalogue of plugins that live in their own repositories.
market=$TMP/claude-plugins
mkdir -p "$market/.claude-plugin"
jq -n '{name: "soon", description: "Plugins Claude Code de Soon.", owner: {name: "Soon"}, plugins: [
  {name: "plugin-plugin", source: {source: "github", repo: "soonlysoul/plugin-plugin"}, description: "Frame and publish plugins."},
  {name: "plugin-nixos", source: {source: "github", repo: "soonlysoul/plugin-nixos"}, description: "Gérer NixOS."}]}' >"$market/.claude-plugin/marketplace.json"
cat >"$market/README.md" <<'README'
# Marketplace Claude Code `soon`

| Plugin | Rôle | Dépôt |
| --- | --- | --- |
| `plugin-plugin` | Frame and publish plugins. | [soonlysoul/plugin-plugin](https://github.com/soonlysoul/plugin-plugin) |
| `plugin-nixos` | Gérer NixOS. | [soonlysoul/plugin-nixos](https://github.com/soonlysoul/plugin-nixos) |

## Installer sur un appareil

```bash
claude plugin marketplace add soonlysoul/claude-plugins
claude plugin install plugin-plugin@soon --scope user
claude plugin install plugin-nixos@soon --scope user
```

## Désinstaller

```bash
claude plugin uninstall plugin-plugin@soon --scope user
```
README
git_init "$market"; git -C "$market" add -A; git -C "$market" commit -q -m "catalogue"
export PLUGIN_FORGE_MARKETPLACE=$market

# The rehearsal reads and judges; it changes nothing. The open PRs of the catalogue that already
# name the plugin are said, and change no verdict.
jq -n '[{number: 4, title: "Ajoute plugin-essai", headRefName: "publication/plugin-essai"},
  {number: 5, title: "Ajoute plugin-essai-2", headRefName: "publication/autre"},
  {number: 6, title: "Descriptions", headRefName: "catalogue/plugin-essai"},
  {number: 7, title: "Retire plugin-nixos", headRefName: "catalogue/retrait"}]' >"$github/pr-open.json"
echo "brouillon" >"$d/notes.txt"
ko "release-check refuse un arbre non propre" forge release-check "$d"
has "le refus nomme l'arbre" "$OUT" "arbre"
has "PR ouverte du catalogue qui nomme le plugin dans son titre" "$OUT" "PR ouverte du catalogue qui nomme déjà plugin-essai : #4 Ajoute plugin-essai"
has "PR ouverte du catalogue qui nomme le plugin dans sa branche" "$OUT" "PR ouverte du catalogue qui nomme déjà plugin-essai : #6 Descriptions"
lacks "un nom plus long n'est pas le plugin" "$OUT" "#5"
lacks "une PR qui ne le nomme pas n'est pas citée" "$OUT" "#7"
has "les PR lues sont celles du catalogue" "$(cat "$github/calls.log")" "gh pr list --repo soonlysoul/claude-plugins --state open"
same "release-check n'écrit rien sur GitHub" "$(grep -c '^ÉCRITURE' "$github/calls.log")" "0"
rm "$d/notes.txt"
if command -v claude >/dev/null 2>&1; then
  before=$(git -C "$d" status --porcelain; commits)
  ok "release-check : première publication prête, malgré une PR ouverte qui nomme le plugin" forge release-check "$d"
  has "première publication : la version du manifeste, telle quelle" "$OUT" "première publication : 0.1.0"
  has "la suite du plugin a tourné" "$OUT" "suite verte"
  has "aucun écart au modèle" "$OUT" "aucun écart"
  has "l'entrée de la marketplace est à ajouter" "$OUT" "à ajouter"
  has "la PR ouverte est dite" "$OUT" "nomme déjà plugin-essai : #4"
  same "release-check ne change rien" "$(git -C "$d" status --porcelain; commits)" "$before"
  mv "$github/pr-open.json" "$github/pr-open.json.ecartee"
  ok "release-check : prêt quand gh échoue" forge release-check "$d"
  has "gh qui échoue : PR non vérifiées" "$OUT" "PR du catalogue non vérifiées — fake gh: no fixture pr-open.json"
  OUT=$(env PATH="$(path_without_gh)" bash "$FORGE" release-check "$d" 2>&1) \
    && pass "release-check : prêt sans gh" || fail "release-check : prêt sans gh" "${OUT:0:400}"
  has "sans gh : PR non vérifiées" "$OUT" "PR du catalogue non vérifiées — gh introuvable"
  mv "$github/pr-open.json.ecartee" "$github/pr-open.json"
  printf '# Notes\n' >"$d/CLAUDE.md"; git -C "$d" add -A; git -C "$d" commit -q -m "docs: notes"
  ko "release-check refuse un plugin qui s'écarte du modèle" forge release-check "$d"
  has "le refus nomme l'écart" "$OUT" "CLAUDE.md"
  git -C "$d" rm -q CLAUDE.md; git -C "$d" commit -q -m "docs: notes retirées"
else
  skip "release-check sur un plugin prêt" "claude introuvable"
fi

# The version follows the commits since the last tag.
ok "release-version : première publication" forge release-version "$d"
same "première publication : version du manifeste" "$OUT" "0.1.0"
git -C "$d" tag -a plugin-essai--v0.1.0 -m "plugin-essai 0.1.0"
ko "release-version : rien à publier depuis l'étiquette" forge release-version "$d"
commit "fix: une faute"
same "un correctif : version corrective" "$(forge release-version "$d")" "0.1.1"
commit "feat: une option de plus"
same "une nouveauté : version mineure" "$(forge release-version "$d")" "0.2.0"
commit "feat!: un skill retiré"
same "une rupture avant 1.0.0 : version mineure" "$(forge release-version "$d")" "0.2.0"
git -C "$d" tag -a v1.4.2 -m "ancienne forme d'étiquette"
commit "docs: une phrase"
same "une étiquette vX.Y.Z est reconnue" "$(forge release-version "$d")" "1.4.3"
commit "refactor!: un nom changé"
same "une rupture après 1.0.0 : version majeure" "$(forge release-version "$d")" "2.0.0"
git -C "$d" tag -d v1.4.2 >/dev/null

# release-prepare writes the version and the CHANGELOG entry, and commits nothing.
ko "release-prepare refuse une version hors SemVer" forge release-prepare "$d" 1.2
ko "release-prepare refuse une version qui n'avance pas" forge release-prepare "$d" 0.1.0
count=$(commits)
ok "release-prepare écrit la version proposée" forge release-prepare "$d"
same "version dans plugin.json" "$(jq -r .version "$d/.claude-plugin/plugin.json")" "0.2.0"
entry=$(sed -n '/^## \[0\.2\.0\]/,/^## \[0\.1\.0\]/p' "$d/CHANGELOG.md")
has "entrée datée du CHANGELOG" "$entry" "## [0.2.0] — 2026-12-07"
has "nouveautés sous Ajouté" "$(sed -n '/^### Ajouté/,/^### Corrigé/p' <<<"$entry")" "- une option de plus"
has "ruptures signalées" "$entry" "un skill retiré"
has "correctifs sous Corrigé" "$(sed -n '/^### Corrigé/,$p' <<<"$entry")" "- une faute"
lacks "les commits de mémoire n'entrent pas au CHANGELOG" "$entry" "memoire"
has "l'entrée précédente reste" "$(cat "$d/CHANGELOG.md")" "## [0.1.0]"
same "release-prepare ne commite rien" "$(commits)" "$count"
same "seuls le manifeste, le CHANGELOG et le journal ont changé" "$(git -C "$d" status --porcelain | awk '{print $2}' | LC_ALL=C sort | tr '\n' ' ')" ".claude-plugin/plugin.json CHANGELOG.md docs/memoire/JOURNAL.md "
ok "le plugin préparé suit toujours le modèle" forge check "$d"
ok "release-prepare deux fois : rien de plus" forge release-prepare "$d" 0.2.0
same "une seule entrée 0.2.0" "$(grep -c '^## \[0\.2\.0\]' "$d/CHANGELOG.md")" "1"
git -C "$d" add -A; git -C "$d" commit -q -m "chore(release): plugin-essai 0.2.0"

# A first publication keeps its « non publiée » entry and dates it.
f=$TMP/plugin-premier
make_plugin "$f" plugin-premier
ok "release-prepare d'une première publication" forge release-prepare "$f"
has "l'entrée « non publiée » est datée" "$(cat "$f/CHANGELOG.md")" "## [0.1.0] — 2026-12-07"
lacks "plus d'entrée « non publiée »" "$(cat "$f/CHANGELOG.md")" "non publiée"
has "son contenu reste" "$(cat "$f/CHANGELOG.md")" "- Charpente."

# The marketplace soon opens only for a publication Soon approved: mode publier, valid approval.
edit_market() { run_hook "$GUARD" "$(tool_input Edit "$(jq -nc --arg p "$market/.claude-plugin/marketplace.json" '{file_path: $p, old_string: "a", new_string: "b"}')" "$market")"; }
edit_market; expect_blocked "hors publication, la garde refuse de modifier la marketplace"
ko "release-open refusé hors du mode publier" forge release-open "$d" "$market"
has "le refus nomme le mode" "$OUT" "publier"
ko "release-entry refusé tant que la publication n'est pas ouverte" forge release-entry "$d" "$market"
forge plan-new "$d" publier >/dev/null
forge plan-add "$d" "Version 0.2.0" "version, CHANGELOG, README dans une PR" "plugin.json, CHANGELOG.md" "forge.sh release-check" "bash tests/run-all.sh" "chore(release): plugin-essai 0.2.0" >/dev/null
ko "release-open refusé sans accord" forge release-open "$d" "$market"
has "le refus nomme l'accord" "$OUT" "accord"
line=$(forge accord-line "$d"); sed -i "s/^- en attente\$/${line//\//\\/}/" "$m/PLAN.md"
ko "release-open refuse un dossier qui n'est pas la marketplace soon" forge release-open "$d" "$f"
ok "release-open ouvre la publication" forge release-open "$d" "$market"
[[ -f $market/.git/plugin-forge-publication ]] && pass "marqueur posé dans .git/ de la copie" || fail "marqueur posé dans .git/ de la copie"
same "le marqueur ne salit pas la copie" "$(git -C "$market" status --porcelain)" ""
edit_market; expect_silent_allow "publication ouverte : la garde laisse modifier la marketplace"
run_hook "$GUARD" "$(bash_input 'git push origin main' "$market")"; expect_blocked "publication ouverte : pousser sur main reste refusé"
run_hook "$GUARD" "$(bash_input 'gh pr merge 3 --squash' "$market")"; expect_blocked "publication ouverte : fusionner reste refusé"

others=$(jq -c '[.plugins[] | select(.name != "plugin-essai")]' "$market/.claude-plugin/marketplace.json")
ok "release-entry ajoute l'entrée" forge release-entry "$d" "$market"
ok "entrée : nom, source github du dépôt dédié, description du manifeste" jq -e --arg d "$(jq -r .description "$d/.claude-plugin/plugin.json")" \
  '.plugins[] | select(.name == "plugin-essai") | . == {name: "plugin-essai", source: {source: "github", repo: "soonlysoul/plugin-essai"}, description: $d}' "$market/.claude-plugin/marketplace.json"
same "les autres entrées n'ont pas bougé" "$(jq -c '[.plugins[] | select(.name != "plugin-essai")]' "$market/.claude-plugin/marketplace.json")" "$others"
has "README : ligne du tableau" "$(cat "$market/README.md")" '| `plugin-essai` | Plugin d’essai. | [soonlysoul/plugin-essai](https://github.com/soonlysoul/plugin-essai) |'
has "README : ligne d'installation" "$(cat "$market/README.md")" "claude plugin install plugin-essai@soon --scope user"
same "README : la ligne d'installation suit les autres" "$(grep -n 'plugin install' "$market/README.md" | tail -n 1 | cut -d: -f2)" "claude plugin install plugin-essai@soon --scope user"
same "release-entry ne commite rien" "$(git -C "$market" rev-list --count HEAD)" "1"
state=$(sha256sum "$market/.claude-plugin/marketplace.json" "$market/README.md")
ok "release-entry deux fois : rien de plus" forge release-entry "$d" "$market"
same "entrée inchangée" "$(sha256sum "$market/.claude-plugin/marketplace.json" "$market/README.md")" "$state"
if command -v claude >/dev/null 2>&1; then ok "la marketplace modifiée reste valide" claude plugin validate "$market" --strict
else skip "validation de la marketplace modifiée" "claude introuvable"; fi
# A description that changed is carried to the entry and to the README.
jq '.description = "Relit les migrations SQL."' "$d/.claude-plugin/plugin.json" >"$d/x.json" && mv "$d/x.json" "$d/.claude-plugin/plugin.json"
jq '.plugins[0].description = "Relit les migrations SQL."' "$d/.claude-plugin/marketplace.json" >"$d/x.json" && mv "$d/x.json" "$d/.claude-plugin/marketplace.json"
ok "release-entry met à jour une description qui a changé" forge release-entry "$d" "$market"
same "description de l'entrée" "$(jq -r '.plugins[] | select(.name == "plugin-essai") | .description' "$market/.claude-plugin/marketplace.json")" "Relit les migrations SQL."
has "description du README" "$(cat "$market/README.md")" '| `plugin-essai` | Relit les migrations SQL. |'
same "une seule ligne du tableau" "$(grep -c '^| `plugin-essai` ' "$market/README.md")" "1"

# Replacing a plugin is Soon's decision: --replaces removes the old entry and maps its name.
ok "release-entry --replaces : le plugin remplace un prédécesseur" forge release-entry "$d" "$market" --replaces plugin-plugin
ok "l'ancienne entrée est retirée, son nom renvoie au nouveau" jq -e '([.plugins[].name] | index("plugin-plugin")) == null and .renames["plugin-plugin"] == "plugin-essai"' "$market/.claude-plugin/marketplace.json"
lacks "README : l'ancien plugin n'est plus au tableau" "$(grep '^| ' "$market/README.md")" "plugin-plugin"
lacks "README : plus de ligne d'installation de l'ancien" "$(cat "$market/README.md")" "plugin install plugin-plugin@soon"
ko "--replaces refuse un nom absent de la marketplace" forge release-entry "$d" "$market" --replaces plugin-absent
if command -v claude >/dev/null 2>&1; then ok "la marketplace avec renames reste valide" claude plugin validate "$market" --strict
else skip "validation de la marketplace avec renames" "claude introuvable"; fi

ok "release-close referme la publication" forge release-close "$market"
[[ ! -e $market/.git/plugin-forge-publication ]] && pass "marqueur retiré" || fail "marqueur retiré"
edit_market; expect_blocked "publication refermée : la garde refuse à nouveau"
ok "release-close deux fois : sans erreur" forge release-close "$market"

# The bilan gives Soon the exact commands of what stays his: the merges and the tag.
ok "release-commands donne les commandes de Soon" forge release-commands "$d" --pr 12 --market-pr 7
has "fusion de la PR du plugin" "$OUT" "gh pr merge 12 --repo soonlysoul/plugin-essai"
has "étiquette de la version" "$OUT" "plugin-essai--v0.2.0"
has "l'étiquette se pose par claude plugin tag" "$OUT" "claude plugin tag"
has "fusion de la PR de la marketplace" "$OUT" "gh pr merge 7 --repo soonlysoul/claude-plugins"
has "vérification après publication" "$OUT" "claude plugin install plugin-essai@soon"
line_of() { grep -nF -- "$1" <<<"$OUT" | head -n 1 | cut -d: -f1; }
a=$(line_of 'gh pr merge 12') b=$(line_of 'claude plugin tag . --push') c=$(line_of 'gh pr merge 7')
if [[ -n $a && -n $b && -n $c ]] && ((a < b && b < c)); then pass "ordre : PR du plugin, étiquette, PR de la marketplace"
else fail "ordre : PR du plugin, étiquette, PR de la marketplace" "lignes ${a:-?}, ${b:-?}, ${c:-?}"; fi
same "release-commands n'exécute rien : aucune étiquette de plus" "$(git -C "$d" tag | tr '\n' ' ')" "plugin-essai--v0.1.0 "
finish
