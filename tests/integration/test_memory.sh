#!/usr/bin/env bash
# The memory commands of forge.sh and the form check, on a throwaway plugin directory.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/memory-form.sh"
SUITE="mémoire docs/memoire/"
isolate
d=$TMP/plugin-essai; mkdir -p "$d"; m=$d/docs/memoire

ok "memory-init pose la mémoire" forge memory-init "$d" créer plugin-essai
for f in ETAT CADRAGE PLAN DECISIONS JOURNAL; do
  [[ -f $m/$f.md ]] && pass "$f.md écrit" || fail "$f.md écrit"
done
ok "memory-check : mémoire neuve en forme" forge memory-check "$d"
ko "memory-init refuse une mémoire existante" forge memory-init "$d" créer plugin-essai
ko "memory-init refuse un mode inconnu" forge memory-init "$TMP" inventer x

# Cadrage: a line as soon as an answer falls, never asked again.
ok "cadrage-pending liste ce qui reste à demander" forge cadrage-pending "$d"
has "besoin à demander au départ" "$OUT" "besoin"
# The usage memory is a line of every new cadrage, under Composants: proposed from the need, its
# recommended value is « aucune ». « relais payant » is not a line of the template: it is asked
# only when Soon wants the chain of claude -p sessions.
components=$(sed -n '/^## Composants/,/^## Langue/p' "$m/CADRAGE.md")
has "cadrage neuf : la ligne « mémoire à l'usage », sous Composants, à demander" "$components" "- mémoire à l'usage : à demander"
has "cadrage-pending liste la mémoire à l'usage" "$OUT" "- mémoire à l'usage"
same "cadrage neuf : douze lignes à demander" "$(head -n 1 <<<"$OUT")" "12 ligne(s) à demander"
lacks "cadrage neuf : « relais payant » n'est pas une ligne à demander" "$(cat "$m/CADRAGE.md")" "relais payant"
# Every line a new cadrage asks is a key the interview names, word for word.
questions=$(cat "$PLUGIN_ROOT/docs/QUESTIONS.md")
while IFS= read -r key; do
  has "QUESTIONS.md nomme la clé « $key »" "$questions" "\`$key\`"
done < <(sed -n -E 's/^- ([^:]+) : à demander$/\1/p' "$m/CADRAGE.md")
ok "cadrage-set consigne une réponse" forge cadrage-set "$d" besoin dit "relire les migrations SQL"
has "ligne avec source et date" "$(cat "$m/CADRAGE.md")" "- besoin : relire les migrations SQL — [dit] 2026-12-07"
forge cadrage-pending "$d" >"$TMP/pending" 2>&1
lacks "une ligne consignée n'est plus à demander" "$(grep -v '^[0-9]' "$TMP/pending")" "besoin"
ko "cadrage-set refuse une source inconnue" forge cadrage-set "$d" nom deviné plugin-x
ko "cadrage-set refuse une clé inconnue sans section" forge cadrage-set "$d" "hook garde, à attraper" dit "rm -rf /"
ok "cadrage-set ajoute une clé dans une section" forge cadrage-set "$d" "hook garde, à attraper" dit "DROP TABLE" --section Composants
has "clé ajoutée sous Composants" "$(sed -n '/^## Composants/,/^## Langue/p' "$m/CADRAGE.md")" "hook garde"
ok "cadrage-set aplatit une valeur sur une ligne" forge cadrage-set "$d" utilisateurs dit $'Soon\nseul'
has "valeur sur une ligne" "$(cat "$m/CADRAGE.md")" "- utilisateurs : Soon seul — [dit]"
ko "cadrage-assume dit ce qui reste sans valeur recommandée" forge cadrage-assume "$d"
has "clé sans valeur nommée" "$OUT" "nom"
ok "cadrage-assume prend les valeurs recommandées" forge cadrage-assume "$d" "nom=plugin-essai" "composants=un skill review" \
  "critères de succès=une migration destructive est signalée" "phrases déclencheuses=relis cette migration" \
  "phrases proches à ne pas déclencher=écris une migration"
has "hypothèse marquée" "$(cat "$m/CADRAGE.md")" "- évals payantes : « Non » — [hypothèse] 2026-12-07"
has "mémoire à l'usage : « aucune » par défaut" "$(cat "$m/CADRAGE.md")" "- mémoire à l'usage : aucune — [hypothèse] 2026-12-07"
lacks "plus rien à demander" "$(grep "^- " "$m/CADRAGE.md")" "à demander"
has "une réponse dite reste dite" "$(cat "$m/CADRAGE.md")" "- besoin : relire les migrations SQL — [dit]"

