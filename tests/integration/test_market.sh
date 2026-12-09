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

echo "-- ajout d'un plugin : le catalogue d'essai et son GitHub"
# A copy of the test catalogue to write in: cloned from origin, on a work branch. Its main lists
# plugin-nixos, plugin-sql — whose entry and README row lag behind its plugin.json — and
# plugin-motion, and maps plugin-ancien to null.
add_copy=$TMP/copie-ajout
git clone -q "$origin" "$add_copy"
git -C "$add_copy" switch -q -c catalogue/ajout
add_mj=$add_copy/.claude-plugin/marketplace.json add_readme=$add_copy/README.md
add_commits=$(git -C "$add_copy" rev-list --count HEAD)
files() { sha256sum "$add_mj" "$add_readme"; }
entry_of() { jq -c --arg n "$1" '.plugins[] | select(.name == $n)' "$add_mj"; }
add_gh=$TMP/github-ajout
fake_gh "$add_gh"
fake_gh_plugin "$add_gh" soonlysoul/plugin-nixos plugin-nixos 1.0.0 "Gérer NixOS." plugin-nixos--v1.0.0
fake_gh_plugin "$add_gh" soonlysoul/plugin-sql plugin-sql 0.3.0 "Relit les migrations SQL avant qu’elles tournent." plugin-sql--v0.3.0
fake_gh_plugin "$add_gh" soonlysoul/plugin-motion plugin-motion 0.2.0 "Vidéos Remotion." plugin-motion--v0.2.0
fake_gh_plugin "$add_gh" soonlysoul/plugin-orphelin plugin-orphelin 0.1.0 "Un plugin public." plugin-orphelin--v0.1.0
fake_gh_plugin "$add_gh" soonlysoul/plugin-neuf plugin-neuf 0.1.0 "Un plugin neuf | sans étiquette."
# A repository whose plugin.json carries another name, as soonlysoul/plugin-claude does for
# plugin-forge until Soon renames it; a name outside the model; a private and an archived
# repository; a repository without plugin.json; a plugin.json GitHub fails to serve.
fake_gh_plugin "$add_gh" soonlysoul/plugin-claude plugin-forge 0.1.0 "Cadrer et publier des plugins." plugin-forge--v0.1.0
fake_gh_plugin "$add_gh" soonlysoul/outil-notes outil-notes 0.1.0 "Hors modèle." outil-notes--v0.1.0
fake_gh_plugin "$add_gh" soonlysoul/plugin-prive plugin-prive 0.1.0 "Privé." plugin-prive--v0.1.0
fake_gh_plugin "$add_gh" soonlysoul/plugin-archive plugin-archive 0.1.0 "Archivé." plugin-archive--v0.1.0
repo_edit() { jq "$2" "$add_gh/api/repos/$1.json" >"$add_gh/repo.tmp" && mv "$add_gh/repo.tmp" "$add_gh/api/repos/$1.json"; }
repo_edit soonlysoul/plugin-prive '.private = true'
repo_edit soonlysoul/plugin-archive '.archived = true'
jq -n '{full_name: "soonlysoul/dotfiles", private: false, archived: false, default_branch: "main"}' >"$add_gh/api/repos/soonlysoul/dotfiles.json"
fake_gh_plugin "$add_gh" soonlysoul/plugin-panne plugin-panne 0.1.0 "En panne." plugin-panne--v0.1.0
# unserved <owner/repo>: its plugin.json fails on GitHub's side, HTTP 502.
unserved() {
  local f=$add_gh/api/repos/$1/contents/.claude-plugin/plugin.json
  rm -f "$f.json"; echo "gh: Server Error (HTTP 502)" >"$f.err"
}
unserved soonlysoul/plugin-panne

echo "-- ajout d'un plugin : copie fermée"
before=$(files)
OUT=$(forge market-add "$add_copy" soonlysoul/plugin-orphelin 2>&1); rc=$?
same "market-add refusé sur une copie fermée : sortie 2" "$rc" "2"
has "le refus renvoie à market-open" "$OUT" "forge.sh market-open"
has "le refus nomme l'accord de Soon sur le plan de catalogue" "$OUT" "l'accord de Soon sur le plan de catalogue"
OUT=$(forge market-sync "$add_copy" 2>&1); rc=$?
same "market-sync refusé sur une copie fermée : sortie 2" "$rc" "2"
has "le refus de market-sync renvoie à market-open" "$OUT" "forge.sh market-open"
same "copie fermée : marketplace.json et README inchangés" "$(files)" "$before"
lacks "copie fermée : GitHub n'est pas lu" "$(cat "$add_gh/calls.log" 2>/dev/null)" "repos/"
ko "market-add refusé sur une copie ouverte pour une publication" forge market-add "$pub" soonlysoul/plugin-orphelin
has "le refus nomme la publication" "$OUT" "plugin-essai"
ko "market-sync refusé sur une copie ouverte pour une publication" forge market-sync "$pub"
ko "market-add refuse un dossier qui n'est pas une copie du catalogue" forge market-add "$plain" soonlysoul/plugin-orphelin

echo "-- ajout d'un plugin : sous l'accord du plan de catalogue"
forge plan-add "$home" "Ajout de plugin-orphelin" "plugin-orphelin au catalogue, descriptions alignées" ".claude-plugin/marketplace.json, README.md" \
  "forge.sh market-status" "claude plugin validate . --strict" "feat(catalogue): plugin-orphelin" >/dev/null
approve
ok "l'accord du nouveau plan de catalogue est valide" forge accord "$home"
ok "market-open ouvre la copie où écrire" forge market-open "$add_copy"
others=$(jq -c '.plugins' "$add_mj")
ok "market-add écrit l'entrée d'un plugin depuis son plugin.json sur GitHub" forge market-add "$add_copy" soonlysoul/plugin-orphelin
added=$OUT
same "entrée : nom, source github du dépôt, description du plugin.json, sans version" "$(jq -c '.plugins[-1]' "$add_mj")" \
  '{"name":"plugin-orphelin","source":{"source":"github","repo":"soonlysoul/plugin-orphelin"},"description":"Un plugin public."}'
same "les autres entrées n'ont pas bougé" "$(jq -c '.plugins[:-1]' "$add_mj")" "$others"
same "renames n'a pas bougé" "$(jq -c '.renames' "$add_mj")" '{"plugin-ancien":null}'
same "README : la ligne du tableau suit la dernière" "$(grep -A 1 -F '| `plugin-motion` | ' "$add_readme" | tail -n 1)" \
  '| `plugin-orphelin` | Un plugin public. | [soonlysoul/plugin-orphelin](https://github.com/soonlysoul/plugin-orphelin) |'
same "README : la ligne d'installation suit la dernière" "$(grep -A 1 -xF 'claude plugin install plugin-ancien@soon --scope user' "$add_readme" | tail -n 1)" \
  "claude plugin install plugin-orphelin@soon --scope user"
