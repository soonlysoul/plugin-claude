#!/usr/bin/env bash
# Créer, end to end, the way a session that cannot ask does it (acceptance criterion a): inventory,
# cadrage on hypotheses, plan, scaffold, components test-first — then the plugin passes the model's
# check, the strict validation and its own suite. Nothing is committed, nothing leaves.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="créer un plugin de bout en bout, en mode hypothèses"
isolate
GUARD="$SCRIPTS/guard.sh"
d=$TMP/plugin-essai; m=$d/docs/memoire
mkdir -p "$PLUGIN_FORGE_MARKETPLACE/.claude-plugin"
jq -n '{name: "soon", owner: {name: "Soon"}, plugins: [{name: "plugin-plugin", source: {source: "github", repo: "soonlysoul/plugin-plugin"}},
  {name: "plugin-pris", source: {source: "github", repo: "soonlysoul/plugin-pris"}}]}' >"$PLUGIN_FORGE_MARKETPLACE/.claude-plugin/marketplace.json"
echo '[{"id": "plugin-autre@soon", "version": "1.0.0", "scope": "user", "enabled": true}]' >"$PLUGIN_FORGE_INSTALLED"
forge lessons add piège "un hook lent ralentit chaque session" --source "essai" >/dev/null

# Inventory: everything that can be read is read, nothing is asked.
ok "inventory d'un dossier à créer" forge inventory "$d"
inventory=$OUT
has "dossier à créer" "$inventory" "à créer"
has "aucune mémoire : rien à reprendre" "$inventory" "mémoire : aucune"
has "leçons comptées, par sorte" "$inventory" "pièges : 1"
has "noms pris dans la marketplace soon" "$inventory" "plugin-pris"
has "plugins installés" "$inventory" "plugin-autre@soon"
has "lanceur du poste : absent, et la commande qui le pose" "$inventory" "lanceur : absent — forge.sh atelier-install le pose"
[[ ! -e $PLUGIN_FORGE_HOME/atelier ]] && pass "inventory ne pose pas le lanceur" || fail "inventory ne pose pas le lanceur"
[[ ! -e $d ]] && pass "inventory n'écrit rien" || fail "inventory n'écrit rien"
ok "name-check : nom libre et en forme" forge name-check plugin-essai
ko "name-check : nom pris dans la marketplace" forge name-check plugin-pris
has "le refus nomme la marketplace" "$OUT" "marketplace"
ko "name-check : nom déjà installé" forge name-check plugin-autre
ko "name-check : nom qui se lit comme un plugin d'Anthropic" forge name-check plugin-claude
ko "name-check : nom hors forme" forge name-check Essai

# Cadrage: what the request says is written as said; the rest takes its recommended value, as a hypothesis.
mkdir -p "$d"
forge memory-init "$d" créer plugin-essai >/dev/null
forge cadrage-set "$d" besoin dit "relire les migrations SQL avant qu'elles tournent" >/dev/null
forge cadrage-set "$d" nom proposé plugin-essai >/dev/null
ok "cadrage-assume : les lignes restantes deviennent des hypothèses" forge cadrage-assume "$d" \
  "phrases déclencheuses=« relis cette migration »" "phrases proches à ne pas déclencher=« écris une migration »" \
  "critères de succès=un DROP TABLE est refusé ; la relecture cite chaque table touchée" \
  "composants=skill review ; hook garde-sql (PreToolUse, Bash)"
same "plus aucune ligne à demander" "$(forge cadrage-pending "$d" | head -n 1)" "0 ligne(s) à demander"
has "évals payantes : « Non » par défaut" "$(cat "$m/CADRAGE.md")" "- évals payantes : « Non » — [hypothèse]"
forge cadrage-set "$d" "hook garde-sql, à attraper" hypothèse 'psql -c "DROP TABLE users"' --section Composants >/dev/null
forge cadrage-set "$d" "hook garde-sql, à laisser passer" hypothèse 'psql -c "SELECT 1"' --section Composants >/dev/null

# Plan. No approval can be asked: the plan stays unapproved and the work is done on hypotheses.
forge state "$d" phase=plan >/dev/null
forge plan-add "$d" "Charpente" "un plugin chargeable" ".claude-plugin/plugin.json, tests/" "tests/static/test_manifest.sh" "bash tests/run-all.sh" "feat: charpente du plugin" >/dev/null
forge plan-add "$d" "Skill review" "relire une migration" "skills/review/SKILL.md" "tests/static/test_skill_review.sh" "bash tests/run-all.sh" "feat: skill review" >/dev/null
forge plan-add "$d" "Hook garde-sql" "refuser DROP TABLE" "hooks/scripts/garde-sql.sh" "tests/hooks/test_garde_sql.sh" "bash tests/run-all.sh" "feat: hook garde-sql" >/dev/null
forge plan-note "$d" hypothèse "session sans question : cadrage sur hypothèses, rien n'est commité ni poussé" >/dev/null
ko "sans question, l'accord reste en attente" forge accord "$d"
forge state "$d" phase=travail >/dev/null