# The interview: the usage memory is proposed from the need, with its two scopes, its resume hook
# and the switch rule; « relais payant » is asked only when Soon wants the chain, and recorded in
# the form forge.sh relay reads.
theme=$(grep -F '`mémoire à l'"'"'usage`' "$PLUGIN_ROOT/docs/QUESTIONS.md")
has "QUESTIONS.md : la mémoire à l'usage se propose depuis le besoin" "$theme" "proposed from the need"
has "QUESTIONS.md : … quand le besoin montre un travail long ou un état à tenir" "$theme" "a long job or a state to keep between sessions"
has "QUESTIONS.md : … portée utilisateur" "$theme" "« utilisateur »"
has "QUESTIONS.md : … ou portée projet" "$theme" "« projet »"
has "QUESTIONS.md : … la sorte usage-memory" "$theme" '`forge.sh add <dir> usage-memory <nom> --scope <user|project>`'
has "QUESTIONS.md : … puis la sorte resume, avec la règle de bascule" "$theme" '`forge.sh add <dir> resume <nom> --skill <skill>`'
has "QUESTIONS.md : … un plugin à geste unique : « aucune », rien n'est ajouté" "$theme" "« aucune »"
has "QUESTIONS.md : … proposée, pas demandée, quand le besoin y répond" "$theme" "not asked"
has "QUESTIONS.md : kinds liste aussi les deux sortes du modèle" "$questions" 'the model'"'"'s own two, `usage-memory` and `resume`'
relay=$(grep -F '`relais payant`' "$PLUGIN_ROOT/docs/QUESTIONS.md")
has "QUESTIONS.md : « relais payant » n'est demandé que si Soon veut la chaîne" "$relay" "only when Soon"
has "QUESTIONS.md : … l'estimation d'abord" "$relay" "estimate"
has "QUESTIONS.md : … les sessions × le plafond par session" "$relay" "× the cap per session"
has "QUESTIONS.md : … la forme que relay lit" "$relay" "« Oui », plafond <n> \$ par session"
has "QUESTIONS.md : … la valeur commence par « Oui »" "$relay" "starts with « Oui »"
has "QUESTIONS.md : … le plafond qu'elle nomme borne --budget" "$relay" 'bounds `--budget`'
has "QUESTIONS.md : … sans cette ligne relay refuse" "$relay" 'refuses'
has "QUESTIONS.md : … ce n'est pas une ligne du cadrage neuf" "$relay" "--section Contraintes"
# The answers go to the cadrage as the interview says: a scope replaces the recommended value, and
# the relay line is added in the form relay reads.
e=$TMP/plugin-long; mkdir -p "$e"
forge memory-init "$e" créer plugin-long >/dev/null
ok "cadrage-set consigne la portée de la mémoire à l'usage" forge cadrage-set "$e" "mémoire à l'usage" proposé "projet — etat, avec son hook de reprise"
ko "cadrage-assume : les lignes sans valeur recommandée restent à passer" forge cadrage-assume "$e"
lacks "… la mémoire à l'usage n'en est pas : elle a sa valeur recommandée" "$OUT" "mémoire à l'usage"
has "une portée consignée n'est pas remplacée par « aucune »" "$(cat "$e/docs/memoire/CADRAGE.md")" "- mémoire à l'usage : projet — etat, avec son hook de reprise — [proposé] 2026-12-07"
ok "cadrage-set ajoute la ligne « relais payant »" forge cadrage-set "$e" "relais payant" dit '« Oui », plafond 2 $ par session' --section Contraintes
has "… dans la forme que relay lit" "$(cat "$e/docs/memoire/CADRAGE.md")" '- relais payant : « Oui », plafond 2 $ par session — [dit] 2026-12-07'
ok "mémoire en forme avec ces deux lignes" forge memory-check "$e"
f2=$TMP/plugin-geste; mkdir -p "$f2"
forge memory-init "$f2" créer plugin-geste >/dev/null
forge cadrage-assume "$f2" "mémoire à l'usage=utilisateur" >/dev/null 2>&1
has "cadrage-assume : une valeur passée l'emporte sur « aucune »" "$(cat "$f2/docs/memoire/CADRAGE.md")" "- mémoire à l'usage : utilisateur — [hypothèse] 2026-12-07"

