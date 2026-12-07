#!/usr/bin/env bash
# The transverse lessons, LECONS.md: outside the plugin, shared by every plugin, never lost.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="leçons transverses"
isolate
file=$PLUGIN_FORGE_HOME/LECONS.md

same "chemin sous PLUGIN_FORGE_HOME" "$(forge lessons path)" "$file"
same "chemin sous XDG_DATA_HOME" "$(env -u PLUGIN_FORGE_HOME XDG_DATA_HOME="$TMP/xdg" bash "$FORGE" lessons path)" "$TMP/xdg/plugin-forge/LECONS.md"
same "chemin par défaut sous ~/.local/share" "$(env -u PLUGIN_FORGE_HOME -u XDG_DATA_HOME HOME="$TMP/home" bash "$FORGE" lessons path)" "$TMP/home/.local/share/plugin-forge/LECONS.md"
case $(forge lessons path) in "$PLUGIN_ROOT"/*) fail "leçons hors du plugin" ;; *) pass "leçons hors du plugin, donc hors de son cache" ;; esac

ok "show sans fichier" forge lessons show
has "aucune leçon dite" "$OUT" "aucune leçon"
[[ ! -e $file ]] && pass "show n'écrit rien" || fail "show n'écrit rien"

ko "un fait de plateforme exige sa source" forge lessons add fait "le validateur ne lit pas .lsp.json"
ok "add fait" forge lessons add fait "le validateur ne lit pas .lsp.json" --version 2.1.337 --source "sonde validate --strict"
has "fait daté, avec version et source" "$(cat "$file")" "- 2026-12-07 | Claude Code 2.1.337 | sonde validate --strict | le validateur ne lit pas .lsp.json"
ok "add piège" forge lessons add piège "un test qui lance git hors d'un dossier temporaire commite dans le dépôt" --plugin plugin-essai
has "piège avec son plugin" "$(sed -n '/^## Pièges/,/^## Préférences/p' "$file")" "| plugin-essai | un test qui lance git"
ok "add préférence" forge lessons add préférence "une question par appel"
has "préférence notée" "$(sed -n '/^## Préférences de Soon/,/^## Contre/p' "$file")" "une question par appel"
ko "une leçon contre le modèle nomme sa règle" forge lessons add contre-modèle "MIT n'est pas toujours possible"
ok "add contre-modèle" forge lessons add contre-modèle "MIT n'est pas toujours possible" --règle M5
has "proposée au bilan, jamais appliquée" "$(sed -n '/^## Contre le modèle/,$p' "$file")" "| M5 | MIT n'est pas toujours possible — à proposer au bilan"
ko "sorte inconnue refusée" forge lessons add humeur "bonne"

before=$(wc -l <"$file")
ok "une leçon déjà notée n'est pas répétée" forge lessons add préférence "une question par appel"
same "fichier inchangé" "$(wc -l <"$file")" "$before"
ko "un identifiant est refusé" forge lessons add piège "le jeton gh$(printf p)_$(printf 'B%.0s' $(seq 1 40)) a fui"
lacks "rien n'en est écrit" "$(cat "$file")" "BBBB"

ok "count" forge lessons count
has "décompte par section" "$OUT" "faits de plateforme : 1, pièges : 1, préférences : 1, contre le modèle : 1"
ok "show donne le fichier" forge lessons show
has "show contient les leçons" "$OUT" "une question par appel"
ok "check : forme tenue" forge lessons check
echo "- ligne sans date" >>"$file"
ko "check : ligne hors forme refusée" forge lessons check
finish
