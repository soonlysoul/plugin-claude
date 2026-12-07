#!/usr/bin/env bash
# The accord hook: only Soon's « Oui », without a note, to « Approuver le plan ? » is written
# into PLAN.md — by the hook, from the tool's response, never from what Claude sent.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="hook accord"
HOOK="$SCRIPTS/accord.sh"
Q="Approuver le plan ?"
isolate

# fresh: a managed plugin with a complete cadrage and a plan awaiting approval, under $TMP/<name>.
fresh() {
  d=$TMP/$1; rm -rf "$d"; mkdir -p "$d"
  forge memory-init "$d" créer plugin-essai >/dev/null
  forge cadrage-assume "$d" besoin=b nom=plugin-essai composants=c "critères de succès=k" \
    "phrases déclencheuses=p" "phrases proches à ne pas déclencher=q" >/dev/null
  forge plan-add "$d" Charpente but fichiers test vérif "feat: charpente" >/dev/null
  plan=$d/docs/memoire/PLAN.md
}
# answer <cwd> <tool_response json> [tool_input extra json]: the PostToolUse input.
answer() {
  jq -nc --arg d "$1" --arg q "$Q" --argjson r "$2" --argjson x "${3:-{\}}" \
    '{session_id: "t", cwd: $d, hook_event_name: "PostToolUse", tool_name: "AskUserQuestion",
      tool_input: ({questions: [{question: $q, header: "Accord", multiSelect: false,
        options: [{label: "Non", description: "corriger"}, {label: "Oui", description: "travailler"}]}]} + $x),
      tool_response: $r}'
}
oui=$(jq -nc --arg q "$Q" '{answers: {($q): "Oui"}}')
written() { grep -cE '^- accord : « Oui » — [0-9T:Z-]+ — cadrage [0-9a-f]{40}$' "$plan"; }

fresh a
run_hook "$HOOK" "$(answer "$d" "$oui")"
expect_status "« Oui » : le hook sort 0" 0
same "« Oui » sans note : l'accord est inscrit" "$(written)" "1"
has "l'accord porte l'empreinte du cadrage" "$(cat "$plan")" "cadrage $(git hash-object "$d/docs/memoire/CADRAGE.md")"
lacks "« en attente » a laissé la place" "$(cat "$plan")" "- en attente"
has "Claude est informé de l'accord" "$HOOK_STDOUT" "additionalContext"
ok "l'accord inscrit est valide pour forge.sh" forge accord "$d"
ok "la mémoire reste en forme" forge memory-check "$d"

fresh b
run_hook "$HOOK" "$(answer "$d" "$(jq -nc --arg q "$Q" '{answers: {($q): "Non"}}')")"
same "« Non » : rien n'est inscrit" "$(written)" "0"
expect_status "« Non » : sortie 0" 0
run_hook "$HOOK" "$(answer "$d" "$(jq -nc --arg q "$Q" '{answers: {($q): "Oui"}, annotations: {($q): {notes: "mais sans l’étape 3"}}}')")"
same "« Oui » avec une note : rien n'est inscrit" "$(written)" "0"
has "la note est renvoyée à Claude" "$HOOK_STDOUT" "note"
run_hook "$HOOK" "$(answer "$d" "$(jq -nc --arg q "$Q" '{answers: {($q): "Oui, mais plus tard"}}')")"
same "un texte libre n'est pas un « Oui »" "$(written)" "0"
run_hook "$HOOK" "$(answer "$d" '{}' "$(jq -nc --arg q "$Q" '{answers: {($q): "Oui"}}')")"
same "une réponse pré-remplie par Claude dans l'entrée ne compte pas" "$(written)" "0"
run_hook "$HOOK" "$(answer "$d" "$(jq -nc '{answers: {"Quel nom ?": "Oui"}}')")"
same "un « Oui » à une autre question ne compte pas" "$(written)" "0"
run_hook "$HOOK" "$(jq -nc --arg d "$d" '{cwd: $d, tool_name: "AskUserQuestion", tool_input: {questions: [{question: "Quel nom ?"}]}, tool_response: {answers: {"Quel nom ?": "Oui"}}}')"
expect_silent_allow "autre question : silence"
same "autre question : rien n'est inscrit" "$(written)" "0"
before=$(cat "$plan")
run_hook "$HOOK" '{"tool_name": "AskUserQuestion", "tool_response": "Approuver le plan'
expect_status "entrée illisible : fail-open, sortie 0" 0
run_hook "$HOOK" ''
expect_silent_allow "entrée vide : silence"
same "entrée illisible : PLAN.md intact" "$(cat "$plan")" "$before"

# The response as the text Claude reads.
fresh c
run_hook "$HOOK" "$(answer "$d" "$(jq -nc --arg q "$Q" '"Your questions have been answered: \"" + $q + "\"=\"Oui\" user notes: sans l’étape 3"')")"
same "réponse en texte avec une note : rien n'est inscrit" "$(written)" "0"
run_hook "$HOOK" "$(answer "$d" "$(jq -nc --arg q "$Q" '"Your questions have been answered: \"" + $q + "\"=\"Oui\". You can now continue with these answers in mind."')")"
same "réponse en texte, « Oui » seul : l'accord est inscrit" "$(written)" "1"

# Outside a managed repository: nothing, unless the question names the plan.
fresh e
run_hook "$HOOK" "$(answer "$TMP" "$oui")"
expect_silent_allow "hors d'un dépôt géré : silence"
same "hors d'un dépôt géré : rien n'est inscrit" "$(written)" "0"
named=$(jq -nc --arg q "$Q" --arg p "$plan" '{questions: [{question: $q, options: [{label: "Non", description: "corriger"}, {label: "Oui", description: ("Plan : " + $p)}]}]}')
run_hook "$HOOK" "$(answer "$TMP" "$oui" "$named")"
same "le plan nommé dans la question est celui qui reçoit l'accord" "$(written)" "1"

# A new approval after the cadrage changed replaces the stale one.
forge cadrage-set "$d" "langue du plugin" dit anglais >/dev/null
ko "cadrage changé : accord périmé" forge accord "$d"
run_hook "$HOOK" "$(answer "$d" "$oui")"
same "nouvel accord : une seule ligne d'accord" "$(written)" "1"
ok "nouvel accord valide" forge accord "$d"
finish