# Plan, approval, steps.
ok "plan-add ajoute une étape" forge plan-add "$d" "Charpente" "un plugin chargeable" "plugin.json" "tests/static/test_manifest.sh" "bash tests/run-all.sh" "feat: charpente"
ok "plan-add numérote la suivante" forge plan-add "$d" "Skill review" "relire une migration" "skills/review/SKILL.md" "tests/static/test_skills.sh" "bash tests/run-all.sh" "feat: skill review"
has "étape 2 titrée" "$(cat "$m/PLAN.md")" "### 2. Skill review"
ok "plan-note consigne un geste sortant" forge plan-note "$d" geste "push de la branche travail"
has "geste noté" "$(sed -n '/^## Gestes sortants/,/^## Écarts/p' "$m/PLAN.md")" "- push de la branche travail"
ok "mémoire en forme après le plan" forge memory-check "$d"

ko "accord : en attente" forge accord "$d"
has "accord dit en attente" "$OUT" "en attente"
ok "accord-line donne la ligne à coller" forge accord-line "$d"
line=$OUT
has "ligne d'accord liée au cadrage" "$line" "cadrage $(git hash-object "$m/CADRAGE.md")"
sed -i "s/^- en attente\$/${line//\//\\/}/" "$m/PLAN.md"
ok "accord valide une fois la ligne posée" forge accord "$d"
ko "step done refuse sans test vu rouge puis vert" forge step "$d" done 1
ok "step start" forge step "$d" start 1
has "statut en cours" "$(cat "$m/PLAN.md")" "- statut : en cours"
ko "run rend le code de la commande (rouge)" forge run "$d" 1 -- bash -c 'echo "2 réussis, 3 échoués"; exit 1'
ok "run journalise un passage vert" forge run "$d" 1 -- bash -c 'echo "5 réussis, 0 échoués"'
has "fait rouge au journal" "$(cat "$m/JOURNAL.md")" "| 1 | 2 réussis, 3 échoués"
has "fait vert au journal" "$(cat "$m/JOURNAL.md")" "| 0 | 5 réussis, 0 échoués"
ok "step done après rouge puis vert" forge step "$d" done 1
has "étape suivante dans ETAT.md" "$(cat "$m/ETAT.md")" "- étape suivante : 2. Skill review"
has "dernière vérification verte datée" "$(cat "$m/ETAT.md")" "- dernière vérification verte : 2026-12-07, étape 1"
ok "step block consigne le blocage" forge step "$d" block 2 "gh introuvable"
has "blocage dans ETAT.md" "$(cat "$m/ETAT.md")" "étape 2 : gh introuvable"
has "statut bloqué" "$(cat "$m/PLAN.md")" "- statut : bloqué — gh introuvable"
ok "state change la phase" forge state "$d" phase=bilan
has "phase bilan" "$(cat "$m/ETAT.md")" "- phase : bilan"
ko "state refuse une phase inconnue" forge state "$d" phase=vacances
ok "decide ajoute une décision" forge decide "$d" "Quel nom ?" "plugin-essai" "plugin-test" "plus court" Soon oui
has "décision datée" "$(cat "$m/DECISIONS.md")" "## 2026-12-07 — Quel nom ?"
ok "mémoire en forme après le travail" forge memory-check "$d"

# A cadrage that changes after the approval makes it stale.
forge cadrage-set "$d" "langue du plugin" dit anglais >/dev/null 2>&1
ko "accord périmé quand le cadrage change" forge accord "$d"
has "accord dit périmé" "$OUT" "périmé"

# ETAT.md stays under 40 lines, whatever the number of hypotheses.
for i in $(seq 1 60); do forge cadrage-set "$d" "contrainte $i" hypothèse "valeur $i" --section Contraintes >/dev/null 2>&1; done
forge state "$d" >/dev/null 2>&1
n=$(wc -l <"$m/ETAT.md")
((n <= 40)) && pass "ETAT.md borné à 40 lignes ($n)" || fail "ETAT.md borné à 40 lignes" "$n lignes"
has "hypothèses en surplus comptées" "$(cat "$m/ETAT.md")" "autres"