same "README : une ligne du tableau et une ligne d'installation, pas plus" "$(grep -c 'plugin-orphelin' "$add_readme")" "2"
has "market-add dit l'entrée écrite" "$added" "marketplace.json : entrée plugin-orphelin"
has "market-add dit la ligne du tableau" "$added" "README : ligne ajoutée au tableau"
has "market-add dit la ligne d'installation" "$added" "README : ligne d'installation ajoutée"
has "market-add dit que rien n'est commité" "$added" "rien n'est commité"
lacks "étiquette de la version présente : aucun avertissement" "$added" "à poser avant de fusionner"
has "journal du catalogue : l'ajout" "$(tail -n 1 "$m/JOURNAL.md")" "forge.sh market-add soonlysoul/plugin-orphelin"
same "market-add ne commite rien" "$(git -C "$add_copy" rev-list --count HEAD)" "$add_commits"
if command -v claude >/dev/null 2>&1; then ok "le catalogue d'essai reste valide après l'ajout" claude plugin validate "$add_copy" --strict
else skip "validation du catalogue d'essai après l'ajout" "claude introuvable"; fi
state=$(files)
ok "market-add deux fois : sans erreur" forge market-add "$add_copy" soonlysoul/plugin-orphelin
has "market-add deux fois : entrée déjà à jour" "$OUT" "déjà à jour"
same "market-add deux fois : rien ne change" "$(files)" "$state"
# The tag of the version is Soon's and may come after: a warning, not a refusal.
ok "market-add sans l'étiquette de la version : l'entrée s'écrit quand même" forge market-add "$add_copy" soonlysoul/plugin-neuf
has "l'étiquette manquante est à poser avant de fusionner la PR du catalogue" "$OUT" \
  "étiquette plugin-neuf--v0.1.0 absente de soonlysoul/plugin-neuf — à poser avant de fusionner la PR du catalogue : claude plugin tag"
same "entrée de plugin-neuf" "$(entry_of plugin-neuf)" '{"name":"plugin-neuf","source":{"source":"github","repo":"soonlysoul/plugin-neuf"},"description":"Un plugin neuf | sans étiquette."}'
has "README : la barre d'une description est échappée dans le tableau" "$(cat "$add_readme")" \
  '| `plugin-neuf` | Un plugin neuf \| sans étiquette. | [soonlysoul/plugin-neuf](https://github.com/soonlysoul/plugin-neuf) |'

echo "-- ajout d'un plugin : refus"
state=$(files)
OUT=$(forge market-add "$add_copy" soonlysoul/plugin-claude 2>&1); rc=$?
same "nom qui diffère du dépôt : refusé, sortie 2" "$rc" "2"
has "le refus nomme le plugin.json" "$OUT" "« plugin-forge »"
has "le refus nomme le dépôt" "$OUT" "« plugin-claude »"
has "le refus dit que le dépôt est à renommer par Soon" "$OUT" "renommer le dépôt"
ko "dépôt privé : refusé" forge market-add "$add_copy" soonlysoul/plugin-prive
has "le refus dit privé" "$OUT" "privé"
ko "dépôt archivé : refusé" forge market-add "$add_copy" soonlysoul/plugin-archive
has "le refus dit archivé" "$OUT" "archivé"
ko "dépôt sans plugin.json : refusé" forge market-add "$add_copy" soonlysoul/dotfiles
has "le refus dit plugin.json absent" "$OUT" "plugin.json absent"
ko "nom hors modèle : refusé" forge market-add "$add_copy" soonlysoul/outil-notes
has "le refus dit le nom hors forme" "$OUT" "hors forme"
ko "plugin.json que GitHub ne sert pas : refusé" forge market-add "$add_copy" soonlysoul/plugin-panne
has "le refus dit la raison" "$OUT" "HTTP 502"
ko "dépôt introuvable : refusé" forge market-add "$add_copy" soonlysoul/plugin-inconnu
has "le refus dit introuvable" "$OUT" "introuvable"
ko "market-add refuse un dépôt sans propriétaire" forge market-add "$add_copy" plugin-orphelin
ko "market-add refuse l'appel sans dépôt" forge market-add "$add_copy"
same "refus : marketplace.json et README inchangés" "$(files)" "$state"

echo "-- alignement des descriptions : market-sync"
# Two drifts: plugin-sql's entry and row lag behind its plugin.json since the start; plugin-motion's
# plugin.json changes now.
fake_gh_plugin "$add_gh" soonlysoul/plugin-motion plugin-motion 0.2.0 "Vidéos Remotion, storyboard d’abord." plugin-motion--v0.2.0
OUT=$(forge market-sync "$add_copy" 2>&1); rc=$?
synced=$OUT
same "market-sync : sortie 0 quand tout est lu" "$rc" "0"
has "bilan : deux descriptions alignées en une passe" "$(tail -n 1 <<<"$synced")" "catalogue soon : 2 description(s) alignée(s), 0 écart(s), 0 non vérifié(s)"
same "plugin-sql : description de l'entrée alignée" "$(entry_of plugin-sql | jq -r .description)" "Relit les migrations SQL avant qu’elles tournent."
same "plugin-motion : description de l'entrée alignée" "$(entry_of plugin-motion | jq -r .description)" "Vidéos Remotion, storyboard d’abord."
has "README : la ligne de plugin-sql suit son plugin.json" "$(cat "$add_readme")" \
  "| \`plugin-sql\` | Relit les migrations SQL avant qu’elles tournent. | [soonlysoul/plugin-sql](https://github.com/soonlysoul/plugin-sql) |"
has "README : la ligne de plugin-motion suit son plugin.json" "$(cat "$add_readme")" \
  "| \`plugin-motion\` | Vidéos Remotion, storyboard d’abord. | [soonlysoul/plugin-motion](https://github.com/soonlysoul/plugin-motion) |"
same "README : une ligne du tableau par entrée" "$(grep -c '^| `plugin-' "$add_readme")" "$(jq '.plugins | length' "$add_mj")"
has "market-sync nomme plugin-sql aligné" "$synced" "aligné : plugin-sql"
has "market-sync nomme plugin-motion aligné" "$synced" "aligné : plugin-motion"
has "une entrée à jour est dite" "$synced" "ok : plugin-nixos"
lacks "une entrée à jour n'est pas réécrite" "$synced" "aligné : plugin-nixos"
has "market-sync lit l'arbre de travail : l'entrée ajoutée compte" "$synced" "ok : plugin-orphelin"
has "market-sync dit que rien n'est commité" "$synced" "rien n'est commité"
has "journal du catalogue : l'alignement" "$(tail -n 1 "$m/JOURNAL.md")" "forge.sh market-sync"
if command -v claude >/dev/null 2>&1; then ok "le catalogue d'essai reste valide après l'alignement" claude plugin validate "$add_copy" --strict
else skip "validation du catalogue d'essai après l'alignement" "claude introuvable"; fi
state=$(files)
OUT=$(forge market-sync "$add_copy" 2>&1); rc=$?
same "market-sync deux fois : sortie 0" "$rc" "0"
has "market-sync deux fois : aucune description à aligner" "$(tail -n 1 <<<"$OUT")" "catalogue soon : 0 description(s) alignée(s)"
same "market-sync deux fois : rien ne change" "$(files)" "$state"

