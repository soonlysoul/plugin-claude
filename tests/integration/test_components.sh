#!/usr/bin/env bash
# forge.sh add: every kind of component the platform accepts, each with its test seen red first,
# in a scaffolded throwaway plugin that then passes the model's check, the strict validation and
# its own suite.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/components-form.sh"
SUITE="composants d'un plugin généré"
isolate
d=$TMP/plugin-essai
forge scaffold "$d" plugin-essai "Relit les migrations SQL." >/dev/null 2>&1
sed -i -E 's/^(À compléter).*/Demande « relis cette migration ».\n/' "$d/README.md" 2>/dev/null
forge plan-add "$d" "Skill review" "relire une migration" "skills/review/SKILL.md" "tests/static/test_skill_review.sh" "bash tests/run-all.sh" "feat: skill review" >/dev/null 2>&1
forge plan-add "$d" "Hook garde-sql" "refuser DROP TABLE" "hooks/scripts/garde-sql.sh" "tests/hooks/test_garde_sql.sh" "bash tests/run-all.sh" "feat: hook garde-sql" >/dev/null 2>&1
journal=$d/docs/memoire/JOURNAL.md
present() { local f; for f in "${@:2}"; do [[ -s $d/$f ]] && pass "$1 : $f écrit" || fail "$1 : $f écrit"; done; }
tree() { (cd "$d" && find . -type f -exec sha256sum {} + | sort | sha256sum); }

ok "kinds donne la table des sortes" forge kinds
kinds=$OUT
for kind in skill command agent hook script bin mcp mcp-server lsp output-style theme monitor workflow channel option dependency mod eval; do
  has "kinds nomme $kind" "$kinds" "$kind"
done

# A refusal writes nothing.
before=$(tree)
ko "refus hors d'un plugin" forge add "$TMP" skill review --description "x"
ko "refus d'une sorte inconnue" forge add "$d" gadget truc
ko "refus d'un nom hors kebab-case" forge add "$d" agent Lecteur_SQL --description "Reads." --tools "Read"
ko "refus d'un skill dont la description ne cite pas sa phrase" forge add "$d" skill review \
  --description "Review a SQL migration. Not for writing one." --phrase "relis cette migration" --near "écris une migration"
has "le refus nomme la phrase absente" "$OUT" "ne cite pas"
ko "refus d'un skill sans frontière" forge add "$d" skill review \
  --description 'Review a SQL migration when Soon says "relis cette migration".' --phrase "relis cette migration" --near "écris une migration"
has "le refus nomme la frontière" "$OUT" "frontière"
ko "refus d'un skill sans phrase proche à écarter" forge add "$d" skill review \
  --description 'Review a SQL migration when Soon says "relis cette migration". Not for writing a migration.' --phrase "relis cette migration"
ko "refus d'un thème parti d'un thème intégré inconnu" forge add "$d" theme nuit --base sombre
ko "refus d'un hook sans exemple à attraper" forge add "$d" hook garde-sql --event PreToolUse --matcher Bash --pass '{"command": "ls"}'
ko "refus d'un exemple qui n'est pas du JSON" forge add "$d" hook garde-sql --event PreToolUse --matcher Bash --catch 'DROP' --pass '{"command": "ls"}'
ko "refus d'un événement inconnu" forge add "$d" hook garde-sql --event AvantTout --catch '{"command": "x"}' --pass '{"command": "ls"}'
ko "refus d'une option inconnue" forge add "$d" script outil --couleur rouge
same "un refus n'écrit rien" "$(tree)" "$before"

# skill — with --step, the red run then the green one go to the journal.
ok "add skill" forge add "$d" skill review --step 1 \
  --description 'Review a SQL migration when Soon says "relis cette migration". Not for writing a migration.' \
  --phrase "relis cette migration" --near "écris une migration"
