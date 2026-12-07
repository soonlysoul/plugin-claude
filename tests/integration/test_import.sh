#!/usr/bin/env bash
# forge.sh import-memory: a memory in plugin-plugin's format goes into docs/memoire/ and nothing
# is lost (acceptance criterion c).
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/plugin.sh"
. "$PLUGIN_ROOT/tests/helpers/foreign.sh"
SUITE="import d'une mémoire au format de plugin-plugin"
isolate
d=$TMP/plugin-sql
make_plugin "$d" plugin-sql
add_pp_memory "$d"
git -C "$d" add -A; git -C "$d" commit -q -m "mémoire de plugin-plugin"
originals=(docs/FICHE.md PROGRESS.md .plugin-plugin/approvals.log .plugin-plugin/decisions.md .plugin-plugin/checkpoint.md)
declare -A sum
for f in "${originals[@]}"; do sum[$f]=$(sha256sum <"$d/$f"); done
m=$d/docs/memoire

ko "avant l'import, la mémoire d'un autre format est un écart" forge check "$d"
has "écart nommé" "$OUT" "PROGRESS.md"
ok "import-memory importe" forge import-memory "$d"
for f in "${originals[@]}"; do
  same "rien n'est perdu : $f, octet pour octet" "$(sha256sum <"$m/import/$f" 2>/dev/null)" "${sum[$f]}"
  [[ ! -e $d/$f ]] && pass "$f a quitté son ancien emplacement" || fail "$f a quitté son ancien emplacement"
done
[[ ! -d $d/.plugin-plugin ]] && pass ".plugin-plugin/ n'existe plus" || fail ".plugin-plugin/ n'existe plus"
cadrage=$(cat "$m/CADRAGE.md")
has "ligne [dit] reprise" "$cadrage" "- besoin : relire les migrations SQL avant qu'elles tournent — [dit] 2026-12-07"
has "[ajouté] devient [proposé]" "$cadrage" "- hors périmètre : écrire les migrations — [proposé] 2026-12-07"
has "« pour qui » devient utilisateurs" "$cadrage" "- utilisateurs : Soon — [dit]"
has "nom repris" "$cadrage" "- nom : plugin-sql — [dit]"
has "hypothèse gardée comme hypothèse" "$cadrage" "- langue des identifiants : anglais — [hypothèse]"
has "une ligne « … » reste à demander" "$cadrage" "- évals payantes : à demander"
has "composants de la fiche repris" "$cadrage" "skill review"
decisions=$(cat "$m/DECISIONS.md")
has "décision déléguée reprise, datée" "$decisions" "## 2026-10-23 — Quel moteur SQL viser ?"
has "choix repris" "$decisions" "- choix : PostgreSQL seul"
has "raison reprise" "$decisions" "- raison : le seul que Soon utilise"
journal=$(cat "$m/JOURNAL.md")
has "approbation d'origine au journal, à sa date" "$journal" "2026-10-20 | import | approbation de docs/FICHE.md"
has "PROGRESS.md résumé en une ligne" "$journal" "PROGRESS.md"
has "AUDIT.md liste la mémoire importée" "$(sed -n '/^## Mémoire importée/,$p' "$m/AUDIT.md")" "docs/FICHE.md"
ko "une approbation d'un autre format ne vaut pas accord" forge accord "$d"
ok "mémoire en forme après l'import" forge memory-check "$d"
ok "plus d'écart après l'import" forge check "$d"

before=$(cd "$d" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)
ok "un second import ne trouve rien" forge import-memory "$d"
has "rien à importer dit" "$OUT" "rien à importer"
same "un second import ne change rien" "$(cd "$d" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)" "$before"

# A line Soon already answered here is not overwritten by the imported one.
e=$TMP/plugin-deux
make_plugin "$e" plugin-deux
forge cadrage-set "$e" besoin dit "le besoin dit ici" >/dev/null
add_pp_memory "$e"
ok "import sur un cadrage déjà commencé" forge import-memory "$e"
has "la réponse déjà consignée reste" "$(cat "$e/docs/memoire/CADRAGE.md")" "- besoin : le besoin dit ici — [dit]"
has "le conflit est noté dans l'audit" "$(cat "$e/docs/memoire/AUDIT.md")" "besoin"
finish
