#!/usr/bin/env bash
# The re-audit: every probe of the facts base replayed against the installed claude.
# Falsified copies of the base prove each kind of gap is reported.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="ré-audit des faits de plateforme"
FORGE="$PLUGIN_ROOT/scripts/forge.sh"
BASE="$PLUGIN_ROOT/scripts/facts/facts.json"
export FORGE_TODAY=2031-01-02

# reaudit <facts file> [args...]: sets OUT and RC.
reaudit() {
  local file=$1
  shift
  OUT=$(FORGE_FACTS="$file" bash "$FORGE" reaudit "$@" 2>&1)
  RC=$?
}

new_tmp
if ! command -v claude >/dev/null 2>&1; then
  skip "ré-audit de la base réelle" "claude introuvable dans le PATH"
  skip "copies faussées" "claude introuvable dans le PATH"
else
  installed=$(claude --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)

  reaudit "$BASE"
  same "la base réelle : sortie 0" "$RC" 0
  has "la base réelle : une ligne ok par sonde" "$OUT" "ok validator-provides-keys"
  lacks "la base réelle : aucun écart" "$OUT" "ÉCART"
  has "la base réelle : le bilan nomme la version installée" "$OUT" "Claude Code $installed"
  has "un fait to-verify est listé à revérifier" "$OUT" "à revérifier "

  # A small base keeps the falsified runs short: the kinds probe, one failing probe, one doc fact.
  bad=$(jq -r 'first(.[] | select(.probe.expect.exit == 1 and .id != "validator-provides-keys")) | .id' "$BASE")
  doc=$(jq -r 'first(.[] | select((has("probe") | not) and .status == "verified")) | .id' "$BASE")
  jq --arg bad "$bad" --arg doc "$doc" \
    '[.[] | select(.id == $bad or .id == $doc or .id == "validator-provides-keys")]' "$BASE" >"$TMP/small.json"

  reaudit "$TMP/small.json"
  same "la base réduite : sortie 0" "$RC" 0

  jq --arg bad "$bad" '(.[] | select(.id == $bad) | .probe.expect.exit) = 0' "$TMP/small.json" >"$TMP/wrong.json"
  reaudit "$TMP/wrong.json"
  same "une sonde qui attend un succès sur un plugin invalide : sortie 1" "$RC" 1
  has "l'écart nomme le fait" "$OUT" "ÉCART $bad"
  has "les autres sondes restent ok" "$OUT" "ok validator-provides-keys"

  jq --arg bad "$bad" '(.[] | select(.id == $bad) | .probe.expect.match) = "phrase que le validateur ne dit pas"' \
    "$TMP/small.json" >"$TMP/match.json"
  reaudit "$TMP/match.json"
  same "une sonde dont le texte attendu manque : sortie 1" "$RC" 1
  has "l'écart de texte nomme le fait" "$OUT" "ÉCART $bad"

  jq --arg doc "$doc" '(.[] | select(.id == $doc) | .claude_version) = "2.0.0"' "$TMP/small.json" >"$TMP/old.json"
  reaudit "$TMP/old.json"
  same "un fait sans sonde plus ancien que la version installée : sortie 0" "$RC" 0
  has "il est listé à revérifier, avec sa source" "$OUT" "à revérifier $doc : https://code.claude.com/docs/en/"

  jq '(.[] | select(.id == "validator-provides-keys") | .values) -= ["skills"]' "$TMP/small.json" >"$TMP/kinds.json"
  reaudit "$TMP/kinds.json"
  same "une sorte de composant que le modèle ignore : sortie 1" "$RC" 1
  has "la sorte nouvelle est nommée" "$OUT" "nouvelle sorte de composant « skills »"

  jq --arg doc "$doc" 'map(.claude_version = "2.0.0" | .date = "2020-01-01")' "$TMP/small.json" >"$TMP/stamp.json"
  reaudit "$TMP/stamp.json" --stamp
  same "--stamp : sortie 0" "$RC" 0
  same "--stamp date le fait dont la sonde a passé" \
    "$(jq -r --arg id "$bad" '.[] | select(.id == $id) | "\(.claude_version) \(.date)"' "$TMP/stamp.json")" "$installed 2031-01-02"
  same "--stamp laisse le fait sans sonde, à relire dans la documentation" \
    "$(jq -r --arg id "$doc" '.[] | select(.id == $id) | "\(.claude_version) \(.date)"' "$TMP/stamp.json")" "2.0.0 2020-01-01"
  OUT=$(FORGE_FACTS="$TMP/stamp.json" bash "$FORGE" facts confirm "$doc" 2>&1)
  same "facts confirm date un fait relu dans la documentation" \
    "$(jq -r --arg id "$doc" '.[] | select(.id == $id) | "\(.claude_version) \(.date)"' "$TMP/stamp.json")" "$installed 2031-01-02"

  jq --arg bad "$bad" '(.[] | select(.id == $bad) | .probe.expect.exit) = 0' "$TMP/small.json" >"$TMP/nostamp.json"
  before=$(<"$TMP/nostamp.json")
  reaudit "$TMP/nostamp.json" --stamp
  same "--stamp ne date pas un fait en écart" \
    "$(jq -r --arg id "$bad" '.[] | select(.id == $id) | .date' "$TMP/nostamp.json")" \
    "$(jq -r --arg id "$bad" '.[] | select(.id == $id) | .date' <<<"$before")"
fi

# Without claude the re-audit is blocked, never green.
bin="$TMP/bin"
mkdir "$bin"
IFS=: read -ra dirs <<<"$PATH"
for entry in "${dirs[@]}"; do
  [[ -d $entry ]] || continue
  for tool in "$entry"/*; do
    [[ -x $tool && ! -d $tool && ${tool##*/} != claude && ! -e $bin/${tool##*/} ]] && ln -s "$tool" "$bin/${tool##*/}"
  done
done
OUT=$(PATH="$bin" FORGE_FACTS="$BASE" bash "$FORGE" reaudit 2>&1)
same "sans claude : sortie 2" "$?" 2
has "sans claude : le blocage est dit" "$OUT" "bloqué"

printf '[]' >"$TMP/empty.json"
ko "une base mal formée est refusée avant toute sonde" env FORGE_FACTS="$TMP/empty.json" bash "$FORGE" reaudit
finish
