#!/usr/bin/env bash
# forge.sh cost: the always-on context cost of a plugin, as `claude plugin details` projects it.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/plugin.sh"
SUITE="coût en contexte"
isolate

# The report, on a canned output of `claude plugin details`: no session, no quota.
details=$'plugin-essai 0.1.0\n\nProjected token cost\n  Always-on:   ~1,240 tok   added to every session\n\nPer-component (rounded)\n  component  always-on  on-invoke\n  review          ~180       ~5.2k\n  manual           ~30       < 20\n  lecteur       ~1,030        ~400\n\n  On-invoke cost is paid each time a skill or agent fires.\n'
report() { FORGE_ROOT=$PLUGIN_ROOT bash -c '. "$FORGE_ROOT/scripts/lib/common.sh"; . "$FORGE_ROOT/scripts/lib/cost.sh"; cost_report "$1" "$2"' _ "$details" "$1"; }
OUT=$(report fail); rc=$?
same "au-delà du budget, en mode échec : sortie 1" "$rc" "1"
has "coût total lu" "$OUT" "1240 tokens"
has "seuil dit" "$OUT" "1000"
has "composant au-delà de 150 tokens signalé" "$OUT" "review"
has "coût à l'appel au-delà de 5 000 tokens signalé" "$OUT" "5200"
has "composant le plus lourd signalé" "$OUT" "lecteur"
lacks "composant léger non signalé" "$(grep -i alerte <<<"$OUT")" "manual"
OUT=$(report alert); rc=$?
same "au-delà du budget, en mode alerte : sortie 0" "$rc" "0"
has "alerte dite" "$OUT" "alerte"
details=$'x 0.1.0\n  Always-on:   ~96 tok   added to every session\n  component  always-on  on-invoke\n  review           ~40        ~20\n'
OUT=$(report fail); rc=$?
same "sous le budget : sortie 0" "$rc" "0"
has "coût sous le seuil" "$OUT" "96 tokens"
details='rien de lisible'
OUT=$(report fail); rc=$?
same "sortie illisible : sortie 1, jamais un succès" "$rc" "1"

if command -v claude >/dev/null 2>&1; then
  d=$TMP/plugin-essai
  make_plugin "$d"; add_skill "$d" review
  ok "cost mesure un plugin d'essai" forge cost "$d"
  has "coût permanent donné" "$OUT" "coût permanent"
  has "composant listé" "$OUT" "review"
  for i in 1 2 3 4 5 6 7 8 9; do
    mkdir -p "$d/skills/gros$i"
    printf -- '---\nname: gros%s\ndescription: %s Not for anything else.\n---\n\n## Key rules\n\n- One.\n' "$i" "$(printf 'Review migration number %s carefully. %.0s' $(seq 1 60))" >"$d/skills/gros$i/SKILL.md"
  done
  ko "plugin au-delà de 1 000 tokens : échec" forge cost "$d"
  has "dépassement dit" "$OUT" "au-delà"
  ok "le même en mode alerte : sortie 0" forge cost "$d" --alert
else
  skip "mesure par claude plugin details" "claude introuvable"
fi
ko "dossier sans plugin refusé" forge cost "$TMP"
finish
