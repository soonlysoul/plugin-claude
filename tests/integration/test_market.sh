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
finish