has "add annonce le coût du skill" "$OUT" "coût"
if command -v claude >/dev/null 2>&1; then has "ce coût est celui que mesure claude plugin details" "$OUT" "mesuré"
else skip "coût mesuré du skill" "claude introuvable"; fi
present skill skills/review/SKILL.md tests/triggers/review.txt tests/static/test_skill_review.sh
same "phrases de déclenchement écrites" "$(cat "$d/tests/triggers/review.txt")" $'+ relis cette migration\n- écris une migration'
has "le corps commence par les règles clés" "$(awk 'f < 2 && $0 == "---" { f++; next } f == 2 && /^#/ { print; exit }' "$d/skills/review/SKILL.md")" "## Key rules"
steps=$(awk -F ' [|] ' '$2 == 1 { printf "%s ", ($4 == 0 ? "vert" : "rouge") }' "$journal")
same "journal de l'étape 1 : rouge puis vert" "$steps" "rouge vert "
ok "step done accepte l'étape : test vu rouge puis vert" forge step "$d" done 1
ok "le test généré du skill est vert" bash "$d/tests/static/test_skill_review.sh"
ko "refus d'un doublon" forge add "$d" skill review --description 'Says "relis cette migration". Not for x.' --phrase "relis cette migration"
ok "add skill, la casse de la phrase ne compte pas" forge add "$d" skill schema \
  --description 'Explain a schema when Soon says "Explique ce schéma". Not for changing it.' --phrase "explique ce schéma" --near "change ce schéma"
ok "son test généré est vert" bash "$d/tests/static/test_skill_schema.sh"
ok "add skill manuel" forge add "$d" skill publier --manual --description "Publish the report. Not for drafting it."
has "skill manuel hors invocation par le modèle" "$(cat "$d/skills/publier/SKILL.md")" "disable-model-invocation: true"

ok "add command" forge add "$d" command resume --description "Summarise the last migration."
present command commands/resume.md tests/static/test_command_resume.sh
ok "add agent" forge add "$d" agent lecteur --description "Reads one migration and reports its risks. Use for a bounded review." --tools "Read, Grep"
present agent agents/lecteur.md tests/static/test_agent_lecteur.sh
has "outils explicites" "$(cat "$d/agents/lecteur.md")" "tools: Read, Grep"

# hook with a script: its test stays red until the logic is written.
ok "add hook" forge add "$d" hook garde-sql --step 2 --event PreToolUse --matcher Bash --mode closed \
  --catch '{"command": "psql -c \"DROP TABLE users\""}' --pass '{"command": "psql -c \"SELECT 1\""}'
has "add dit le rouge attendu" "$OUT" "rouge attendu"
present hook hooks/hooks.json hooks/scripts/garde-sql.sh tests/hooks/test_garde_sql.sh
ok "entrée du hook en forme exec, fail-closed" jq -e '.hooks.PreToolUse[0] | .matcher == "Bash" and (.hooks[0]
  | .type == "command" and .command == "bash" and .args == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/garde-sql.sh"]
    and .timeout == 10 and .onFailure == "block")' "$d/hooks/hooks.json"
has "le script dit fail-closed" "$(cat "$d/hooks/scripts/garde-sql.sh")" "# Fail-closed"
ko "le test du hook reste rouge tant que la logique manque" bash "$d/tests/hooks/test_garde_sql.sh"
has "c'est l'exemple à attraper qui échoue" "$OUT" "ÉCHEC  à attraper"
lacks "l'exemple à laisser passer est déjà vert" "$OUT" "ÉCHEC  à laisser passer"
ko "step done refuse : le hook n'a pas encore été vu vert" forge step "$d" done 2
cat >"$d/hooks/scripts/garde-sql.sh" <<'EOF'
#!/usr/bin/env bash
# PreToolUse hook garde-sql, matcher Bash.
# Fail-closed: a crash blocks the call.
IFS= read -r -d '' input
[[ $input == *'DROP TABLE'* ]] || exit 0
echo "DROP TABLE refusé : une migration destructive se relit d'abord." >&2
exit 2
EOF
ok "le test du hook passe une fois la logique écrite" forge run "$d" 2 -- bash tests/hooks/test_garde_sql.sh
ok "step done accepte alors l'étape" forge step "$d" done 2
ok "add hook, second script" forge add "$d" hook note-ecriture --event PostToolUse --matcher "Write|Edit" --mode open \
  --catch '{"file_path": "/work/proj/schema.sql"}' --pass '{"file_path": "/work/proj/README.md"}'
