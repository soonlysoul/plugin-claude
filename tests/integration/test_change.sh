#!/usr/bin/env bash
# Modifier: a third-party plugin that breaks the model is audited, then brought to the model in
# separate commits that come first (acceptance criterion b).
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/foreign.sh"
SUITE="modifier un plugin tiers : audit et mise au modèle"
isolate
d=$TMP/sql-tools
make_foreign "$d"
licence=$(sha256sum <"$d/LICENSE")
m=$d/docs/memoire

ok "audit écrit AUDIT.md" forge audit "$d"
audit=$(cat "$m/AUDIT.md")
has "origine : un tiers, son auteur et sa source" "$audit" "- origine : tiers — Alice, https://github.com/alice/sql-tools"
has "licence d'origine relevée" "$audit" "- licence d'origine : Apache-2.0"
has "état trouvé : les composants" "$audit" "skills (1)"
has "écarts listés" "$audit" "[manifeste] nom"
has "dépôt tel que trouvé" "$audit" "- dépôt : branche main, 1 commit(s), arbre propre"
lacks "aucune adresse e-mail recopiée dans l'audit" "$audit" "@"
same "l'audit n'écrit que la mémoire" "$(git -C "$d" status --porcelain | grep -v 'docs/')" ""
has "mémoire posée en mode modifier" "$(cat "$m/ETAT.md")" "- mode : modifier"
ok "mémoire en forme après l'audit" forge memory-check "$d"
ko "check relève les écarts" forge check "$d"
git -C "$d" add -A; git -C "$d" commit -q -m "docs(memoire): audit"

forge cadrage-set "$d" nom dit plugin-sql >/dev/null
# The model commits are steps of the plan: they wait for Soon's approval like any other.
ko "sans accord, conform --commit est refusé" forge conform "$d" --commit
has "le refus nomme l'accord" "$OUT" "accord"
forge plan-add "$d" "Mise au modèle" "le plugin suit docs/MODELE.md" "tout le plugin" "forge.sh check" "bash tests/run-all.sh" "chore(modele): une sorte de correction par commit" >/dev/null
line=$(forge accord-line "$d"); sed -i "s/^- en attente\$/${line//\//\\/}/" "$m/PLAN.md"
forge state "$d" phase=travail >/dev/null
git -C "$d" add -A; git -C "$d" commit -q -m "docs(memoire): cadrage, plan et accord"
ko "conform corrige ce qui est mécanique et dit ce qui reste" forge conform "$d" --commit
remaining=$OUT
same "conform laisse un arbre propre" "$(git -C "$d" status --porcelain)" ""
pj=$d/.claude-plugin/plugin.json
same "nom du cadrage appliqué" "$(jq -r .name "$pj")" "plugin-sql"
ok "auteur Soon, sans e-mail" jq -e '.author == {name: "Soon"}' "$pj"
same "licence d'origine gardée dans le manifeste" "$(jq -r .license "$pj")" "Apache-2.0"
same "LICENSE d'origine intacte, octet pour octet" "$(sha256sum <"$d/LICENSE")" "$licence"
same "dépôt dédié" "$(jq -r .repository "$pj")" "https://github.com/soonlysoul/plugin-sql"
origin=$(sed -n '/^## Origine/,$p' "$d/README.md")
has "README : attribution au tiers" "$origin" "Alice"
has "README : source d'origine" "$origin" "https://github.com/alice/sql-tools"
has "README : licence d'origine" "$origin" "Apache-2.0"
ok "marketplace locale écrite" jq -e '.plugins[0].source == "./" and .plugins[0].name == "plugin-sql"' "$d/.claude-plugin/marketplace.json"
ok "hook en forme exec, timeout et onFailure" jq -e '.hooks.PostToolUse[0].hooks[0] | .command == "bash"
  and .args == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/check.sh"] and (.timeout | type == "number") and .onFailure == "continue"' "$d/hooks/hooks.json"
[[ -f $d/hooks/scripts/check.sh && ! -e $d/hooks/check.sh ]] && pass "script de hook déplacé sous hooks/scripts/" || fail "script de hook déplacé sous hooks/scripts/"
same "interpréteur portable" "$(head -n 1 "$d/scripts/lint.sh")" "#!/usr/bin/env bash"
has "skill : name ramené au dossier" "$(cat "$d/skills/review/SKILL.md")" "name: review"
lacks "agent : champ ignoré retiré" "$(cat "$d/agents/reader.md")" "permissionMode"
[[ -f $d/tests/run-all.sh && -f $d/tests/memory-form.sh ]] && pass "harnais posé" || fail "harnais posé"
has "CHANGELOG : entrée de la version" "$(cat "$d/CHANGELOG.md")" "## [1.2.0]"
model=$(git -C "$d" log --format=%s | grep -c '^chore(modele): ')
((model >= 5)) && pass "mise au modèle en commits séparés ($model)" || fail "mise au modèle en commits séparés" "$model commit(s) chore(modele)"
same "aucun doublon parmi ces commits" "$(git -C "$d" log --format=%s | grep '^chore(modele): ' | sort | uniq -d)" ""
has "conform dit ce qui reste à la main" "$remaining" "[agents]"

