#!/usr/bin/env bash
# Catalogue: the marketplace soon as a work of its own. Its memory lives in plugin-forge's data
# folder, not in a plugin; a git copy of the catalogue opens to the work only under the valid
# approval of that catalogue plan, with the marker the guard reads, and closes again. Everything is
# built under a temporary directory: no real copy of the catalogue is read or touched.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="travail sur le catalogue"
isolate
GUARD="$SCRIPTS/guard.sh"

# The memory of the catalogue: in plugin-forge's data folder, which isolate moves under TMP.
ok "market-home donne le dossier du catalogue" forge market-home
home=$OUT m=$OUT/docs/memoire
same "market-home : sous le dossier de données de plugin-forge" "$home" "$PLUGIN_FORGE_HOME/marketplace"
[[ $home == "$TMP"/* ]] && pass "market-home : isolé sous le dossier temporaire" || fail "market-home : isolé sous le dossier temporaire" "$home"
[[ -d $home ]] && pass "market-home pose le dossier" || fail "market-home pose le dossier"
same "sans PLUGIN_FORGE_HOME : sous XDG_DATA_HOME" "$(env -u PLUGIN_FORGE_HOME XDG_DATA_HOME="$TMP/donnees" bash "$FORGE" market-home)" \
  "$TMP/donnees/plugin-forge/marketplace"
same "sans XDG_DATA_HOME : sous ~/.local/share" "$(env -u PLUGIN_FORGE_HOME -u XDG_DATA_HOME HOME="$TMP/maison" bash "$FORGE" market-home)" \
  "$TMP/maison/.local/share/plugin-forge/marketplace"

# A fake copy of the catalogue: a git clone of soonlysoul/claude-plugins, on a work branch.
copy=$TMP/claude-plugins
mkdir -p "$copy/.claude-plugin"
jq -n '{name: "soon", description: "Plugins Claude Code de Soon.", owner: {name: "Soon"}, plugins: [
  {name: "plugin-nixos", source: {source: "github", repo: "soonlysoul/plugin-nixos"}, description: "Gérer NixOS."}]}' \
  >"$copy/.claude-plugin/marketplace.json"
printf '# Marketplace Claude Code `soon`\n' >"$copy/README.md"
git_init "$copy"; git -C "$copy" add -A; git -C "$copy" commit -q -m "catalogue"
git -C "$copy" switch -q -c catalogue/descriptions
mark=$copy/.git/plugin-forge-publication
# Folders that are not a git copy of the catalogue soon.
plain=$TMP/ailleurs other=$TMP/autre-catalogue nogit=$TMP/catalogue-sans-git
mkdir -p "$plain" "$other/.claude-plugin" "$nogit/.claude-plugin"
jq -n '{name: "autre", owner: {name: "X"}, plugins: []}' >"$other/.claude-plugin/marketplace.json"
git_init "$other"
cp "$copy/.claude-plugin/marketplace.json" "$nogit/.claude-plugin/"

edit_copy() { run_hook "$GUARD" "$(tool_input Edit "$(jq -nc --arg p "$copy/.claude-plugin/marketplace.json" '{file_path: $p, old_string: "a", new_string: "b"}')" "$copy")"; }
in_copy() { run_hook "$GUARD" "$(bash_input "$1" "$copy")"; }
approve() { local line; line=$(forge accord-line "$home"); sed -i "s/^- en attente\$/${line//\//\\/}/" "$m/PLAN.md"; }

echo "-- copie fermée"
edit_copy; expect_blocked "copie fermée : la garde refuse de modifier le catalogue"
in_copy 'git commit -am "aligne les descriptions"'; expect_blocked "copie fermée : la garde refuse un commit"
in_copy 'git push -u origin catalogue/descriptions'; expect_blocked "copie fermée : la garde refuse de pousser une branche"

echo "-- mémoire en mode catalogue"
ko "market-open refusé sans mémoire du catalogue" forge market-open "$copy"
has "le refus nomme la mémoire à poser" "$OUT" "memory-init"
[[ ! -e $mark ]] && pass "sans mémoire : aucun marqueur" || fail "sans mémoire : aucun marqueur"
ok "memory-init en mode catalogue" forge memory-init "$home" catalogue soon
same "ETAT.md : mode catalogue" "$(sed -n 's/^- mode : //p' "$m/ETAT.md")" "catalogue"
ok "la mémoire du catalogue est en forme" forge memory-check "$home"
ok "state garde le mode catalogue" forge state "$home" mode=catalogue phase=plan
ok "resume lit la mémoire du catalogue" forge resume "$home"
has "resume dit le mode catalogue" "$OUT" "mode catalogue"
ko "mode inconnu toujours refusé" forge state "$home" mode=catalog
forge plan-add "$home" "Descriptions alignées" "les descriptions du catalogue suivent les plugin.json" ".claude-plugin/marketplace.json, README.md" \
  "forge.sh market-status" "claude plugin validate . --strict" "fix(catalogue): descriptions alignées" >/dev/null
ok "la mémoire du catalogue reste en forme avec un plan" forge memory-check "$home"

echo "-- ouverture refusée"
ko "market-open refusé sans accord" forge market-open "$copy"
has "le refus nomme l'accord" "$OUT" "accord"
[[ ! -e $mark ]] && pass "sans accord : aucun marqueur" || fail "sans accord : aucun marqueur"
approve
ok "l'accord du plan de catalogue est valide" forge accord "$home"
forge state "$home" mode=modifier >/dev/null
ko "market-open refusé hors du mode catalogue" forge market-open "$copy"
has "le refus nomme le mode catalogue" "$OUT" "catalogue"
forge state "$home" mode=catalogue phase=travail >/dev/null
ok "handoff donne la consigne d'une étape du catalogue" forge handoff "$home"
has "handoff dit le mode catalogue" "$OUT" "mode : catalogue"
ko "market-open refuse un dossier ordinaire" forge market-open "$plain"
has "le refus nomme la copie du catalogue" "$OUT" "n'est pas une copie git de la marketplace soon"
ko "market-open refuse le catalogue d'un autre" forge market-open "$other"
ko "market-open refuse un catalogue soon hors git" forge market-open "$nogit"
ko "market-open refuse un dossier absent" forge market-open "$TMP/absent"
ko "market-open refuse l'appel sans copie" forge market-open
for dir in "$plain" "$other" "$nogit"; do
  [[ ! -e $dir/.git/plugin-forge-publication ]] || fail "aucun marqueur dans ${dir##*/}"
done

echo "-- la copie que Claude Code tient à jour n'est jamais ouverte"
# Claude Code's own clones: the installed marketplace (PLUGIN_FORGE_MARKETPLACE, which isolate moves
# under TMP) and any folder under ~/.claude/plugins/marketplaces/ of an isolated home.
installed=$PLUGIN_FORGE_MARKETPLACE fakehome=$TMP/maison-claude
cached=$fakehome/.claude/plugins/marketplaces/claude-plugins
for dir in "$installed" "$cached"; do
  mkdir -p "$(dirname "$dir")"
  cp -r "$copy" "$dir"
done
ln -s "$installed" "$TMP/lien-vers-installee"
in_home() { env HOME="$fakehome" bash "$FORGE" "$@"; }
ko "market-open refuse la marketplace installée (PLUGIN_FORGE_MARKETPLACE)" in_home market-open "$installed"
has "le refus dit que Claude Code la tient à jour" "$OUT" "la copie que Claude Code tient à jour"
has "le refus dit de cloner ailleurs" "$OUT" "cloner soonlysoul/claude-plugins ailleurs"
ko "market-open refuse la marketplace installée, nommée par un lien" in_home market-open "$TMP/lien-vers-installee"
ko "market-open refuse la marketplace installée, nommée par un chemin détourné" in_home market-open "$installed/.claude-plugin/.."
ko "market-open refuse la marketplace installée quand PLUGIN_FORGE_MARKETPLACE est un lien" \
  env HOME="$fakehome" PLUGIN_FORGE_MARKETPLACE="$TMP/lien-vers-installee" bash "$FORGE" market-open "$installed"
ko "market-open refuse une copie sous ~/.claude/plugins/marketplaces/" in_home market-open "$cached"
has "le refus nomme la copie de Claude Code" "$OUT" "la copie que Claude Code tient à jour"
for dir in "$installed" "$cached"; do
  [[ ! -e $dir/.git/plugin-forge-publication ]] && pass "aucun marqueur dans ${dir#"$TMP"/}" || fail "aucun marqueur dans ${dir#"$TMP"/}"
done
# market-close stays able to clean a marker left there.
printf 'catalogue 2026-12-07T09:00:00Z\n' >"$cached/.git/plugin-forge-publication"
ok "market-close nettoie un marqueur sous ~/.claude/plugins/marketplaces/" in_home market-close "$cached"
[[ ! -e $cached/.git/plugin-forge-publication ]] && pass "marqueur nettoyé" || fail "marqueur nettoyé"

echo "-- ouverture sous l'accord valide"
ok "market-open ouvre une autre copie, sous le même HOME isolé" in_home market-open "$copy"
ok "market-close la referme" forge market-close "$copy"
ok "market-open ouvre la copie" forge market-open "$copy"
has "market-open dit la branche de la copie" "$OUT" "catalogue/descriptions"
lacks "sur une branche de travail : pas d'avertissement sur main" "$OUT" "est sur main"
same "marqueur posé, au nom du catalogue" "$(cat "$mark" 2>/dev/null)" "catalogue 2026-12-07T10:00:00Z"
same "le marqueur ne salit pas la copie" "$(git -C "$copy" status --porcelain)" ""
has "journal du catalogue : ouverture" "$(tail -n 1 "$m/JOURNAL.md")" "forge.sh market-open"
ok "la mémoire reste en forme après l'ouverture" forge memory-check "$home"
ok "market-open deux fois : sans erreur" forge market-open "$copy"
same "toujours un seul marqueur, au nom du catalogue" "$(cat "$mark")" "catalogue 2026-12-07T10:00:00Z"

echo "-- garde, copie ouverte"
edit_copy; expect_silent_allow "copie ouverte : la garde laisse modifier marketplace.json"
run_hook "$GUARD" "$(tool_input Write "$(jq -nc --arg p "$copy/README.md" '{file_path: $p, content: "x"}')" "$copy")"
expect_silent_allow "copie ouverte : la garde laisse écrire le README"
in_copy 'git commit -am "fix(catalogue): descriptions alignées"'; expect_silent_allow "copie ouverte : commit permis"
in_copy 'git push -u origin catalogue/descriptions'; expect_silent_allow "copie ouverte : push de la branche permis"
in_copy 'git push origin main'; expect_blocked "copie ouverte : pousser sur main reste refusé"
in_copy 'git push origin HEAD:main'; expect_blocked "copie ouverte : pousser HEAD sur main reste refusé"
in_copy 'git push --force origin catalogue/descriptions'; expect_blocked "copie ouverte : push forcé refusé"
in_copy 'gh pr merge 3 --merge'; expect_blocked "copie ouverte : fusion refusée"
in_copy 'git tag plugin-nixos--v1.0.0'; expect_blocked "copie ouverte : étiquette refusée"

echo "-- copie sur main"
onmain=$TMP/claude-plugins-main
cp -r "$copy" "$onmain"; rm -f "$onmain/.git/plugin-forge-publication"
git -C "$onmain" switch -q main
ok "market-open ouvre une copie sur main" forge market-open "$onmain"
has "market-open avertit : la copie est sur main" "$OUT" "la copie est sur main"
has "l'avertissement dit de partir sur une branche" "$OUT" "switch -c"
ok "market-close la referme" forge market-close "$onmain"

echo "-- une publication en cours n'est pas au catalogue"
pub=$TMP/claude-plugins-publication
cp -r "$copy" "$pub"; printf 'plugin-essai 2026-12-07T09:00:00Z\n' >"$pub/.git/plugin-forge-publication"
ko "market-open refuse une copie ouverte pour une publication" forge market-open "$pub"
has "le refus nomme la publication" "$OUT" "plugin-essai"
ko "market-close refuse de refermer une publication" forge market-close "$pub"
has "le refus renvoie à release-close" "$OUT" "release-close"
same "le marqueur de la publication reste" "$(cat "$pub/.git/plugin-forge-publication")" "plugin-essai 2026-12-07T09:00:00Z"

echo "-- fermeture"
ko "market-close refuse un dossier qui n'est pas une copie du catalogue" forge market-close "$plain"
ok "market-close referme la copie" forge market-close "$copy"
[[ ! -e $mark ]] && pass "marqueur retiré" || fail "marqueur retiré"
has "journal du catalogue : fermeture" "$(tail -n 1 "$m/JOURNAL.md")" "forge.sh market-close"
edit_copy; expect_blocked "copie refermée : la garde refuse à nouveau de modifier marketplace.json"
in_copy 'git commit -am "encore"'; expect_blocked "copie refermée : la garde refuse à nouveau un commit"
in_copy 'git push -u origin catalogue/descriptions'; expect_blocked "copie refermée : la garde refuse à nouveau un push de branche"
ok "market-close deux fois : sans erreur" forge market-close "$copy"
ok "la mémoire reste en forme après la fermeture" forge memory-check "$home"

echo "-- un nouveau plan de catalogue attend un nouvel accord"
ok "plan-new en mode catalogue" forge plan-new "$home" catalogue --abandon
ko "l'accord du nouveau plan est en attente" forge accord "$home"
ko "market-open refusé sous le nouveau plan sans accord" forge market-open "$copy"
[[ ! -e $mark ]] && pass "nouveau plan sans accord : aucun marqueur" || fail "nouveau plan sans accord : aucun marqueur"

echo "-- état du catalogue : le faux gh"
# GitHub is a fake gh under TMP, first in PATH: fixtures served, every call logged, writes refused.
. "$PLUGIN_ROOT/tests/helpers/fake-gh.sh"
probe=$TMP/gh-sonde
fake_gh "$probe"
same "le faux gh passe avant le vrai" "$(command -v gh)" "$TMP/bin-gh/gh"
ko "le faux gh refuse une fusion" gh pr merge 3 --merge
ko "le faux gh refuse une écriture par l'API" gh api -X POST repos/soonlysoul/claude-plugins/pulls -f title=x
ko "le faux gh refuse --jq" gh api repos/soonlysoul/claude-plugins --jq .name
same "les écritures sont consignées" "$(grep -c '^ÉCRITURE ' "$probe/calls.log")" "2"
ko "le faux gh : 404 sans fixture" gh api repos/soonlysoul/absent
has "le faux gh : le 404 se dit comme gh" "$OUT" "HTTP 404"

echo "-- état du catalogue : un catalogue d'essai"
# origin: a bare repository standing for soonlysoul/claude-plugins. Its main lists three plugins and
# maps a removed name to null; the README has a stale description and an install line for the
# removed name. Branches from the first commit: two open PRs that each merge into main but touch
# neighbouring lines (one changes the last entry's description, the other appends an entry after
# it), an open PR that main has overtaken, a branch merged into main, one merged by squash.
origin=$TMP/origin.git author=$TMP/auteur
git init -q --bare -b main "$origin"
mkdir -p "$author/.claude-plugin"
git_init "$author"
git -C "$author" remote add origin "$origin"
jq -n '{name: "soon", description: "Plugins Claude Code de Soon.", owner: {name: "Soon"}, plugins: [
  {name: "plugin-nixos", source: {source: "github", repo: "soonlysoul/plugin-nixos"}, description: "Gérer NixOS."},
  {name: "plugin-sql", source: {source: "github", repo: "soonlysoul/plugin-sql"}, description: "Relit les migrations SQL.", version: "0.2.0"},
  {name: "plugin-motion", source: {source: "github", repo: "soonlysoul/plugin-motion"}, description: "Vidéos Remotion."}],
  renames: {"plugin-ancien": null}}' >"$author/.claude-plugin/marketplace.json"