ok "la seconde entrée s'ajoute sans écraser la première" jq -e '(.hooks.PreToolUse | length == 1) and (.hooks.PostToolUse[0].hooks[0].onFailure == "continue")' "$d/hooks/hooks.json"
printf '#!/usr/bin/env bash\n# PostToolUse hook note-ecriture.\n# Fail-open: a crash never blocks.\nIFS= read -r -d "" input\n[[ $input == *.sql* ]] || exit 0\necho "Un fichier SQL a changé : relis la migration." >&2\nexit 2\n' >"$d/hooks/scripts/note-ecriture.sh"

# hooks of the other types: an entry in hooks.json, no script.
ok "add hook http" forge add "$d" hook alerte --type http --event PostToolUse --matcher Write --url https://hooks.example.com/ecriture
ok "add hook prompt" forge add "$d" hook fini --type prompt --event Stop --prompt 'Is the review complete? $ARGUMENTS'
has "le coût d'un hook prompt est annoncé" "$OUT" "tokens"
ok "add hook agent" forge add "$d" hook verif --type agent --event SubagentStop --prompt 'Check the report names every risk. $ARGUMENTS'
ko "refus d'un hook http sans url" forge add "$d" hook alerte2 --type http --event PostToolUse
# A test that already passes proves nothing: a second hook identical to the first is refused, nothing written.
before=$(tree)
ko "refus quand le test passe avant le composant" forge add "$d" hook alerte-bis --type http --event PostToolUse --matcher Write --url https://hooks.example.com/ecriture
has "le refus dit que le test ne prouve rien" "$OUT" "ne prouve rien"
same "ce refus n'écrit rien" "$(tree)" "$before"
# hook with a script on an event that carries no tool call: no matcher, the example at the top level of the input.
ok "add hook, événement sans outil ni matcher" forge add "$d" hook fin-session --event Stop \
  --catch '{"stop_hook_active": false}' --pass '{"stop_hook_active": true}'
ok "entrée sans matcher, fail-open hors PreToolUse" jq -e '[.hooks.Stop[] | select(.hooks[0].type == "command")]
  | length == 1 and (.[0] | has("matcher") | not) and .[0].hooks[0].onFailure == "continue"' "$d/hooks/hooks.json"
printf '#!/usr/bin/env bash\n# Stop hook fin-session.\n# Fail-open: a crash never blocks.\nIFS= read -r -d "" input\n[[ $input == *stop_hook_active\\":false* ]] || exit 0\necho "Relis la migration avant de finir." >&2\nexit 2\n' >"$d/hooks/scripts/fin-session.sh"
ok "son test passe une fois la logique écrite : l'exemple entre dans l'entrée Stop" bash "$d/tests/hooks/test_fin_session.sh"
present "hooks d'un autre type" tests/static/test_hook_alerte.sh tests/static/test_hook_fini.sh tests/static/test_hook_verif.sh
ok "entrées http, prompt et agent écrites" jq -e '[.hooks[][] | .hooks[] | .type] | (index("http") and index("prompt") and index("agent")) != null' "$d/hooks/hooks.json"

ok "add script" forge add "$d" script rapport --description "Prints the review report."
present script scripts/rapport.sh tests/integration/test_script_rapport.sh
ok "add mcp-server" forge add "$d" mcp-server migrations --description "Lists the migrations."
present mcp-server servers/migrations.sh tests/integration/test_server_migrations.sh .mcp.json
ok "serveur écrit déclaré par CLAUDE_PLUGIN_ROOT" jq -e '.mcpServers.migrations | .command == "bash" and .args == ["${CLAUDE_PLUGIN_ROOT}/servers/migrations.sh"]' "$d/.mcp.json"
answers=$(printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"t","version":"0"}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
  '{"jsonrpc":"2.0","id":3,"method":"inconnue"}' | bash "$d/servers/migrations.sh" 2>/dev/null)