# The journal is compacted beyond 300 lines.
for i in $(seq 1 310); do printf '2026-12-01 | 9 | commande %d | 0 | ligne %d\n' "$i" "$i"; done >>"$m/JOURNAL.md"
ok "journal ajoute un fait" forge journal "$d" 9 "bash tests/run-all.sh | tail" 0 "dernier fait"
n=$(wc -l <"$m/JOURNAL.md")
((n <= 300)) && pass "JOURNAL.md compacté ($n lignes)" || fail "JOURNAL.md compacté" "$n lignes"
has "résumé daté" "$(cat "$m/JOURNAL.md")" "## Résumé au 2026-12-07"
has "dernier fait gardé" "$(tail -n 1 "$m/JOURNAL.md")" "dernier fait"
ok "mémoire en forme après compaction" forge memory-check "$d"

ok "resume dit où reprendre" forge resume "$d"
has "resume donne le mode et la phase" "$OUT" "mode créer, phase bilan"
ko "resume sans mémoire" forge resume "$TMP"

# The form check refuses a falsified copy of each file.
mutate() { # <label> <expected word> <sed program> <file>
  local copy=$TMP/copie
  rm -rf "$copy"; mkdir -p "$copy/docs"; cp -r "$m" "$copy/docs/memoire"
  sed -i -E "$3" "$copy/docs/memoire/$4"
  errors=$(memory_form_errors "$copy")
  if [[ $errors == *"$2"* ]]; then pass "forme refusée : $1"; else fail "forme refusée : $1" "attendu « $2 », obtenu : ${errors:0:300}"; fi
}
mutate "ETAT.md, phase inconnue" "phase" 's/^- phase : .*/- phase : sieste/' ETAT.md
mutate "ETAT.md, section retirée" "Blocages ouverts" '/^## Blocages ouverts/d' ETAT.md
mutate "CADRAGE.md, ligne sans source" "CADRAGE.md:" 's/^(- besoin : .*) — \[dit\].*/\1/' CADRAGE.md
mutate "CADRAGE.md, section retirée" "Langue" '/^## Langue/d' CADRAGE.md
mutate "PLAN.md, étape sans test" "étape 1" '0,/^- test : /{/^- test : /d}' PLAN.md
mutate "PLAN.md, statut inconnu" "statut hors forme" '0,/^- statut : .*/s//- statut : presque/' PLAN.md
mutate "PLAN.md, accord réécrit" "accord hors forme" 's/^- accord : .*/- accord : oui/' PLAN.md
mutate "PLAN.md, numérotation" "numérotées" 's/^### 2\. /### 5. /' PLAN.md
mutate "DECISIONS.md, raison retirée" "décision 1" '/^- raison : /d' DECISIONS.md
mutate "JOURNAL.md, fait sans code" "JOURNAL.md:" '$s/ \| 0 \| / | zéro | /' JOURNAL.md
copy=$TMP/copie; rm -rf "$copy"; mkdir -p "$copy/docs"; cp -r "$m" "$copy/docs/memoire"
for i in $(seq 1 45); do echo "- ligne $i"; done >>"$copy/docs/memoire/ETAT.md"
has "forme refusée : ETAT.md de plus de 40 lignes" "$(memory_form_errors "$copy")" "40 au plus"
for i in $(seq 1 300); do echo "2026-12-01 | 1 | c | 0 | l"; done >>"$copy/docs/memoire/JOURNAL.md"
has "forme refusée : JOURNAL.md de plus de 300 lignes" "$(memory_form_errors "$copy")" "300 au plus"
printf -- '- jeton : gh%s_%s — [dit] 2026-12-07\n' p "$(printf 'A%.0s' $(seq 1 40))" >>"$copy/docs/memoire/CADRAGE.md"
errors=$(memory_form_errors "$copy")
has "forme refusée : identifiant en clair" "$errors" "identifiant en clair"
lacks "l'identifiant n'est pas recopié" "$errors" "AAAA"
echo "contact : soon@mail.fr" >>"$copy/docs/memoire/DECISIONS.md"
has "forme refusée : adresse e-mail" "$(memory_form_errors "$copy")" "adresse e-mail"
printf '# Audit — x\n\n- date : 2026-12-07\n- origine : tiers — Alice, https://example.org/x\n' >"$copy/docs/memoire/AUDIT.md"
has "forme refusée : AUDIT.md incomplet" "$(memory_form_errors "$copy")" "AUDIT.md"
finish