cat >"$author/README.md" <<'README'
# Marketplace Claude Code `soon`

| Plugin | Rôle | Dépôt |
| --- | --- | --- |
| `plugin-nixos` | Gérer NixOS. | [soonlysoul/plugin-nixos](https://github.com/soonlysoul/plugin-nixos) |
| `plugin-sql` | Relit les migrations. | [soonlysoul/plugin-sql](https://github.com/soonlysoul/plugin-sql) |
| `plugin-motion` | Vidéos Remotion. | [soonlysoul/plugin-motion](https://github.com/soonlysoul/plugin-motion) |

## Installer sur un appareil

```bash
claude plugin marketplace add soonlysoul/claude-plugins
claude plugin install plugin-nixos@soon --scope user
claude plugin install plugin-sql@soon --scope user
claude plugin install plugin-motion@soon --scope user
claude plugin install plugin-ancien@soon --scope user
```

## Désinstaller

```bash
claude plugin uninstall plugin-nixos@soon --scope user
```
README
git -C "$author" add -A; git -C "$author" commit -q -m "catalogue"
git -C "$author" push -q origin main
# The copy under test: cloned now, on a work branch, with a change of its own not committed.
status_copy=$TMP/copie-etat
git clone -q "$origin" "$status_copy"
git -C "$status_copy" switch -q -c catalogue/descriptions
echo "brouillon" >>"$status_copy/README.md"
# branch <name> <command...>: a branch from the first commit, one commit, pushed.
branch() {
  local b=$1; shift
  git -C "$author" switch -q -c "$b" main
  "$@"
  git -C "$author" commit -q -am "$b"
  git -C "$author" push -q origin "$b"
}
mj_edit() { jq "$1" "$author/.claude-plugin/marketplace.json" >"$author/mj.tmp" && mv "$author/mj.tmp" "$author/.claude-plugin/marketplace.json"; }
readme_edit() { sed -i "$1" "$author/README.md"; }
branch catalogue/vieille readme_edit 's/^claude plugin uninstall plugin-nixos@soon --scope user$/claude plugin uninstall plugin-nixos@soon/'
motion_description() { mj_edit '.plugins[2].description = "Vidéos Remotion, storyboard d’abord."'; readme_edit 's/^| `plugin-motion` | Vidéos Remotion\. |/| `plugin-motion` | Vidéos Remotion, storyboard d’abord. |/'; }
branch catalogue/motion-description motion_description
add_orphan() {
  mj_edit '.plugins += [{name: "plugin-orphelin", source: {source: "github", repo: "soonlysoul/plugin-orphelin"}, description: "Un plugin public."}]'
  readme_edit '/^| `plugin-motion` | /a | `plugin-orphelin` | Un plugin public. | [soonlysoul/plugin-orphelin](https://github.com/soonlysoul/plugin-orphelin) |'
  readme_edit '/^claude plugin install plugin-ancien@soon --scope user$/a claude plugin install plugin-orphelin@soon --scope user'
}
branch catalogue/ajout-orphelin add_orphan
branch catalogue/desinstaller readme_edit '/^claude plugin uninstall plugin-nixos@soon --scope user$/a claude plugin marketplace remove soon'
branch catalogue/squash readme_edit 's/^# Marketplace Claude Code `soon`$/# Le catalogue `soon`/'
git -C "$author" switch -q main
git -C "$author" merge -q --no-ff -m "Merge pull request #9 from soonlysoul/catalogue/desinstaller" catalogue/desinstaller
git -C "$author" push -q origin main
git -C "$author" merge-tree --write-tree main catalogue/motion-description >/dev/null && git -C "$author" merge-tree --write-tree main catalogue/ajout-orphelin >/dev/null \
  && pass "catalogue d'essai : les PR #11 et #12 se fusionnent chacune dans main" || fail "catalogue d'essai : les PR #11 et #12 se fusionnent chacune dans main"
! git -C "$author" merge-tree --write-tree catalogue/motion-description catalogue/ajout-orphelin >/dev/null \
  && pass "catalogue d'essai : les PR #11 et #12 se gênent" || fail "catalogue d'essai : les PR #11 et #12 se gênent"

# The fake GitHub: the plugin repositories, the owner's public repositories, the PRs.
github=$TMP/github
fake_gh "$github"
fake_gh_plugin "$github" soonlysoul/plugin-nixos plugin-nixos 1.0.0 "Gérer NixOS." plugin-nixos--v0.9.0 plugin-nixos--v1.0.0
fake_gh_plugin "$github" soonlysoul/plugin-sql plugin-sql 0.3.0 "Relit les migrations SQL avant qu’elles tournent." plugin-sql--v0.2.0 plugin-sql--v0.3.0
fake_gh_plugin "$github" soonlysoul/plugin-motion plugin-motion 0.2.0 "Vidéos Remotion." plugin-motion--v0.1.0
fake_gh_plugin "$github" soonlysoul/plugin-orphelin plugin-orphelin 0.1.0 "Un plugin public." plugin-orphelin--v0.1.0
fake_gh_plugin "$github" soonlysoul/plugin-ancien plugin-ancien 1.2.0 "Retiré." plugin-ancien--v1.2.0
jq -n '[("claude-plugins", "plugin-nixos", "plugin-sql", "plugin-motion", "plugin-orphelin", "plugin-ancien", "dotfiles") | {name: .}]' >"$github/repos.json"
jq -n '[{number: 12, title: "Ajoute plugin-orphelin", headRefName: "catalogue/ajout-orphelin"},
  {number: 11, title: "Description de plugin-motion", headRefName: "catalogue/motion-description"},
  {number: 10, title: "Désinstallation sans portée", headRefName: "catalogue/vieille"}]' >"$github/pr-open.json"
jq -n '[{number: 9, headRefName: "catalogue/desinstaller"}, {number: 7, headRefName: "catalogue/squash"}, {number: 5, headRefName: "catalogue/ancienne"}]' >"$github/pr-merged.json"

echo "-- état du catalogue : market-status"
snapshot() { git -C "$1" status --porcelain; git -C "$1" symbolic-ref HEAD; git -C "$1" rev-parse HEAD; git -C "$1" stash list; git -C "$1" for-each-ref refs/heads refs/tags; sha256sum "$1/README.md" "$1/.claude-plugin/marketplace.json"; }
before=$(snapshot "$status_copy") origin_before=$(git -C "$origin" for-each-ref)
OUT=$(forge market-status "$status_copy" 2>&1); rc=$?
same "market-status : sortie 1 quand le catalogue a des écarts" "$rc" "1"
report=$OUT
same "market-status ne change ni l'arbre de travail, ni les branches, ni HEAD de la copie" "$(snapshot "$status_copy")" "$before"
same "market-status ne change rien à origin" "$(git -C "$origin" for-each-ref)" "$origin_before"
has "seules les références distantes de la copie suivent origin" "$(git -C "$status_copy" for-each-ref --format='%(refname)' refs/remotes/origin)" "refs/remotes/origin/catalogue/ajout-orphelin"
same "aucune écriture sur GitHub" "$(grep -c '^ÉCRITURE' "$github/calls.log")" "0"
lacks "GitHub lu en JSON brut : sans --jq" "$(cat "$github/calls.log")" "--jq"
lacks "GitHub lu en JSON brut : sans --template" "$(cat "$github/calls.log")" "--template"
has "les PR ouvertes viennent du catalogue" "$(cat "$github/calls.log")" "gh pr list --repo soonlysoul/claude-plugins --state open"
lacks "le dépôt du catalogue n'est pas lu comme un plugin" "$(cat "$github/calls.log")" "repos/soonlysoul/claude-plugins/contents"
# The entries against their plugin.json and their tags.
has "entrée à jour : nom, description, étiquette, dépôt public" "$report" "ok : plugin-nixos 1.0.0"
has "dérive de description" "$report" "ÉCART : plugin-sql — description à aligner sur son plugin.json : « Relit les migrations SQL avant qu’elles tournent. »"
has "version de l'entrée qui diffère du plugin.json" "$report" "ÉCART : plugin-sql — l'entrée porte la version 0.2.0, son plugin.json 0.3.0"
has "étiquette manquante" "$report" "ÉCART : plugin-motion — étiquette plugin-motion--v0.2.0 absente de soonlysoul/plugin-motion"
lacks "plugin-nixos : aucun écart" "$(grep '^ÉCART' <<<"$report")" "plugin-nixos"
# The open PRs, against main and against each other.
has "PR qui se fusionne dans main" "$report" "ok : PR #11 Description de plugin-motion (catalogue/motion-description) — se fusionne dans main"
has "PR que main a dépassée" "$report" "ÉCART : PR #10 Désinstallation sans portée (catalogue/vieille) — en conflit avec main : à remettre à jour"
has "deux PR qui se gênent" "$report" "ÉCART : les PR #11 et #12 se gênent : fusionner l'une, puis remettre l'autre à jour"
lacks "PR #10 et #11 ne se gênent pas" "$report" "#10 et #11"
lacks "PR #10 et #12 ne se gênent pas" "$report" "#10 et #12"
# The owner's public repositories that carry a plugin.
has "plugin public hors du catalogue" "$report" "ÉCART : plugin public hors du catalogue : soonlysoul/plugin-orphelin (plugin-orphelin 0.1.0) — nommé par la PR ouverte #12"
lacks "un nom renvoyé par renames n'est pas hors du catalogue" "$(grep '^ÉCART' <<<"$report")" "soonlysoul/plugin-ancien"
has "un nom renvoyé par renames est dit" "$report" "ok : soonlysoul/plugin-ancien — plugin-ancien, retiré du catalogue (renames)"
lacks "un dépôt sans plugin.json n'est pas un plugin" "$report" "dotfiles"
# The branches already merged.
has "branche fusionnée dans main encore présente" "$report" "ÉCART : branche fusionnée encore présente : catalogue/desinstaller (PR #9)"
has "branche d'une PR fusionnée par squash encore présente" "$report" "ÉCART : branche fusionnée encore présente : catalogue/squash (PR #7)"
lacks "une branche déjà supprimée n'est pas citée" "$report" "catalogue/ancienne"
lacks "la branche d'une PR ouverte n'est pas fusionnée" "$(grep 'branche fusionnée' <<<"$report")" "catalogue/vieille"
# The README against marketplace.json, read on origin/main, never in the working tree.
has "README : description du tableau à aligner" "$report" "ÉCART : README — plugin-sql : description du tableau à aligner sur marketplace.json"
has "README : ligne d'installation d'un nom retiré" "$report" "ÉCART : README — plugin-ancien : ligne d'installation d'un plugin absent de marketplace.json"
has "README : un nom renvoyé par renames est à relire" "$report" "à relire : README — « plugin-ancien » cité 1 fois ; ce nom est retiré du catalogue (renames)"
lacks "README lu sur origin/main, pas dans l'arbre de travail" "$report" "brouillon"
lacks "README : plugin-nixos a sa ligne et son installation" "$(grep '^ÉCART : README' <<<"$report")" "plugin-nixos"
# The strict validation, on an export of origin/main.
if command -v claude >/dev/null 2>&1; then has "validation stricte de origin/main" "$report" "ok : claude plugin validate --strict"
else has "validation stricte : non faite sans claude" "$report" "validation stricte : non faite — claude introuvable"; fi
has "bilan : écarts comptés" "$(tail -n 1 <<<"$report")" "catalogue soon : 10 écart(s), 0 non vérifié(s)"
same "un écart par ligne : dix lignes ÉCART" "$(grep -c '^ÉCART : ' <<<"$report")" "10"

echo "-- état du catalogue : refus et lectures manquées"
ko "market-status refuse un dossier qui n'est pas une copie du catalogue" forge market-status "$plain"
ko "market-status refuse l'appel sans copie" forge market-status
OUT=$(env PATH="$(path_without_gh)" bash "$FORGE" market-status "$status_copy" 2>&1); rc=$?
same "sans gh : sortie 2" "$rc" "2"
has "sans gh : le dit" "$OUT" "gh est requis et introuvable"
same "sans gh : la copie reste telle quelle" "$(snapshot "$status_copy")" "$before"
# A clean catalogue: exit 0; then one reading that fails: « non vérifié », exit 1, no crash.
clean=$TMP/origin-propre.git clean_author=$TMP/auteur-propre clean_copy=$TMP/copie-propre clean_gh=$TMP/github-propre
git init -q --bare -b main "$clean"
mkdir -p "$clean_author/.claude-plugin"
git_init "$clean_author"
jq -n '{name: "soon", description: "Plugins Claude Code de Soon.", owner: {name: "Soon"}, plugins: [
  {name: "plugin-nixos", source: {source: "github", repo: "soonlysoul/plugin-nixos"}, description: "Gérer NixOS."}]}' >"$clean_author/.claude-plugin/marketplace.json"
