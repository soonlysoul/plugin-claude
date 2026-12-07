#!/usr/bin/env bash
# docs/MODELE.md: every rule carries its check, its reason and its source; every fact it cites is
# in the facts base; it covers every kind of component the validator declares.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="modèle docs/MODELE.md"
FACTS="$PLUGIN_ROOT/scripts/facts/facts.json"

# model_errors <MODELE.md>: one line per defect.
model_errors() {
  local model=$1 numbers id key line rule
  [[ -f $model ]] || { echo "docs/MODELE.md absent"; return; }
  numbers=$(grep -oE '^### M[0-9]+\.' "$model" | tr -dc '0-9\n')
  [[ -n $numbers && $numbers == "$(seq 1 "$(grep -c . <<<"$numbers")")" ]] || echo "règles à titrer « ### M<n>. », numérotées de 1 en 1"
  awk 'function check() { if (!c) print rule " sans contrôle"; if (!r) print rule " sans raison"; if (!s) print rule " sans source" }
       /^### M[0-9]+\./ { if (rule != "") check(); rule = $2; sub(/\.$/, "", rule); c = r = s = 0; next }
       /^- Contrôle : ./ { c = 1 } /^- Raison : ./ { r = 1 } /^- Source : ./ { s = 1 }
       END { if (rule != "") check() }' "$model"
  while IFS= read -r line; do
    while IFS= read -r id; do
      [[ -n $id ]] || continue
      case $(jq -r --arg id "$id" '.[] | select(.id == $id) | .status' "$FACTS") in
        verified) ;;
        to-verify) [[ $line == *"à vérifier"* ]] || echo "fait « $id » cité comme acquis alors qu'il reste à vérifier" ;;
        *) echo "fait cité absent de la base : $id" ;;
      esac
    done < <(grep -oE '`[a-z0-9]+(-[a-z0-9]+)+`' <<<"$line" | tr -d '`' | sort -u)
  done < <(grep '^- Source : ' "$model")
  while IFS= read -r key; do
    grep -qF "\`$key\`" "$model" || echo "sorte de composant « $key » que le validateur déclare, absente du modèle"
  done < <(jq -r '.[] | select(.id == "validator-provides-keys") | .values[]' "$FACTS")
  # A rule a check names must exist.
  while IFS= read -r rule; do
    grep -qE "^### $rule\\. " "$model" || echo "règle $rule nommée par un contrôle, absente du modèle"
  done < <(grep -ohE '^# M[0-9]+' "$PLUGIN_ROOT/scripts/lib/check.sh" "$PLUGIN_ROOT/tests/components-form.sh" | tr -d '# ' | sort -u)
  grep -qF 'docs/memoire/' "$model" || echo "le modèle ne dit rien de docs/memoire/"
}

errors=$(model_errors "$PLUGIN_ROOT/docs/MODELE.md")
if [[ -z $errors ]]; then pass "docs/MODELE.md : chaque règle a son contrôle, sa raison et sa source"; else fail "docs/MODELE.md" "$errors"; fi
count=$(grep -cE '^### M[0-9]+\.' "$PLUGIN_ROOT/docs/MODELE.md" 2>/dev/null)
((count >= 20)) && pass "$count règles" || fail "au moins vingt règles" "trouvé ${count:-0}"

# The check refuses a falsified copy.
new_tmp
mutate() { # <label> <expected word> <sed program>
  sed -E "$3" "$PLUGIN_ROOT/docs/MODELE.md" >"$TMP/MODELE.md" 2>/dev/null
  errors=$(model_errors "$TMP/MODELE.md")
  if [[ $errors == *"$2"* ]]; then pass "modèle faussé refusé : $1"; else fail "modèle faussé refusé : $1" "attendu « $2 », obtenu : ${errors:0:300}"; fi
}
mutate "règle sans source" "M3 sans source" '/^### M3\./,/^### M4\./{/^- Source : /d}'
mutate "règle sans raison" "M8 sans raison" '/^### M8\./,/^### M9\./{/^- Raison : /d}'
mutate "règle sans contrôle" "M17 sans contrôle" '/^### M17\./,/^### M18\./{/^- Contrôle : /d}'
mutate "fait cité absent de la base" "fait cité absent" 's/`hook-exec-form`/`hook-forme-inventee`/'
mutate "fait à vérifier cité comme acquis" "reste à vérifier" 's/ \(à vérifier[^)]*\)//'
mutate "sorte de composant oubliée" "outputStyles" 's/`outputStyles`/styles/'
mutate "numérotation rompue" "numérotées" 's/^### M5\./### M55./'
mutate "règle nommée par un contrôle, retirée" "nommée par un contrôle" 's/^### M21\. /### M210. /'
rm -f "$TMP/MODELE.md"
has "modèle absent relevé" "$(model_errors "$TMP/MODELE.md")" "absent"
finish