echo "-- alignement des descriptions : écart de nom et lecture manquée"
# plugin-nixos's plugin.json now carries another name; plugin-orphelin's plugin.json fails on
# GitHub; plugin-motion drifts again; an entry pinned to a ref drifts too, and an entry whose source
# is a folder of the catalogue is not GitHub's.
fake_gh_plugin "$add_gh" soonlysoul/plugin-nixos plugin-nix 1.0.0 "Gérer NixOS autrement." plugin-nix--v1.0.0
unserved soonlysoul/plugin-orphelin
fake_gh_plugin "$add_gh" soonlysoul/plugin-motion plugin-motion 0.2.0 "Vidéos Remotion, en trois actes." plugin-motion--v0.2.0
fake_gh_plugin "$add_gh" soonlysoul/plugin-epingle plugin-epingle 0.2.0 "Épinglé, nouvelle description." plugin-epingle--v0.2.0
jq '.plugins += [{name: "plugin-epingle", source: {source: "github", repo: "soonlysoul/plugin-epingle", ref: "plugin-epingle--v0.1.0"}, description: "Épinglé."},
  {name: "plugin-local", source: "./plugins/plugin-local", description: "Un plugin du catalogue même."}]' "$add_mj" >"$TMP/mj.tmp" && mv "$TMP/mj.tmp" "$add_mj"
OUT=$(forge market-sync "$add_copy" 2>&1); rc=$?
same "écart de nom ou lecture manquée : sortie 1" "$rc" "1"
has "nom qui diffère : un écart" "$OUT" "ÉCART : plugin-nixos — son plugin.json s'appelle « plugin-nix »"
same "nom qui diffère : l'entrée n'est pas changée" "$(entry_of plugin-nixos | jq -r .description)" "Gérer NixOS."
has "plugin.json non servi : non vérifié, avec la raison" "$OUT" "non vérifié : plugin-orphelin — plugin.json de soonlysoul/plugin-orphelin : gh: Server Error (HTTP 502)"
has "les autres s'alignent dans la même passe" "$OUT" "aligné : plugin-motion"
same "plugin-motion aligné malgré les autres" "$(entry_of plugin-motion | jq -r .description)" "Vidéos Remotion, en trois actes."
has "source épinglée : un écart, à aligner à la main" "$OUT" "ÉCART : plugin-epingle — source épinglée"
same "source épinglée : l'entrée reste telle quelle" "$(entry_of plugin-epingle | jq -c '[.source.ref, .description]')" '["plugin-epingle--v0.1.0","Épinglé."]'
has "une source qui n'est pas GitHub est laissée telle quelle" "$OUT" "laissée telle quelle : plugin-local"
has "bilan : alignées, écarts et non vérifiés comptés" "$(tail -n 1 <<<"$OUT")" "catalogue soon : 1 description(s) alignée(s), 2 écart(s), 1 non vérifié(s)"
same "market-add et market-sync ne commitent rien" "$(git -C "$add_copy" rev-list --count HEAD)" "$add_commits"
same "market-add et market-sync n'écrivent rien sur GitHub" "$(grep -c '^ÉCRITURE' "$add_gh/calls.log")" "0"
lacks "GitHub lu en JSON brut : sans --jq" "$(cat "$add_gh/calls.log")" "--jq"
OUT=$(env PATH="$(path_without_gh)" bash "$FORGE" market-sync "$add_copy" 2>&1); rc=$?
same "market-sync sans gh : sortie 2" "$rc" "2"
ok "market-close referme la copie où écrire" forge market-close "$add_copy"
ko "copie refermée : market-add refusé à nouveau" forge market-add "$add_copy" soonlysoul/plugin-orphelin
ko "copie refermée : market-sync refusé à nouveau" forge market-sync "$add_copy"
ok "la mémoire du catalogue reste en forme" forge memory-check "$home"

echo "-- bloc d'installation du README : un second bloc plus bas"
# The README's table is its first run of rows « | `<nom>` | », its install block its first run of
# lines « claude plugin install <nom>@soon --scope user ». Further down, a migration section
# « Depuis flutter-forge » has a table and a code block of its own, with an install line of
# plugin-flutter — also in the install block — and of plugin-video — only there.
blk_origin=$TMP/origin-bloc.git blk_author=$TMP/auteur-bloc blk_copy=$TMP/copie-bloc blk_gh=$TMP/github-bloc
git init -q --bare -b main "$blk_origin"
mkdir -p "$blk_author/.claude-plugin"
git_init "$blk_author"
jq -n '{name: "soon", description: "Plugins Claude Code de Soon.", owner: {name: "Soon"}, plugins: [
  {name: "plugin-nixos", source: {source: "github", repo: "soonlysoul/plugin-nixos"}, description: "Gérer NixOS."},
  {name: "plugin-flutter", source: {source: "github", repo: "soonlysoul/plugin-flutter"}, description: "Applications Flutter."}],
  renames: {"flutter-forge": "plugin-flutter"}}' >"$blk_author/.claude-plugin/marketplace.json"
cat >"$blk_author/README.md" <<'README'
# Marketplace Claude Code `soon`