printf '# `soon`\n\n| Plugin | Rôle | Dépôt |\n| --- | --- | --- |\n| `plugin-nixos` | Gérer NixOS. | [soonlysoul/plugin-nixos](https://github.com/soonlysoul/plugin-nixos) |\n\n```bash\nclaude plugin install plugin-nixos@soon --scope user\n```\n' >"$clean_author/README.md"
git -C "$clean_author" add -A; git -C "$clean_author" commit -q -m "catalogue"
git -C "$clean_author" push -q "$clean" main
git clone -q "$clean" "$clean_copy"
fake_gh "$clean_gh"
fake_gh_plugin "$clean_gh" soonlysoul/plugin-nixos plugin-nixos 1.0.0 "Gérer NixOS." plugin-nixos--v1.0.0
jq -n '[{name: "claude-plugins"}, {name: "plugin-nixos"}]' >"$clean_gh/repos.json"
echo '[]' >"$clean_gh/pr-open.json"; echo '[]' >"$clean_gh/pr-merged.json"
OUT=$(forge market-status "$clean_copy" 2>&1); rc=$?
same "catalogue en ordre : sortie 0" "$rc" "0"
has "catalogue en ordre : le bilan le dit" "$(tail -n 1 <<<"$OUT")" "catalogue soon en ordre : aucun écart"
has "catalogue en ordre : aucune PR ouverte" "$OUT" "aucune PR ouverte"
mv "$clean_gh/api/repos/soonlysoul/plugin-nixos/tags.json" "$clean_gh/api/repos/soonlysoul/plugin-nixos/tags.err"
echo "gh: Server Error (HTTP 502)" >"$clean_gh/api/repos/soonlysoul/plugin-nixos/tags.err"
rm "$clean_gh/pr-merged.json"
OUT=$(forge market-status "$clean_copy" 2>&1); rc=$?
same "une lecture de GitHub qui échoue : sortie 1, sans plantage" "$rc" "1"
has "étiquettes non vérifiées, avec la raison" "$OUT" "non vérifié : plugin-nixos — étiquettes de soonlysoul/plugin-nixos : gh: Server Error (HTTP 502)"
has "PR fusionnées non vérifiées" "$OUT" "non vérifié : PR fusionnées du catalogue"
lacks "une lecture manquée n'est pas un écart" "$OUT" "ÉCART"
has "bilan : non vérifiés comptés" "$(tail -n 1 <<<"$OUT")" "catalogue soon : 0 écart(s), 2 non vérifié(s)"
# A shallow clone, like the one Claude Code keeps: the merge trials are not made, and it says so.
git clone -q --depth 1 "file://$origin" "$TMP/copie-superficielle" 2>/dev/null
fake_gh "$github"
OUT=$(forge market-status "$TMP/copie-superficielle" 2>&1); rc=$?
same "copie superficielle : sortie 1" "$rc" "1"
has "copie superficielle : les essais de fusion ne sont pas vérifiés" "$OUT" "non vérifié : la copie est superficielle"
same "toujours aucune écriture sur GitHub" "$(cat "$github/calls.log" "$clean_gh/calls.log" | grep -c '^ÉCRITURE')" "0"
finish