same "le serveur répond aux requêtes, pas à la notification" "$(grep -c . <<<"$answers")" "3"
ok "initialize, tools/list, méthode inconnue → -32601" jq -es '(.[0].result.capabilities.tools != null) and (.[1].result.tools | length > 0) and (.[2].error.code == -32601)' <<<"$answers"
ok "add hook mcp_tool" forge add "$d" hook journalise --type mcp_tool --event PostToolUse --matcher Write --server migrations --tool ping
ok "le serveur du plugin est nommé par son nom complet" jq -e '[.hooks.PostToolUse[].hooks[] | select(.type == "mcp_tool")][0] | .server == "plugin:plugin-essai:migrations" and .tool == "ping"' "$d/hooks/hooks.json"
ok "add mcp, serveur local" forge add "$d" mcp base --command npx --arg -y --arg @example/mcp-base
ok "add mcp, serveur distant" forge add "$d" mcp suivi --url https://mcp.example.com/mcp
ok "serveurs déclarés" jq -e '.mcpServers | (.base.command == "npx") and (.base.args == ["-y", "@example/mcp-base"]) and (.suivi.type == "http") and (.suivi.url == "https://mcp.example.com/mcp")' "$d/.mcp.json"
ko "refus d'un serveur MCP sans command ni url" forge add "$d" mcp vide

ok "add lsp" forge add "$d" lsp sqls --command sqls --ext .sql=sql
ok "serveur LSP en forme" jq -e '.sqls | .command == "sqls" and .extensionToLanguage == {".sql": "sql"}' "$d/.lsp.json"
ko "refus d'une extension sans point" forge add "$d" lsp autre --command x --ext sql=sql
ok "add output-style" forge add "$d" output-style bref --description "Short answers, risks first."
present output-style output-styles/bref.md
ok "add theme" forge add "$d" theme nuit --base dark
ok "thème en forme" jq -e '.name == "nuit" and .base == "dark" and (.overrides | type == "object")' "$d/themes/nuit.json"
ok "add monitor" forge add "$d" monitor erreurs --command 'tail -F ./logs/migrations.log' --description "Migration errors"
ok "moniteur en forme" jq -e '.[0] == {name: "erreurs", command: "tail -F ./logs/migrations.log", description: "Migration errors"}' "$d/monitors/monitors.json"
ok "add monitor, second" forge add "$d" monitor suivi --command 'echo ok' --description "Review progress" --when on-skill-invoke:review
same "deux moniteurs" "$(jq 'length' "$d/monitors/monitors.json")" "2"
ok "add workflow" forge add "$d" workflow audit --description "Audit every migration for destructive statements"
has "le workflow commence par meta" "$(grep -v '^//' "$d/workflows/audit.js" | grep -m 1 .)" "export const meta = {"
ok "add channel" forge add "$d" channel migrations
ok "channel lié au serveur du plugin" jq -e '.channels == [{server: "migrations"}]' "$d/.claude-plugin/plugin.json"
ko "refus d'un channel sans serveur MCP du plugin" forge add "$d" channel absent
ok "add option" forge add "$d" option base_url --title "URL de la base" --description "Adresse de la base à relire"
ok "add option sensible" forge add "$d" option jeton --title "Jeton" --description "Jeton d'accès" --sensitive
ok "options en forme" jq -e '.userConfig | (.base_url == {type: "string", title: "URL de la base", description: "Adresse de la base à relire"}) and (.jeton.sensitive == true)' "$d/.claude-plugin/plugin.json"
ko "refus d'une clé d'option hors identifiant" forge add "$d" option base-url --title T --description D
ok "add dependency" forge add "$d" dependency plugin-autre --marketplace soon
ok "dépendance déclarée" jq -e '.dependencies == ["plugin-autre@soon"]' "$d/.claude-plugin/plugin.json"
ok "add mod" forge add "$d" mod compteur
present mod hooks/compteur.js
ok "module de hooks listé, les hooks gardés" jq -e '.modules == ["./compteur.js"] and (.hooks.PreToolUse | length == 1)' "$d/hooks/hooks.json"
ko "refus d'un second module : un seul par plugin" forge add "$d" mod autre
ok "add eval" forge add "$d" eval relit-migration --skill review --prompt "Relis cette migration : ALTER TABLE users DROP COLUMN email;"
has "le coût d'une éval est annoncé" "$OUT" "bras"
present eval evals/relit-migration/prompt.md evals/relit-migration/graders/criteria.md evals/relit-migration/graders/skill-fired.md
[[ ! -e $d/evals/results ]] && pass "aucune éval n'est lancée" || fail "aucune éval n'est lancée"
same "le manifeste garde ses champs du modèle" "$(jq -r '[.name, .version, .author.name, .license] | join(" ")' "$d/.claude-plugin/plugin.json")" "plugin-essai 0.1.0 Soon MIT"
[[ ! -d $d/.git ]] && pass "add ne crée pas de dépôt et ne commite rien" || fail "add ne crée pas de dépôt et ne commite rien"

