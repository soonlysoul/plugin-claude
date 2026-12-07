#!/usr/bin/env bash
# The form of the facts base, without claude: every fact dated, sourced, well-formed.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="base de faits : forme"
FORGE="$PLUGIN_ROOT/scripts/forge.sh"
BASE="$PLUGIN_ROOT/scripts/facts/facts.json"

ok "la base réelle est bien formée" bash "$FORGE" facts check
count=$(jq 'length' "$BASE" 2>/dev/null || echo 0)
if ((count >= 40)); then pass "au moins 40 faits ($count)"; else fail "au moins 40 faits" "trouvé $count"; fi
ok "chaque sujet du modèle a ses faits" jq -e '
  [.[].id] as $ids
  | all(("manifest-", "marketplace-", "skill-", "agent-", "hook-", "mcp-", "cli-", "data-", "validator-provides-keys"); . as $p | any($ids[]; startswith($p)))' "$BASE"
ok "un fait à vérifier en session est marqué to-verify" jq -e 'any(.[]; .status == "to-verify")' "$BASE"
OUT=$(bash "$FORGE" facts list 2>&1)
has "facts list donne chaque fait" "$OUT" "validator-provides-keys"
OUT=$(bash "$FORGE" facts show validator-provides-keys 2>&1)
has "facts show donne la source" "$OUT" "https://code.claude.com/docs/en/"
ko "facts show refuse un id inconnu" bash "$FORGE" facts show no-such-fact

# Each falsified copy must be refused, with the reason.
new_tmp
# falsify <label> <expected message> <jq filter>
falsify() {
  jq "$3" "$BASE" >"$TMP/facts.json" 2>/dev/null
  if OUT=$(FORGE_FACTS="$TMP/facts.json" bash "$FORGE" facts check 2>&1); then
    fail "$1" "la copie faussée est acceptée"
  elif [[ $OUT == *"$2"* ]]; then pass "$1"
  else fail "$1" "attendu « $2 » dans : ${OUT:0:300}"; fi
}
falsify "refuse un id en double" "id en double" '. + [.[0]]'
falsify "refuse un id hors kebab-case" "id hors kebab-case" '.[0].id = "Bad_Id"'
falsify "refuse un fait sans énoncé" "statement" 'del(.[0].statement)'
falsify "refuse une version mal formée" "claude_version" '.[0].claude_version = "2.1"'
falsify "refuse une date mal formée" "date" '.[0].date = "07/12/2026"'
falsify "refuse un statut inconnu" "status" '.[0].status = "maybe"'
falsify "refuse un fait verified sans source de la documentation" "source" \
  '(first(.[] | select(.status == "verified")) | .source) = "mémoire"'
falsify "refuse une sonde au chemin absolu" "chemin" \
  '(first(.[] | select(.probe)) | .probe.files) += {"/etc/x": "y"}'
falsify "refuse une sonde qui sort du dossier" "chemin" \
  '(first(.[] | select(.probe)) | .probe.files) += {"../x": "y"}'
falsify "refuse une sonde à la commande inconnue" "command" \
  '(first(.[] | select(.probe)) | .probe.command) = "run"'
falsify "refuse une sonde sans code de sortie attendu" "expect.exit" \
  '(first(.[] | select(.probe)) | .probe.expect) |= del(.exit)'
falsify "refuse validator-provides-keys sans values" "values" \
  '(.[] | select(.id == "validator-provides-keys")) |= del(.values)'
falsify "refuse une base qui n'est pas un tableau" "tableau" '{facts: .}'
finish