# Work, test first. Step 1: the scaffold.
ko "étape 1, rouge : le test du manifeste avant la charpente" forge run "$d" 1 -- bash tests/static/test_manifest.sh
ok "scaffold garde la mémoire déjà écrite" forge scaffold "$d" plugin-essai "Relit les migrations SQL avant qu'elles tournent."
has "le cadrage est resté" "$(cat "$m/CADRAGE.md")" "- besoin : relire les migrations SQL"
ok "étape 1, vert" forge run "$d" 1 -- bash tests/static/test_manifest.sh
ok "étape 1 faite" forge step "$d" done 1
# Step 2: the skill.
ok "étape 2 : add skill, test vu rouge puis vert" forge add "$d" skill review --step 2 \
  --description 'Review a SQL migration before it runs, when Soon says "relis cette migration". Not for writing a migration.' \
  --phrase "relis cette migration" --near "écris une migration" --rule "Read the whole migration before judging it."
ok "étape 2 faite" forge step "$d" done 2
# Step 3: the hook. Its skeleton lets everything through; the logic is written, then the test is green.
ok "étape 3 : add hook, rouge attendu sur l'exemple à attraper" forge add "$d" hook garde-sql --step 3 --event PreToolUse --matcher Bash \
  --catch '{"command": "psql -c \"DROP TABLE users\""}' --pass '{"command": "psql -c \"SELECT 1\""}'
has "add dit où écrire la logique" "$OUT" "hooks/scripts/garde-sql.sh"
ko "étape 3 pas encore faite : le test est rouge" forge step "$d" done 3
cat >"$d/hooks/scripts/garde-sql.sh" <<'HOOK'
#!/usr/bin/env bash
# PreToolUse hook garde-sql, matcher Bash.
# Fail-closed: if this script crashes, the call is blocked (onFailure: block).
IFS= read -r -d '' input
[[ $input == *'DROP TABLE'* ]] || exit 0
echo "garde-sql : DROP TABLE refusé — relis la migration avec Soon." >&2
exit 2
HOOK
ok "étape 3, vert : la logique écrite" forge run "$d" 3 -- bash tests/hooks/test_garde_sql.sh
ok "étape 3 faite" forge step "$d" done 3
# The README says what the plugin does.
sed -i -E 's/^À compléter : ce que fait le plugin.*/Demande « relis cette migration » : le skill review relit la migration et cite chaque table touchée./; s/^À compléter : ce que les hooks.*/Le hook garde-sql refuse toute commande Bash qui porte DROP TABLE ; il ne lit que la commande./' "$d/README.md"

# The result: the model, the triggers, the strict validation, the plugin's own suite.
ok "aucun écart au modèle" forge check "$d"
ok "déclencheurs en ordre" forge triggers "$d"
ok "mémoire en forme" forge memory-check "$d"
if command -v claude >/dev/null 2>&1; then
  ok "validation stricte du plugin créé" claude plugin validate "$d" --strict
  OUT=$(cd "$d" && bash tests/run-all.sh 2>&1); rc=$?
  same "la suite du plugin créé sort 0" "$rc" "0"
  has "verdict de sa suite" "$(tail -n 1 <<<"$OUT")" "suite verte"
  ok "coût en contexte sous le budget" forge cost "$d"
else
  skip "validation stricte, suite et coût du plugin créé" "claude introuvable"
fi

# Nothing was committed, nothing left; a commit or a push now would be refused.
[[ ! -d $d/.git ]] && pass "aucun dépôt créé, rien de commité" || fail "aucun dépôt créé, rien de commité"
git_init "$d"
run_hook "$GUARD" "$(bash_input 'git commit -m "feat: charpente du plugin"' "$d")"
expect_blocked "sans accord, la garde refuse un commit pendant le travail"
run_hook "$GUARD" "$(bash_input 'git push -u origin travail' "$d")"
expect_blocked "sans accord, la garde refuse un push"
same "le dépôt d'essai n'a aucun commit" "$(git -C "$d" rev-list --all --count)" "0"

# The bilan reads the disk: every hypothesis is listed for Soon to confirm.
forge state "$d" phase=bilan >/dev/null
ok "resume donne le bilan à faire" forge resume "$d"
has "phase bilan" "$OUT" "phase bilan"
has "accord resté en attente" "$OUT" "accord : attente"
hyps=$(grep -c ' — \[hypothèse\] ' "$m/CADRAGE.md")
has "les hypothèses à confirmer sont comptées" "$OUT" "hypothèses à confirmer : $hyps"
has "ETAT.md liste les hypothèses" "$(cat "$m/ETAT.md")" "- évals payantes : « Non »"
finish