# The whole plugin: no gap, strict validation, every kind seen by the validator, its own suite.
ok "tous les composants : aucun écart au modèle" forge check "$d"
same "components_form_errors : rien" "$(components_form_errors "$d")" ""
if command -v claude >/dev/null 2>&1; then
  ok "validation stricte du plugin complet" claude plugin validate "$d" --strict
  provides=$(claude plugin validate "$d" --json 2>/dev/null | jq -r '.provides | to_entries[] | select(.value | length > 0) | .key' | tr '\n' ' ')
  for key in modules hooks mcpServers lspServers monitors skills commands agents outputStyles themes workflows; do
    has "le validateur déclare $key" " $provides" " $key "
  done
  OUT=$(bash "$d/tests/run-all.sh" 2>&1); rc=$?
  same "la suite du plugin complet sort 0" "$rc" "0"
  has "verdict de la suite" "$(tail -n 1 <<<"$OUT")" "suite verte"
else
  skip "validation stricte, provides et suite du plugin complet" "claude introuvable"
fi

# bin/ — accepted by Claude Code, refused by claude.ai: the strict validation fails, so the model
# refuses it. add says why and writes nothing; check names a bin/ that is already there.
b=$TMP/avec-bin/plugin-essai
mkdir -p "$TMP/avec-bin"; cp -r "$d" "$b"
before=$(cd "$b" && find . -type f -exec sha256sum {} + | sort | sha256sum)
ko "add bin est refusé" forge add "$b" bin relis --description "Runs the review from the shell."
has "le refus nomme la validation stricte" "$OUT" "validation stricte"
has "le refus renvoie à un script" "$OUT" "add $b script relis"
same "le refus n'écrit rien" "$(cd "$b" && find . -type f -exec sha256sum {} + | sort | sha256sum)" "$before"
mkdir -p "$b/bin"; printf '#!/usr/bin/env bash\necho relis\n' >"$b/bin/relis"; chmod +x "$b/bin/relis"
ko "un bin/ déjà là est un écart au modèle" forge check "$b"
has "l'écart nomme bin/" "$OUT" "[composants] bin/"
if command -v claude >/dev/null 2>&1; then
  same "fait de plateforme : le validateur déclare bin" "$(claude plugin validate "$b" --json 2>/dev/null | jq -r '.provides.bin | length')" "1"
  ko "fait de plateforme : bin/ fait échouer la validation stricte" claude plugin validate "$b" --strict
  has "l'avertissement nomme bin/" "$OUT" "bin/"
else
  skip "bin/ et la validation stricte" "claude introuvable"
fi
rm -rf "$b/bin"

