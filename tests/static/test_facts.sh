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

# The facts of the context: sessions, compaction, the fill of the context, claude -p, subagents.
# A fact is verified when the documentation and a probe both confirm it; a fact no free probe can
# prove stays to-verify and says its fallback.
while read -r id kind status; do
  same "fait du contexte $id : sonde $kind, $status" \
    "$(jq -r --arg id "$id" '.[] | select(.id == $id) | "\(.probe.command // "aucune") \(.status)"' "$BASE")" "$kind $status"
done <<'FACTS'
hook-sessionstart-sources print-offline verified
hook-sessionstart-input init-only verified
hook-sessionstart-context print-offline verified
hook-sessionstart-initial-user-message print-offline verified
hook-sessionstart-types print-offline verified
hook-additional-context-cap print-offline verified
hook-sessionstart-exit-2-proceeds print-offline verified
hook-session-events-accepted validate-json verified
hook-env-session-id init-only verified
hook-env-project-dir init-only verified
context-fill-no-hook-measure init-only verified
cli-init-only init-only verified
cli-print-flags help verified
cli-print-json-result print-offline verified
cli-print-continue-fork print-offline verified
cli-print-starts-manual print-offline verified
cli-print-caps print-offline to-verify
validator-skips-sessionstart-hook-type validate to-verify
hook-sessionstart-clear-compact aucune to-verify
hook-precompact aucune to-verify
hook-postcompact-input aucune to-verify
hook-subagentstart-context aucune to-verify
context-fill-exceptions aucune to-verify
context-transcript-format-internal aucune to-verify
context-clear-compact-not-scriptable aucune to-verify
cli-print-denies-unapproved aucune to-verify
agent-fresh-context aucune to-verify
agent-shares-session-id aucune to-verify
data-path-variables-not-in-bash-tool aucune to-verify
skill-project-dir-substitution aucune to-verify
FACTS
ok "un fait à vérifier que la documentation dit porte son secours" jq -e '
  [.[] | select(.status == "to-verify" and (.source | startswith("https://code.claude.com/docs/en/")))]
  | length >= 10 and all(.[]; .statement | contains("Fallback:"))' "$BASE"
# The facts of the change of session (M8, M25, M26): the wake-up of a fresh session, the Stop hook
# that gives way, the launcher. What a free probe proves is verified — the validator knows
# `asyncRewake`, the platform enforces its timeout and runs it at each SessionStart, a hook process
# carries CLAUDECODE. What takes a model turn, a /clear, an interactive session or a signal stays
# to-verify, with its fallback — a probe may still show the part of it that is free. What was only
# seen is not sourced to the documentation: it says where it was seen — on this machine —, and
# names no other plugin. A real session dates what it sees; the statuses stay what a free probe allows.
SWITCH=""
while read -r id kind status; do
  SWITCH+="${SWITCH:+ }$id"
  same "fait du changement de session $id : sonde $kind, $status" \
    "$(jq -r --arg id "$id" '.[] | select(.id == $id) | "\(.probe.command // "aucune") \(.status)"' "$BASE")" "$kind $status"
done <<'FACTS'
hook-async-rewake-field validate-json verified
hook-async-rewake-timeout print-offline verified
hook-async-rewake-sessionstart print-offline verified
hook-env-claudecode init-only verified
hook-async-rewake-wakes print-offline to-verify
hook-env-entrypoint print-offline to-verify
hook-stop-input print-offline to-verify
hook-sessionend-reasons print-offline to-verify
hook-wake-text-facts-not-order aucune to-verify
hook-sessionstart-not-in-subagent aucune to-verify
context-bash-tool-session-env aucune to-verify
context-clear-starts-new-session aucune to-verify
cli-sigterm-ends-session aucune to-verify
FACTS
ids=$(jq -Rc 'split(" ")' <<<"$SWITCH")
ok "chaque fait à vérifier du changement de session porte son secours, documenté ou non" jq -e --argjson ids "$ids" '
  [.[] | select(.id as $id | $ids | index($id)) | select(.status == "to-verify")]
  | length == 9 and all(.[]; .statement | contains("Fallback:"))' "$BASE"
ok "un fait acquis du changement de session a sa source dans la documentation et sa sonde" jq -e --argjson ids "$ids" '
  [.[] | select(.id as $id | $ids | index($id)) | select(.status == "verified")]
  | length == 4 and all(.[]; (.source | startswith("https://code.claude.com/docs/en/")) and has("probe"))' "$BASE"
SEEN="hook-wake-text-facts-not-order hook-sessionstart-not-in-subagent cli-sigterm-ends-session"
seen=$(jq -Rc 'split(" ")' <<<"$SEEN")
ok "un fait seulement vu n'a pas la documentation pour source, et dit où il a été vu" jq -e --argjson ids "$seen" '
  [.[] | select(.id as $id | $ids | index($id))]
  | length == 3 and all(.[]; (.source | startswith("https://") | not) and (.source | contains("on this machine"))
      and (.statement | contains("Seen on this machine")))' "$BASE"
ok "la variable d'entrée, non documentée : sa sonde pour source, la valeur interactive dite vue" jq -e '
  .[] | select(.id == "hook-env-entrypoint")
  | (.source | startswith("probe, Claude Code ")) and (.statement | contains("seen on this machine"))' "$BASE"
same "aucun fait du changement de session ne nomme un autre plugin" \
  "$(jq -r --argjson ids "$ids" '.[] | select(.id as $id | $ids | index($id)) | select([.statement, .source] | any(test("plugin-(?!sonde|forge)[a-z]"))) | .id' "$BASE")" ""
# The fallbacks are what the tool does: the takeover, the relay's own mark, the launcher's SIGKILL.
has_fallback() { # <id> <needle>
  ok "le secours de $1 : « $2 »" jq -e --arg id "$1" --arg n "$2" '.[] | select(.id == $id) | .statement | split("Fallback:")[1] // "" | contains($n)' "$BASE"
}
has_fallback hook-async-rewake-wakes "forge.sh takeover"
has_fallback hook-wake-text-facts-not-order "resume point"
has_fallback hook-sessionstart-not-in-subagent "agent_id"
has_fallback hook-env-entrypoint "PLUGIN_FORGE_RELAY"
has_fallback hook-stop-input "background_tasks"
has_fallback hook-sessionend-reasons "nothing is wired on SessionEnd"
has_fallback context-bash-tool-session-env "lays no mark"
has_fallback context-clear-starts-new-session "on the disk"
has_fallback cli-sigterm-ends-session "SIGKILL"
has "… forge.sh takeover, une commande que l'outil connaît" "$(bash "$FORGE" help 2>&1)" "  takeover "
ok "… PLUGIN_FORGE_RELAY, que le relais pose sur ses sessions" grep -q 'PLUGIN_FORGE_RELAY=1 claude -p' "$PLUGIN_ROOT/scripts/lib/relay.sh"
ok "… SIGKILL, que le lanceur envoie après le délai" grep -q 'kill -s KILL' "$PLUGIN_ROOT/scripts/atelier.sh"
ok "… agent_id, devant lequel le hook à réveil se tait" grep -q '"agent_id"' "$PLUGIN_ROOT/hooks/scripts/wake.sh"
# The probes say what they prove. The validator: one hook that sets asyncRewake to true passes,
# one that sets it to a string is reported — the field is read, not skipped as an unknown key.
ok "la sonde de asyncRewake : un hook SessionStart à true, avec timeout et onFailure, un autre à une chaîne" jq -e '
  .[] | select(.id == "hook-async-rewake-field") | .probe.files["hooks/hooks.json"] | fromjson | [.hooks.SessionStart[].hooks[]]
  | any(.[]; .asyncRewake == true and (.timeout | type == "number") and .onFailure == "continue")
    and any(.[]; .asyncRewake | type == "string")' "$BASE"
same "… sortie 1, un seul avertissement, sur le second" \
  "$(jq -r '.[] | select(.id == "hook-async-rewake-field") | "\(.probe.expect.exit) \(.probe.expect.jq | contains("expected boolean") and contains("hooks.SessionStart.1.hooks.0"))"' "$BASE")" "1 true"
# The timeout: the same script, the same timeout, one hook async and one asyncRewake.
ok "la sonde du délai : même script, même timeout, un hook async et un hook asyncRewake" jq -e '
  .[] | select(.id == "hook-async-rewake-timeout") | .probe.files["hooks/hooks.json"] | fromjson | [.hooks.SessionStart[].hooks[]]
  | length == 2 and (map(.timeout) | unique | length) == 1 and (map(.args[0]) | unique | length) == 1
    and any(.[]; .async == true and (has("asyncRewake") | not)) and any(.[]; .asyncRewake == true and (has("async") | not))' "$BASE"
ok "la sonde du réveil : un hook SessionStart asyncRewake qui sort 2, et la session passe à son message" jq -e '
  .[] | select(.id == "hook-async-rewake-wakes")
  | (.probe.files["hooks/hooks.json"] | fromjson | any(.hooks.SessionStart[].hooks[]; .asyncRewake == true))
    and (.probe.expect.jq | contains("exit_code") and contains("UserPromptSubmit"))
    and (.statement | contains("Documentation only for the wake-up itself"))' "$BASE"
ok "la sonde de CLAUDECODE lit l'environnement d'un hook" jq -e '
  .[] | select(.id == "hook-env-claudecode") | (.probe.files | to_entries | any(.value | contains("env.CLAUDECODE")))
    and (.probe.expect.jq | contains("== \"1\""))' "$BASE"
ok "la sonde de l'entrée d'une session claude -p attend le préfixe sdk, que les hooks lisent" jq -e '
  .[] | select(.id == "hook-env-entrypoint") | .probe.expect.jq | contains("startswith(\"sdk\")")' "$BASE"
for hook in wake yield; do
  ok "… comme hooks/scripts/$hook.sh" grep -q 'CLAUDE_CODE_ENTRYPOINT:-} [!=]= sdk\*' "$PLUGIN_ROOT/hooks/scripts/$hook.sh"
done
ok "la sonde du hook Stop ne prouve que StopFailure, et l'énoncé le dit" jq -e '
  .[] | select(.id == "hook-stop-input")
  | (.probe.expect.jq | contains("StopFailure")) and (.statement | contains("Documentation only for the Stop input"))' "$BASE"
# What the documentation said of onFailure on a background hook is said by the fact that was
# there, completed — not by a second fact.
ok "hook-on-failure : sans effet sur un hook d'arrière-plan, async ou asyncRewake" jq -e '
  .[] | select(.id == "hook-on-failure") | .status == "verified" and (.statement | contains("`async` or `asyncRewake`"))' "$BASE"
same "… un seul fait le dit" "$(jq '[.[] | select(.statement | test("onFailure.*no effect|no effect.*onFailure"))] | length' "$BASE")" 1
# The facts of the catalogue soon (M27). What strict validation accepts or refuses in marketplace.json
# is probed for free; what a machine does when its copy of the marketplace picks up a change takes a
# real update, so it stays to-verify, and its fallback is the commands forge.sh market-commands prints.
while read -r id kind status; do
  same "fait du catalogue $id : sonde $kind, $status" \
    "$(jq -r --arg id "$id" '.[] | select(.id == $id) | "\(.probe.command // "aucune") \(.status)"' "$BASE")" "$kind $status"
done <<'FACTS'
marketplace-github-source validate verified
marketplace-version-in-plugin-json validate verified
marketplace-renames validate verified
marketplace-renames-chain-keys-first validate verified
marketplace-renames-entry-mapped-null validate verified
marketplace-force-remove-deleted validate-json verified
marketplace-force-remove-boolean validate verified
marketplace-force-remove-effect aucune to-verify
marketplace-renames-effect aucune to-verify
FACTS
same "la sonde de forceRemoveDeletedPlugins : sortie 0, sans erreur ni avertissement" \
  "$(jq -r '.[] | select(.id == "marketplace-force-remove-deleted") | "\(.probe.expect.exit) \(.probe.expect.jq)"' "$BASE")" \
  "0 .success == true and (.manifest.errors | length) == 0 and (.manifest.warnings | length) == 0"
ok "… sur un marketplace.json qui le pose à true" jq -e '.[] | select(.id == "marketplace-force-remove-deleted")
  | .probe.files[".claude-plugin/marketplace.json"] | fromjson | .forceRemoveDeletedPlugins == true' "$BASE"
same "la sonde de la chaîne de renames attend le cycle à travers une entrée" \
  "$(jq -r '.[] | select(.id == "marketplace-renames-chain-keys-first") | "\(.probe.expect.exit) \(.probe.expect.match)"' "$BASE")" \
  "1 chain does not resolve \\(cycle\\)"
ok "… et cette entrée est aussi une clé de renames" jq -e '.[] | select(.id == "marketplace-renames-chain-keys-first")
  | .probe.files[".claude-plugin/marketplace.json"] | fromjson | [.plugins[].name] as $n | any(.renames | keys[]; . as $k | $n | index($k))' "$BASE"
ok "l'effet sur les postes a pour secours forge.sh market-commands" jq -e '
  [.[] | select(.id == "marketplace-force-remove-effect" or .id == "marketplace-renames-effect")]
  | length == 2 and all(.[]; .statement | contains("Fallback:") and contains("forge.sh market-commands"))' "$BASE"
has "… une commande que l'outil connaît" "$(bash "$FORGE" help 2>&1)" "  market-commands "
OUT=$(bash "$FORGE" facts show cli-print-continue-fork 2>&1)
has "facts show dit les lancements d'une sonde print-offline" "$OUT" "claude -p"
has "facts show dit le filtre lu sur le rapport" "$OUT" "filtre jq"
OUT=$(bash "$FORGE" facts show cli-print-flags 2>&1)
has "facts show dit la sonde help" "$OUT" "claude --help"
lacks "facts show : une sonde help n'a pas de fichiers" "$OUT" "fichiers de la sonde"

# No probe can spend. The three kinds that launch claude outside the validator get the closed
# local address, the dummy key and the fresh HOME from the launcher alone: the base names none.
session='.probe.command == "init-only" or .probe.command == "print-offline" or .probe.command == "help"'
ok "aucune sonde de session ne nomme une variable ou une clé d'API" jq -e "
  [.[] | select($session)] | length >= 3 and all(.[]; [.probe | .. | strings] | all(test(\"ANTHROPIC_|sk-ant-\") | not))" "$BASE"
LIB="$PLUGIN_ROOT/scripts/lib/facts.sh"
same "le lanceur fixe l'adresse de l'API en un seul endroit" "$(grep -c 'ANTHROPIC_BASE_URL' "$LIB")" 1
launcher=$(grep -B 3 -A 3 'ANTHROPIC_BASE_URL' "$LIB")
has "le lanceur part d'un environnement vide" "$launcher" "env -i "
has "le lanceur fixe une adresse locale fermée" "$launcher" "ANTHROPIC_BASE_URL=http://127.0.0.1:9 "
has "le lanceur fixe une clé factice" "$launcher" "ANTHROPIC_API_KEY=sk-ant-none "
has "le lanceur fixe un HOME à lui" "$launcher" 'HOME="$home"'
lacks "aucune variable ne détourne l'adresse" "$launcher" 'ANTHROPIC_BASE_URL=$'
lacks "aucune variable ne détourne l'adresse (forme entre guillemets)" "$launcher" 'ANTHROPIC_BASE_URL="'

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

# The session probes: their own form, and nothing a fact could use to reach the API.
falsify "refuse une sonde de session sans filtre jq" "expect.jq" \
  '(first(.[] | select(.probe.command == "init-only")) | .probe.expect) |= del(.jq)'
falsify "refuse une sonde help sans filtre jq" "expect.jq" \
  '(first(.[] | select(.probe.command == "help")) | .probe.expect) |= del(.jq)'
falsify "refuse un filtre jq sur une sonde validate" "expect.jq" \
  '(first(.[] | select(.probe.command == "validate")) | .probe.expect.jq) = ".valid"'
falsify "refuse une sonde print-offline sans lancements" "probe.runs" \
  '(first(.[] | select(.probe.command == "print-offline")) | .probe) |= del(.runs)'
falsify "refuse une sonde print-offline aux lancements vides" "probe.runs" \
  '(first(.[] | select(.probe.command == "print-offline")) | .probe.runs) = []'
falsify "refuse des lancements hors print-offline" "probe.runs" \
  '(first(.[] | select(.probe.command == "init-only")) | .probe.runs) = [["sonde"]]'
falsify "refuse un lancement qui charge des réglages" "argument refusé « --settings »" \
  '(first(.[] | select(.probe.command == "print-offline")) | .probe.runs[0]) += ["--settings", "reglages"]'
falsify "refuse un lancement qui charge un autre plugin" "argument refusé « --plugin-dir »" \
  '(first(.[] | select(.probe.command == "print-offline")) | .probe.runs[0]) += ["--plugin-dir", "ailleurs"]'
falsify "refuse un lancement qui nomme une adresse" "argument refusé « https://api.anthropic.com »" \
  '(first(.[] | select(.probe.command == "print-offline")) | .probe.runs[0]) += ["https://api.anthropic.com"]'
falsify "refuse un lancement qui nomme un chemin" "argument refusé « ../ailleurs »" \
  '(first(.[] | select(.probe.command == "print-offline")) | .probe.runs[0]) += ["../ailleurs"]'
falsify "refuse une sonde de session qui nomme une variable d'API" "fixés par le lanceur" \
  '(first(.[] | select(.probe.command == "init-only")) | .probe.files["hooks/scripts/ailleurs.sh"]) = "export ANTHROPIC_BASE_URL=https://api.anthropic.com"'
falsify "refuse une sonde de session sans fichiers" "probe.files" \
  '(first(.[] | select(.probe.command == "print-offline")) | .probe) |= del(.files)'
falsify "refuse une sonde help avec des fichiers" "probe.files" \
  '(first(.[] | select(.probe.command == "help")) | .probe.files) = {"a.txt": "b"}'
falsify "refuse une cible sur une sonde de session" "probe.target" \
  '(first(.[] | select(.probe.command == "init-only")) | .probe.target) = "."'
falsify "refuse un fait à vérifier que la documentation dit, sans secours" "Fallback" \
  '(first(.[] | select(.id == "hook-sessionstart-clear-compact")) | .statement) = "SessionStart also fires after /clear."'
finish