# What needs judgment is fixed by hand, each fix a model commit of its own.
fixup() { (cd "$d" && eval "$2") && git -C "$d" add -A && git -C "$d" commit -q -m "chore(modele): $1"; }
fixup "dossier de build retiré" "git rm -rq build"
fixup "outils de l'agent déclarés" "sed -i 's/^description: Reads.*/&\ntools: Read, Grep/' agents/reader.md"
fixup "frontière et règles clés du skill" "sed -i 's/^description: .*/description: Review a SQL migration when asked \"review this migration\". Not for writing one./; s/^# Review/## Key rules/' skills/review/SKILL.md && mkdir -p tests/triggers && printf '+ review this migration\n- write a migration\n' > tests/triggers/review.txt"
fixup "test du hook check" "mkdir -p tests/hooks && printf '#!/usr/bin/env bash\n. \"\$(dirname \"\${BASH_SOURCE[0]}\")/../lib.sh\"\nSUITE=\"hook check\"\nrun_hook \"\$SCRIPTS/check.sh\" \"{}\"\nexpect_silent_allow \"entrée vide\"\nfinish\n' > tests/hooks/test_check.sh"
ok "plus aucun écart au modèle" forge check "$d"
echo "-- lint" >>"$d/scripts/lint.sh"
git -C "$d" add -A; git -C "$d" commit -q -m "feat: lint plus bavard"

# The model commits come first, before any functional commit.
subjects=$(git -C "$d" log --reverse --format=%s)
first_feat=$(grep -n '^feat' <<<"$subjects" | head -n 1 | cut -d: -f1)
last_model=$(grep -n '^chore(modele): ' <<<"$subjects" | tail -n 1 | cut -d: -f1)
((last_model < first_feat)) && pass "les commits de mise au modèle précèdent le commit fonctionnel" || fail "les commits de mise au modèle précèdent le commit fonctionnel" "$subjects"
if command -v claude >/dev/null 2>&1; then
  ok "validation stricte du plugin mis au modèle" claude plugin validate "$d" --strict
  OUT=$(bash "$d/tests/run-all.sh" 2>&1); rc=$?
  same "la suite du plugin mis au modèle est verte" "$rc" "0"
else
  skip "validation stricte et suite du plugin mis au modèle" "claude introuvable"
fi
count=$(git -C "$d" rev-list --count HEAD)
ok "un second conform ne trouve plus rien" forge conform "$d" --commit
same "un second conform ne commite rien" "$(git -C "$d" rev-list --count HEAD)" "$count"

has "l'accord vaut toujours après la mise au modèle : le cadrage n'a pas bougé" "$(forge accord "$d")" "accord valide"

# A memory in another format is imported before the approval: the import completes the cadrage.
g=$TMP/avec-memoire
make_foreign "$g"; add_pp_memory "$g"
forge audit "$g" >/dev/null
line=$(forge accord-line "$g"); sed -i "s/^- en attente\$/${line//\//\\/}/" "$g/docs/memoire/PLAN.md"
git -C "$g" add -A; git -C "$g" commit -q -m "docs(memoire): audit et accord"
ko "conform --commit refuse tant qu'une mémoire d'un autre format reste à reprendre" forge conform "$g" --commit
has "le refus renvoie à import-memory" "$OUT" "import-memory"

# Without --commit, and outside a repository: fixes applied, nothing committed.
e=$TMP/sans-depot
make_foreign "$e"; rm -rf "$e/.git"
forge conform "$e" >/dev/null 2>&1
ok "sans --commit : corrections faites" jq -e '.author == {name: "Soon"}' "$e/.claude-plugin/plugin.json"
[[ ! -d $e/.git ]] && pass "sans --commit : aucun dépôt créé, rien de commité" || fail "sans --commit : aucun dépôt créé, rien de commité"
has "sans nom au cadrage : le nom reste un écart" "$(forge check "$e" 2>&1)" "[manifeste] nom"
finish