# The form check sees a falsified copy of each kind.
broken() { # <label> <expected words> <shell snippet run in a fresh copy>
  local copy=$TMP/copie/plugin-essai errors
  rm -rf "$TMP/copie"; mkdir -p "$TMP/copie"; cp -r "$b" "$copy"
  (cd "$copy" && eval "$3") >/dev/null 2>&1
  errors=$(components_form_errors "$copy")
  if [[ $errors == *"[composants]"* && $errors == *"$2"* ]]; then pass "forme refusée : $1"
  else fail "forme refusée : $1" "attendu [composants] et « $2 », obtenu : ${errors:0:300}"; fi
}
edit() { jq "$2" "$1" >"$1.tmp" && mv "$1.tmp" "$1"; }
export -f edit
broken "hook http sans url" "hooks/hooks.json" "edit hooks/hooks.json '(.hooks[][] | .hooks[] | select(.type == \"http\")) |= del(.url)'"
broken "hook prompt sans prompt" "hooks/hooks.json" "edit hooks/hooks.json '(.hooks[][] | .hooks[] | select(.type == \"prompt\")) |= del(.prompt)'"
broken "hook mcp_tool sans outil" "hooks/hooks.json" "edit hooks/hooks.json '(.hooks[][] | .hooks[] | select(.type == \"mcp_tool\")) |= del(.tool)'"
broken "hook de type inconnu" "hooks/hooks.json" "edit hooks/hooks.json '.hooks.Stop[0].hooks[0].type = \"shell\"'"
broken "module de hooks sans register" "hooks/compteur.js" "echo 'export const x = 1' > hooks/compteur.js"
broken "deux modules de hooks" "modules" "cp hooks/compteur.js hooks/autre.js; edit hooks/hooks.json '.modules += [\"./autre.js\"]'"
broken ".lsp.json illisible" ".lsp.json" "echo '{' > .lsp.json"
broken "serveur LSP sans extension" ".lsp.json" "edit .lsp.json 'del(.sqls.extensionToLanguage)'"
broken "serveur LSP, champ inconnu" ".lsp.json" "edit .lsp.json '.sqls.couleur = 1'"
broken "style de sortie sans en-tête" "output-styles/bref.md" "echo 'Answer briefly.' > output-styles/bref.md"
broken "thème sans base" "themes/nuit.json" "edit themes/nuit.json 'del(.base)'"
broken "thème illisible" "themes/nuit.json" "echo '{' > themes/nuit.json"
broken "moniteur sans description" "monitors/monitors.json" "edit monitors/monitors.json 'del(.[0].description)'"
broken "moniteur lié à un skill absent" "monitors/monitors.json" "edit monitors/monitors.json '.[1].when = \"on-skill-invoke:absent\"'"
broken "moniteur qui lit une option" "monitors/monitors.json" "edit monitors/monitors.json '.[0].command = \"curl \${user_config.base_url}\"'"
broken "moniteurs illisibles" "monitors/monitors.json" "echo '[' > monitors/monitors.json"
broken "workflow sans meta en tête" "workflows/audit.js" "echo 'return 1' > workflows/audit.js"
broken "workflow sans description" "workflows/audit.js" "sed -i '/description:/d' workflows/audit.js"
broken "channel lié à un serveur absent" "channels" "edit .claude-plugin/plugin.json '.channels[0].server = \"absent\"'"
broken "option sans titre" "userConfig" "edit .claude-plugin/plugin.json 'del(.userConfig.jeton.title)'"
broken "option de type inconnu" "userConfig" "edit .claude-plugin/plugin.json '.userConfig.jeton.type = \"texte\"'"
broken "dépendance hors forme" "dependencies" "edit .claude-plugin/plugin.json '.dependencies += [3]'"
broken "cas d'éval sans grader" "evals/relit-migration" "rm -rf evals/relit-migration/graders"
broken "grader de type inconnu" "evals/relit-migration/graders/criteria.md" "sed -i 's/^type: llm/type: humeur/' evals/relit-migration/graders/criteria.md"
broken "cas d'éval, clé inconnue dans prompt.md" "evals/relit-migration/prompt.md" "sed -i 's/^max_turns: 10/tours: 10/' evals/relit-migration/prompt.md"
broken "hook mcp_tool, serveur du plugin nommé nu" "hooks/hooks.json" "edit hooks/hooks.json '(.hooks[][] | .hooks[] | select(.type == \"mcp_tool\")).server = \"migrations\"'"
broken "cas d'éval sans prompt" "evals/relit-migration" "printf -- '---\\nmax_turns: 10\\n---\\n' > evals/relit-migration/prompt.md"
broken "dossier bin/" "bin/" "mkdir bin; echo x > bin/relis"
finish