| Plugin | Rôle | Dépôt |
| --- | --- | --- |
| `plugin-nixos` | Gérer NixOS. | [soonlysoul/plugin-nixos](https://github.com/soonlysoul/plugin-nixos) |
| `plugin-flutter` | Applications Flutter. | [soonlysoul/plugin-flutter](https://github.com/soonlysoul/plugin-flutter) |

## Installer sur un appareil

```bash
claude plugin marketplace add soonlysoul/claude-plugins
claude plugin install plugin-nixos@soon --scope user
claude plugin install plugin-flutter@soon --scope user
```

## Depuis flutter-forge

flutter-forge s'appelle désormais plugin-flutter ; ses vidéos passent à plugin-video.

| Plugin | Origine |
| --- | --- |
| `plugin-flutter` | remplace `flutter-forge` |
| `plugin-video` | reprend les vidéos de `flutter-forge` |

```bash
claude plugin uninstall flutter-forge@soon --scope user
claude plugin install plugin-flutter@soon --scope user
claude plugin install plugin-video@soon --scope user
```
README
git -C "$blk_author" add -A; git -C "$blk_author" commit -q -m "catalogue"
git -C "$blk_author" push -q "$blk_origin" main
git clone -q "$blk_origin" "$blk_copy"
git -C "$blk_copy" switch -q -c catalogue/bloc
blk_readme=$blk_copy/README.md
blk_files() { sha256sum "$blk_copy/.claude-plugin/marketplace.json" "$blk_readme"; }
# migration <file>: the section « Depuis flutter-forge », to its end.
migration() { sed -n '/^## Depuis flutter-forge$/,$p' "$1"; }
# line_after <file> <exact line>: the line that follows the first line equal to the text.
line_after() { awk -v t="$2" 'found { print; exit } $0 == t { found = 1 }' "$1"; }
fake_gh "$blk_gh"
fake_gh_plugin "$blk_gh" soonlysoul/plugin-nixos plugin-nixos 1.0.0 "Gérer NixOS." plugin-nixos--v1.0.0
fake_gh_plugin "$blk_gh" soonlysoul/plugin-flutter plugin-flutter 0.4.0 "Applications Flutter." plugin-flutter--v0.4.0
fake_gh_plugin "$blk_gh" soonlysoul/plugin-sql plugin-sql 0.3.0 "Relit les migrations SQL." plugin-sql--v0.3.0
fake_gh_plugin "$blk_gh" soonlysoul/plugin-video plugin-video 0.1.0 "Vidéos, du storyboard au rendu." plugin-video--v0.1.0
forge plan-add "$home" "Bloc d'installation" "les lignes d'installation vont au bloc d'installation du README" ".claude-plugin/marketplace.json, README.md" \
  "forge.sh market-status" "claude plugin validate . --strict" "feat(catalogue): plugin-sql et plugin-video" >/dev/null
approve
ok "l'accord du plan de catalogue est valide" forge accord "$home"
ok "market-open ouvre la copie au second bloc" forge market-open "$blk_copy"
later=$(migration "$blk_readme")
# A new plugin: its row goes to the table, its install line to the install block — not after the
# last such line of the file, which is the migration's.
ok "market-add écrit plugin-sql" forge market-add "$blk_copy" soonlysoul/plugin-sql
same "bloc d'installation : la ligne suit la dernière ligne du premier bloc" \
  "$(line_after "$blk_readme" "claude plugin install plugin-flutter@soon --scope user")" "claude plugin install plugin-sql@soon --scope user"
same "tableau : la ligne suit la dernière ligne du premier tableau" "$(line_after "$blk_readme" \
  '| `plugin-flutter` | Applications Flutter. | [soonlysoul/plugin-flutter](https://github.com/soonlysoul/plugin-flutter) |')" \
  '| `plugin-sql` | Relit les migrations SQL. | [soonlysoul/plugin-sql](https://github.com/soonlysoul/plugin-sql) |'
same "la section « Depuis flutter-forge » est inchangée" "$(migration "$blk_readme")" "$later"
same "plugin-sql : une ligne d'installation, une ligne du tableau" "$(grep -c 'plugin-sql' "$blk_readme")" "2"
has "market-add dit la ligne d'installation ajoutée" "$OUT" "README : ligne d'installation ajoutée"
lacks "rien hors du bloc : rien à relire" "$OUT" "à relire : README"
# A description that changed: the row of the table is rewritten, the migration's row of the same
# name stays.
fake_gh_plugin "$blk_gh" soonlysoul/plugin-flutter plugin-flutter 0.4.0 "Applications Flutter, du widget au store." plugin-flutter--v0.4.0
ok "market-add met à jour plugin-flutter" forge market-add "$blk_copy" soonlysoul/plugin-flutter
has "market-add dit la ligne du tableau mise à jour" "$OUT" "README : ligne du tableau mise à jour"
has "tableau : la ligne de plugin-flutter suit son plugin.json" "$(cat "$blk_readme")" \
  '| `plugin-flutter` | Applications Flutter, du widget au store. | [soonlysoul/plugin-flutter](https://github.com/soonlysoul/plugin-flutter) |'
same "la section « Depuis flutter-forge » est toujours inchangée" "$(migration "$blk_readme")" "$later"
# A plugin whose row and install line exist only in the migration: both go to the table and to the
# install block, and the lines further down are named to be read again, never deleted.
ok "market-add écrit plugin-video" forge market-add "$blk_copy" soonlysoul/plugin-video
video=$OUT
same "bloc d'installation : plugin-video ajouté à la fin du premier bloc" \
  "$(line_after "$blk_readme" "claude plugin install plugin-sql@soon --scope user")" "claude plugin install plugin-video@soon --scope user"
same "tableau : plugin-video ajouté à la fin du premier tableau" "$(line_after "$blk_readme" \
  '| `plugin-sql` | Relit les migrations SQL. | [soonlysoul/plugin-sql](https://github.com/soonlysoul/plugin-sql) |')" \
  '| `plugin-video` | Vidéos, du storyboard au rendu. | [soonlysoul/plugin-video](https://github.com/soonlysoul/plugin-video) |'
has "market-add dit la ligne d'installation ajoutée malgré celle de la migration" "$video" "README : ligne d'installation ajoutée"
has "market-add dit la ligne ajoutée au tableau malgré celle de la migration" "$video" "README : ligne ajoutée au tableau"
n=$(grep -nxF 'claude plugin install plugin-video@soon --scope user' "$blk_readme" | tail -n 1 | cut -d: -f1)
has "la ligne d'installation hors du bloc est à relire, avec sa ligne" "$video" "à relire : README ligne $n : claude plugin install plugin-video@soon --scope user"
n=$(grep -nF '| `plugin-video` | reprend' "$blk_readme" | cut -d: -f1)
has "la ligne du tableau hors du tableau est à relire, avec sa ligne" "$video" "à relire : README ligne $n : | \`plugin-video\` | reprend les vidéos de \`flutter-forge\` |"
same "deux lignes à relire, pas plus" "$(grep -c '^à relire : ' <<<"$video")" "2"
same "la migration garde sa ligne : rien n'est effacé" "$(migration "$blk_readme")" "$later"
state=$(blk_files)
ok "market-add plugin-video deux fois : sans erreur" forge market-add "$blk_copy" soonlysoul/plugin-video
has "market-add plugin-video deux fois : déjà à jour" "$OUT" "déjà à jour"
same "market-add plugin-video deux fois : rien ne change" "$(blk_files)" "$state"
if command -v claude >/dev/null 2>&1; then ok "le catalogue au second bloc reste valide" claude plugin validate "$blk_copy" --strict
else skip "validation du catalogue au second bloc" "claude introuvable"; fi
ok "market-close referme la copie au second bloc" forge market-close "$blk_copy"
# market-status on an origin/main that lists plugin-video while its row and install line are only in
# the migration: two gaps, each with its line.
jq '.plugins += [{name: "plugin-video", source: {source: "github", repo: "soonlysoul/plugin-video"}, description: "Vidéos, du storyboard au rendu."}]' \
  "$blk_author/.claude-plugin/marketplace.json" >"$blk_author/mj.tmp" && mv "$blk_author/mj.tmp" "$blk_author/.claude-plugin/marketplace.json"
git -C "$blk_author" commit -q -am "plugin-video"
git -C "$blk_author" push -q "$blk_origin" main
fake_gh_plugin "$blk_gh" soonlysoul/plugin-flutter plugin-flutter 0.4.0 "Applications Flutter." plugin-flutter--v0.4.0
jq -n '[("claude-plugins", "plugin-nixos", "plugin-flutter", "plugin-video") | {name: .}]' >"$blk_gh/repos.json"
echo '[]' >"$blk_gh/pr-open.json"; echo '[]' >"$blk_gh/pr-merged.json"
blk_status=$TMP/copie-bloc-etat
git clone -q "$blk_origin" "$blk_status"
OUT=$(forge market-status "$blk_status" 2>&1); rc=$?
same "ligne hors du bloc sur origin/main : sortie 1" "$rc" "1"
n=$(git -C "$blk_status" show origin/main:README.md | grep -nxF 'claude plugin install plugin-video@soon --scope user' | cut -d: -f1)
has "ligne d'installation hors du bloc : un écart, avec sa ligne" "$OUT" \
  "ÉCART : README — plugin-video : ligne d'installation hors du bloc d'installation (ligne $n)"
n=$(git -C "$blk_status" show origin/main:README.md | grep -nF '| `plugin-video` | ' | cut -d: -f1)
has "ligne du tableau hors du tableau : un écart, avec sa ligne" "$OUT" \
  "ÉCART : README — plugin-video : ligne du tableau hors du tableau des plugins (ligne $n)"
lacks "hors du bloc n'est pas absente" "$OUT" "ligne d'installation « claude plugin install plugin-video@soon --scope user » absente"
lacks "la ligne de la migration ne se compare pas au tableau" "$OUT" "plugin-video : description du tableau"
lacks "plugin-flutter, dans le bloc et dans la migration : aucun écart" "$(grep '^ÉCART' <<<"$OUT")" "plugin-flutter"
same "deux écarts, pas plus" "$(grep -c '^ÉCART : ' <<<"$OUT")" "2"
same "market-status n'écrit rien sur GitHub" "$(grep -c '^ÉCRITURE' "$blk_gh/calls.log")" "0"

echo "-- retrait d'un plugin : le contrôle des chaînes de renames"
# market_renames_errors, called on its own: each key of renames whose chain does not resolve the
# way claude plugin validate follows it — through the keys of renames, to null or to an entry.
renames_errors() { FORGE_ROOT=$PLUGIN_ROOT bash -c '. "$FORGE_ROOT/scripts/lib/common.sh"; . "$FORGE_ROOT/scripts/lib/market.sh"; market_renames_errors "$1"' _ "$1"; }
chains=$TMP/chaines
# chain_fixture <name> <renames JSON>: a catalogue with one entry, plugin-nixos, and these renames.
chain_fixture() {
  mkdir -p "$chains/$1/.claude-plugin"
  jq -n --argjson r "$2" '{name: "soon", description: "Plugins Claude Code de Soon.", owner: {name: "Soon"},
    plugins: [{name: "plugin-nixos", source: {source: "github", repo: "soonlysoul/plugin-nixos"}, description: "Gérer NixOS."}],
    renames: $r}' >"$chains/$1/.claude-plugin/marketplace.json"
}
chain_fixture valide '{"flutter-forge": "plugin-flutter", "plugin-flutter": null, "a-un": "a-deux", "a-deux": "plugin-nixos"}'
chain_fixture cycle '{"a-un": "a-deux", "a-deux": "a-un", "plugin-ancien": null}'
chain_fixture boucle '{"a-un": "a-un"}'
chain_fixture pendante '{"flutter-forge": "plugin-flutter"}'
chain_fixture valeur '{"a-un": 3}'
OUT=$(renames_errors "$chains/valide/.claude-plugin/marketplace.json" 2>&1); rc=$?
same "chaînes qui finissent sur null ou sur une entrée : aucune erreur" "$OUT" ""
same "chaînes valides : sortie 0" "$rc" "0"
OUT=$(renames_errors "$chains/cycle/.claude-plugin/marketplace.json" 2>&1)
has "cycle : la première clé est signalée" "$OUT" "renames.a-un : cycle"
has "cycle : la seconde clé est signalée" "$OUT" "renames.a-deux : cycle"
lacks "cycle : une clé vers null n'est pas signalée" "$OUT" "plugin-ancien"
same "cycle : une ligne par clé en défaut" "$(grep -c . <<<"$OUT")" "2"
has "une clé qui renvoie à elle-même est un cycle" "$(renames_errors "$chains/boucle/.claude-plugin/marketplace.json" 2>&1)" "renames.a-un : cycle"
OUT=$(renames_errors "$chains/pendante/.claude-plugin/marketplace.json" 2>&1)
has "chaîne qui ne finit ni sur null ni sur une entrée : signalée" "$OUT" "renames.flutter-forge : chaîne sans issue"
has "la chaîne sans issue nomme sa cible" "$OUT" "plugin-flutter"
has "une valeur qui n'est ni un nom ni null est signalée" "$(renames_errors "$chains/valeur/.claude-plugin/marketplace.json" 2>&1)" "renames.a-un : "
if command -v claude >/dev/null 2>&1; then
  ok "le contrôle s'accorde avec claude plugin validate : chaînes valides" claude plugin validate "$chains/valide" --strict
  for broken in cycle boucle pendante valeur; do
    ko "le contrôle s'accorde avec claude plugin validate : $broken refusé" claude plugin validate "$chains/$broken" --strict
  done
else skip "accord du contrôle avec claude plugin validate" "claude introuvable"; fi

echo "-- retrait d'un plugin : un catalogue d'essai"
# origin: a bare repository standing for soonlysoul/claude-plugins. Its main lists five plugins,
# keeps an old rename (flutter-forge → plugin-flutter) and a removal (plugin-ancien → null); its
# README has the table, the install lines, a migration paragraph, a name that only starts like
# plugin-flutter, and an uninstall section.
rm_origin=$TMP/origin-retrait.git rm_author=$TMP/auteur-retrait rm_copy=$TMP/copie-retrait
git init -q --bare -b main "$rm_origin"
mkdir -p "$rm_author/.claude-plugin"
git_init "$rm_author"
jq -n '{name: "soon", description: "Plugins Claude Code de Soon.", owner: {name: "Soon"}, plugins: [
  {name: "plugin-nixos", source: {source: "github", repo: "soonlysoul/plugin-nixos"}, description: "Gérer NixOS."},
  {name: "plugin-flutter", source: {source: "github", repo: "soonlysoul/plugin-flutter"}, description: "Applications Flutter."},
  {name: "plugin-motion", source: {source: "github", repo: "soonlysoul/plugin-motion"}, description: "Vidéos Remotion."},
  {name: "plugin-video", source: {source: "github", repo: "soonlysoul/plugin-video"}, description: "Vidéos, du storyboard au rendu."},
  {name: "plugin-sql", source: {source: "github", repo: "soonlysoul/plugin-sql"}, description: "Relit les migrations SQL."}],
  renames: {"flutter-forge": "plugin-flutter", "plugin-ancien": null}}' >"$rm_author/.claude-plugin/marketplace.json"
cat >"$rm_author/README.md" <<'README'
# Marketplace Claude Code `soon`

| Plugin | Rôle | Dépôt |
| --- | --- | --- |
| `plugin-nixos` | Gérer NixOS. | [soonlysoul/plugin-nixos](https://github.com/soonlysoul/plugin-nixos) |
| `plugin-flutter` | Applications Flutter. | [soonlysoul/plugin-flutter](https://github.com/soonlysoul/plugin-flutter) |
| `plugin-motion` | Vidéos Remotion. | [soonlysoul/plugin-motion](https://github.com/soonlysoul/plugin-motion) |
| `plugin-video` | Vidéos, du storyboard au rendu. | [soonlysoul/plugin-video](https://github.com/soonlysoul/plugin-video) |
| `plugin-sql` | Relit les migrations SQL. | [soonlysoul/plugin-sql](https://github.com/soonlysoul/plugin-sql) |

## Installer sur un appareil

```bash
claude plugin marketplace add soonlysoul/claude-plugins
claude plugin install plugin-nixos@soon --scope user
claude plugin install plugin-flutter@soon --scope user
claude plugin install plugin-motion@soon --scope user
claude plugin install plugin-video@soon --scope user
claude plugin install plugin-sql@soon --scope user
```

## Migration

flutter-forge s'appelle désormais plugin-flutter : Claude Code suit le renommage.
plugin-flutter-web n'est pas encore publié.

## Désinstaller

```bash
claude plugin uninstall plugin-flutter@soon --scope user
```
README
git -C "$rm_author" add -A; git -C "$rm_author" commit -q -m "catalogue"
git -C "$rm_author" push -q "$rm_origin" main
git clone -q "$rm_origin" "$rm_copy"
git -C "$rm_copy" switch -q -c catalogue/retrait
rm_mj=$rm_copy/.claude-plugin/marketplace.json rm_readme=$rm_copy/README.md
rm_commits=$(git -C "$rm_copy" rev-list --count HEAD)
rm_files() { sha256sum "$rm_mj" "$rm_readme"; }
# valid <label> [copy]: claude plugin validate --strict on the copy, when claude is there.
valid() {
  if command -v claude >/dev/null 2>&1; then ok "$1" claude plugin validate "${2:-$rm_copy}" --strict
  else skip "$1" "claude introuvable"; fi
}
valid "le catalogue d'essai du retrait est valide au départ"
# The fake GitHub of the removal: an empty fixtures folder — no command of this part reads GitHub.
rm_gh=$TMP/github-retrait
fake_gh "$rm_gh"

echo "-- retrait d'un plugin : copie fermée"
before=$(rm_files)
OUT=$(forge market-remove "$rm_copy" plugin-flutter 2>&1); rc=$?
same "market-remove refusé sur une copie fermée : sortie 2" "$rc" "2"
has "le refus renvoie à market-open" "$OUT" "forge.sh market-open"
ko "market-remove refusé sur une copie ouverte pour une publication" forge market-remove "$pub" plugin-nixos
has "le refus nomme la publication" "$OUT" "plugin-essai"
ko "market-remove refuse un dossier qui n'est pas une copie du catalogue" forge market-remove "$plain" plugin-flutter
same "copie fermée : marketplace.json et README inchangés" "$(rm_files)" "$before"

echo "-- retrait d'un plugin : sous l'accord du plan de catalogue"
forge plan-add "$home" "Retrait de plugin-flutter" "plugin-flutter retiré, plugin-motion renvoyé vers plugin-video" ".claude-plugin/marketplace.json, README.md" \
  "forge.sh market-status" "claude plugin validate . --strict" "feat(catalogue): retrait de plugin-flutter" >/dev/null
approve
ok "l'accord du plan de catalogue est valide" forge accord "$home"
ok "market-open ouvre la copie du retrait" forge market-open "$rm_copy"

echo "-- retrait d'un plugin : vers null, à travers une chaîne existante"
others=$(jq -c '[.plugins[] | select(.name != "plugin-flutter")]' "$rm_mj")
ok "market-remove retire plugin-flutter" forge market-remove "$rm_copy" plugin-flutter
removed=$OUT
same "l'entrée est retirée, les autres restent telles quelles" "$(jq -c '.plugins' "$rm_mj")" "$others"
same "renames : l'historique gardé, le nom retiré renvoie à null" "$(jq -c '.renames' "$rm_mj")" \
  '{"flutter-forge":"plugin-flutter","plugin-ancien":null,"plugin-flutter":null}'
same "sans --force-remove : forceRemoveDeletedPlugins n'est pas posé" "$(jq -c 'has("forceRemoveDeletedPlugins")' "$rm_mj")" "false"
same "le contrôle des chaînes : aucune erreur après le retrait" "$(renames_errors "$rm_mj" 2>&1)" ""
has "market-remove dit l'entrée retirée" "$removed" "marketplace.json : entrée plugin-flutter retirée"
has "market-remove dit le renvoi vers null" "$removed" "renames : plugin-flutter → null"
has "market-remove dit la chaîne gardée" "$removed" "flutter-forge → plugin-flutter → null"
same "README : la ligne du tableau est retirée" "$(grep -c '^| `plugin-flutter` | ' "$rm_readme")" "0"
same "README : la ligne d'installation est retirée" "$(grep -cxF 'claude plugin install plugin-flutter@soon --scope user' "$rm_readme")" "0"
has "market-remove dit la ligne du tableau retirée" "$removed" "README : ligne du tableau retirée"
has "market-remove dit la ligne d'installation retirée" "$removed" "README : ligne d'installation retirée"
n=$(grep -nF "flutter-forge s'appelle désormais plugin-flutter" "$rm_readme" | cut -d: -f1)
has "une mention en prose est à relire, avec sa ligne" "$removed" "à relire : README ligne $n : flutter-forge s'appelle désormais plugin-flutter"
n=$(grep -nxF 'claude plugin uninstall plugin-flutter@soon --scope user' "$rm_readme" | cut -d: -f1)
has "la ligne de désinstallation est à relire" "$removed" "à relire : README ligne $n : claude plugin uninstall plugin-flutter@soon --scope user"
lacks "un nom qui commence pareil n'est pas une mention" "$removed" "plugin-flutter-web"
same "deux mentions à relire, pas plus" "$(grep -c '^à relire : ' <<<"$removed")" "2"
same "README : une ligne du tableau par entrée" "$(grep -c '^| `plugin-' "$rm_readme")" "$(jq '.plugins | length' "$rm_mj")"
has "market-remove dit que rien n'est commité" "$removed" "rien n'est commité"
has "market-remove renvoie aux commandes de Soon, avec l'archivage du dépôt retiré" "$removed" "forge.sh market-commands $rm_copy --pr <n> --archive soonlysoul/plugin-flutter"
has "journal du catalogue : le retrait" "$(tail -n 1 "$m/JOURNAL.md")" "forge.sh market-remove plugin-flutter"
valid "chaîne flutter-forge → plugin-flutter → null : validation stricte"
state=$(rm_files)
ok "market-remove deux fois : sans erreur" forge market-remove "$rm_copy" plugin-flutter
has "market-remove deux fois : déjà retiré" "$OUT" "déjà retiré"
same "market-remove deux fois : rien ne change" "$(rm_files)" "$state"

echo "-- retrait d'un plugin : renvoi vers un successeur"
ok "market-remove --to renvoie plugin-motion vers plugin-video" forge market-remove "$rm_copy" plugin-motion --to plugin-video
moved=$OUT
same "plugin-motion n'est plus une entrée" "$(jq -c '[.plugins[].name]' "$rm_mj")" '["plugin-nixos","plugin-video","plugin-sql"]'
same "renames : plugin-motion renvoie à plugin-video, l'historique gardé" "$(jq -c '.renames' "$rm_mj")" \
  '{"flutter-forge":"plugin-flutter","plugin-ancien":null,"plugin-flutter":null,"plugin-motion":"plugin-video"}'
has "market-remove dit le renvoi vers le successeur" "$moved" "renames : plugin-motion → plugin-video"
same "README : la ligne du tableau de plugin-motion est retirée" "$(grep -c '^| `plugin-motion` | ' "$rm_readme")" "0"
same "README : la ligne d'installation de plugin-motion est retirée" "$(grep -cxF 'claude plugin install plugin-motion@soon --scope user' "$rm_readme")" "0"
same "README : la ligne du tableau du successeur reste" "$(grep -c '^| `plugin-video` | ' "$rm_readme")" "1"
same "README : la ligne d'installation du successeur reste" "$(grep -cxF 'claude plugin install plugin-video@soon --scope user' "$rm_readme")" "1"
lacks "aucune autre mention de plugin-motion : rien à relire" "$moved" "à relire : README"
has "renvoi vers un successeur : les commandes de Soon sans archivage" "$moved" "forge.sh market-commands $rm_copy --pr <n>"
lacks "renvoi vers un successeur : l'ancien dépôt n'est pas à archiver (GitHub redirige un dépôt renommé)" "$moved" "--archive"
valid "renvoi vers un successeur : validation stricte"
state=$(rm_files)
ok "market-remove --to deux fois : sans erreur" forge market-remove "$rm_copy" plugin-motion --to plugin-video
has "market-remove --to deux fois : déjà retiré" "$OUT" "déjà retiré"
same "market-remove --to deux fois : rien ne change" "$(rm_files)" "$state"

echo "-- retrait d'un plugin : refus"
state=$(rm_files)
OUT=$(forge market-remove "$rm_copy" plugin-sql --to plugin-absent 2>&1); rc=$?
same "successeur qui n'est pas une entrée : refusé, sortie 2" "$rc" "2"
has "le refus renvoie à market-add d'abord" "$OUT" "forge.sh market-add"
has "le refus dit d'abord" "$OUT" "d'abord"
ko "successeur retiré lui-même : refusé" forge market-remove "$rm_copy" plugin-sql --to plugin-flutter
ko "un plugin ne se renvoie pas vers lui-même" forge market-remove "$rm_copy" plugin-sql --to plugin-sql
ko "un nom qui n'est ni une entrée ni un nom de renames : refusé" forge market-remove "$rm_copy" plugin-inconnu
has "le refus le dit" "$OUT" "ni une entrée"
ko "un nom déjà renvoyé vers null ne se renvoie pas ailleurs" forge market-remove "$rm_copy" plugin-ancien --to plugin-video
has "le refus dit que renames ne se réécrit pas" "$OUT" "ne se réécrit pas"
ko "un nom déjà renvoyé vers un successeur ne se renvoie pas vers null" forge market-remove "$rm_copy" plugin-motion
has "le refus nomme le successeur déjà inscrit" "$OUT" "plugin-video"
ko "--to sans successeur : refusé" forge market-remove "$rm_copy" plugin-sql --to
ko "option inconnue : refusée" forge market-remove "$rm_copy" plugin-sql --vite
ko "l'appel sans nom : refusé" forge market-remove "$rm_copy"
same "refus : marketplace.json et README inchangés" "$(rm_files)" "$state"
# A copy whose renames already fails: nothing is removed until it is mended by hand.
broken=$TMP/copie-retrait-rompue
cp -r "$rm_copy" "$broken"
jq '.renames["vieux-nom"] = "plugin-absent"' "$broken/.claude-plugin/marketplace.json" >"$TMP/mj.tmp" && mv "$TMP/mj.tmp" "$broken/.claude-plugin/marketplace.json"
broken_state=$(sha256sum "$broken/.claude-plugin/marketplace.json" "$broken/README.md")
OUT=$(forge market-remove "$broken" plugin-sql 2>&1); rc=$?
same "renames déjà sans issue : refusé, sortie 2" "$rc" "2"
has "le refus nomme la clé sans issue" "$OUT" "renames.vieux-nom"
same "renames déjà sans issue : rien ne change" "$(sha256sum "$broken/.claude-plugin/marketplace.json" "$broken/README.md")" "$broken_state"
# An entry whose name renames already maps — a plugin removed, then listed again: its key stays.
again=$TMP/copie-retrait-reprise
cp -r "$rm_copy" "$again"
jq '.renames["plugin-nixos"] = null' "$again/.claude-plugin/marketplace.json" >"$TMP/mj.tmp" && mv "$TMP/mj.tmp" "$again/.claude-plugin/marketplace.json"
ko "un successeur que renames renvoie ailleurs : refusé" forge market-remove "$again" plugin-sql --to plugin-nixos
has "le refus nomme renames" "$OUT" "renames"
ko "une entrée déjà renvoyée vers null ne se renvoie pas vers un successeur" forge market-remove "$again" plugin-nixos --to plugin-video
ok "une entrée déjà renvoyée vers null se retire" forge market-remove "$again" plugin-nixos
same "l'entrée est retirée" "$(jq -c '[.plugins[].name]' "$again/.claude-plugin/marketplace.json")" '["plugin-video","plugin-sql"]'
same "sa clé de renames reste telle quelle" "$(jq -c '.renames | to_entries | map(select(.key == "plugin-nixos")) | from_entries' "$again/.claude-plugin/marketplace.json")" '{"plugin-nixos":null}'
valid "entrée déjà renvoyée vers null, retirée : validation stricte" "$again"

echo "-- retrait d'un plugin : --force-remove"
ok "market-remove --force-remove retire plugin-sql" forge market-remove "$rm_copy" plugin-sql --force-remove
forced=$OUT
same "forceRemoveDeletedPlugins : vrai, au niveau du catalogue" "$(jq -c '.forceRemoveDeletedPlugins' "$rm_mj")" "true"
same "plugin-sql renvoyé vers null" "$(jq -c '.renames | has("plugin-sql") and .["plugin-sql"] == null' "$rm_mj")" "true"
has "market-remove dit forceRemoveDeletedPlugins posé" "$forced" "forceRemoveDeletedPlugins posé"
valid "forceRemoveDeletedPlugins : validation stricte"
state=$(rm_files)
ok "market-remove --force-remove deux fois : sans erreur" forge market-remove "$rm_copy" plugin-sql --force-remove
has "market-remove --force-remove deux fois : déjà retiré" "$OUT" "déjà retiré"
same "market-remove --force-remove deux fois : rien ne change" "$(rm_files)" "$state"
same "forceRemoveDeletedPlugins : une seule clé" "$(grep -c '"forceRemoveDeletedPlugins"' "$rm_mj")" "1"
same "market-remove ne commite rien" "$(git -C "$rm_copy" rev-list --count HEAD)" "$rm_commits"
ok "market-close referme la copie du retrait" forge market-close "$rm_copy"
ko "copie refermée : market-remove refusé à nouveau" forge market-remove "$rm_copy" plugin-video

echo "-- les commandes de Soon : market-commands"
# The copy now maps, on its branch, plugin-flutter and plugin-sql to null and plugin-motion to
# plugin-video, three names origin/main still lists; flutter-forge and plugin-ancien were already
# out of origin/main. market-commands reads the copy, executes nothing — and reads a closed copy.
before=$(snapshot "$rm_copy")
ok "market-commands donne les commandes de Soon" forge market-commands "$rm_copy" --pr 14 --pr 13 --delete-branch catalogue/ajout \
  --archive soonlysoul/plugin-flutter --archive soonlysoul/plugin-sql
cmds=$OUT
has "en tête : ces gestes sont ceux de Soon, plugin-forge n'en exécute aucun" "$(head -n 1 <<<"$cmds")" "plugin-forge n'en exécute aucun"
same "les sections, numérotées, dans l'ordre" "$(grep -E '^[0-9]+\. ' <<<"$cmds" | cut -c1-24)" "$(printf '%s\n' \
  "1. Relire puis fusionner" "2. Supprimer sur GitHub l" "3. Archiver les dépôts de" "4. Sur chaque poste, une " "5. Vérifier :" | cut -c1-24)"
same "les commandes exactes, dans l'ordre" "$(sed -n 's/^     //p' <<<"$cmds")" "$(printf '%s\n' \
  "gh pr merge 14 --repo soonlysoul/claude-plugins --merge" \
  "gh pr merge 13 --repo soonlysoul/claude-plugins --merge" \
  "git -C $rm_copy push origin --delete catalogue/ajout" \
  "gh repo edit soonlysoul/claude-plugins --delete-branch-on-merge" \
  "gh repo archive soonlysoul/plugin-flutter --yes" \
  "gh repo archive soonlysoul/plugin-sql --yes" \
  "claude plugin marketplace update soon" \
  "claude plugin uninstall plugin-flutter@soon --scope user" \
  "claude plugin uninstall plugin-sql@soon --scope user" \
  "claude plugin install plugin-video@soon --scope user" \
  "claude plugin uninstall plugin-motion@soon --scope user" \
  "claude plugin list")"
has "l'archivage se dit réversible" "$cmds" "gh repo unarchive"
has "l'archivage met en garde contre l'ancien nom d'un dépôt renommé" "$cmds" "jamais l'ancien nom d'un dépôt renommé"
has "les désinstallations sont dites de secours" "$cmds" "secours"
lacks "un nom déjà hors de origin/main n'est pas désinstallé" "$cmds" "flutter-forge@soon"
lacks "plugin-ancien, déjà retiré sur origin/main, n'est pas désinstallé" "$cmds" "plugin-ancien"
same "market-commands ne change rien à la copie" "$(snapshot "$rm_copy")" "$before"
[[ ! -s $rm_gh/calls.log ]] && pass "market-commands n'appelle pas gh" || fail "market-commands n'appelle pas gh" "$(cat "$rm_gh/calls.log")"
ok "market-commands sans option" forge market-commands "$rm_copy"
lacks "sans --pr : aucune fusion" "$OUT" "gh pr merge"
lacks "sans --delete-branch : aucune suppression de branche" "$OUT" "push origin --delete"
lacks "sans --delete-branch : pas de réglage du dépôt" "$OUT" "delete-branch-on-merge"
lacks "sans --archive : aucun archivage" "$OUT" "gh repo archive"
same "sans option : la mise à jour du poste puis la vérification" "$(grep -E '^[0-9]+\. ' <<<"$OUT" | cut -c1-12)" "$(printf '%s\n' "1. Sur chaque poste" "2. Vérifier :" | cut -c1-12)"
has "sans option : les désinstallations de secours restent" "$OUT" "claude plugin uninstall plugin-sql@soon --scope user"
# origin/main unreadable: every name of renames in the working tree, each chain followed to its end.
loose=$TMP/copie-sans-origin
cp -r "$rm_copy" "$loose"
git -C "$loose" remote remove origin
ok "market-commands sans origin/main" forge market-commands "$loose"
has "origin/main illisible : il le dit" "$OUT" "origin/main illisible"
has "sans origin/main : un nom de la chaîne suivie jusqu'à null" "$OUT" "claude plugin uninstall flutter-forge@soon --scope user"
has "sans origin/main : un nom renvoyé vers null" "$OUT" "claude plugin uninstall plugin-ancien@soon --scope user"
has "sans origin/main : le successeur s'installe" "$OUT" "claude plugin install plugin-video@soon --scope user"
same "market-commands n'appelle toujours pas gh" "$(cat "$rm_gh/calls.log" 2>/dev/null)" ""
ko "market-commands refuse un dossier qui n'est pas une copie du catalogue" forge market-commands "$plain"
ko "market-commands refuse un numéro de PR qui n'en est pas un" forge market-commands "$rm_copy" --pr douze
ko "market-commands refuse un dépôt sans propriétaire" forge market-commands "$rm_copy" --archive plugin-flutter
ko "market-commands refuse d'archiver le catalogue lui-même" forge market-commands "$rm_copy" --archive soonlysoul/claude-plugins
ko "market-commands refuse d'archiver le dépôt d'une entrée encore au catalogue" forge market-commands "$rm_copy" --archive soonlysoul/Plugin-Video
has "le refus nomme l'entrée" "$OUT" "porte encore l'entrée plugin-video"
ko "market-commands refuse de supprimer main" forge market-commands "$rm_copy" --delete-branch main
ko "market-commands refuse une option inconnue" forge market-commands "$rm_copy" --vite
same "rien n'est commité dans la copie du retrait" "$(git -C "$rm_copy" rev-list --count HEAD)" "$rm_commits"
ok "la mémoire du catalogue reste en forme après le retrait" forge memory-check "$home"
finish
