#!/usr/bin/env bash
# docs/MODELE.md: every rule carries its check, its reason and its source; every fact it cites is
# in the facts base, and a fact still to verify is cited as such, with its fallback; it covers
# every kind of component the validator declares, and the model's own two kinds; its head says
# what a probe is and what « à vérifier » covers; the rules of the context — where a usage memory
# lives, what a resume hook holds, the switch — say what the tool does, with its numbers.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="modèle docs/MODELE.md"
FACTS="$PLUGIN_ROOT/scripts/facts/facts.json"
MODEL="$PLUGIN_ROOT/docs/MODELE.md"

# model_errors <MODELE.md>: one line per defect.
model_errors() {
  local model=$1 numbers id key line part rule
  [[ -f $model ]] || { echo "docs/MODELE.md absent"; return; }
  numbers=$(grep -oE '^### M[0-9]+\.' "$model" | tr -dc '0-9\n')
  [[ -n $numbers && $numbers == "$(seq 1 "$(grep -c . <<<"$numbers")")" ]] || echo "règles à titrer « ### M<n>. », numérotées de 1 en 1"
  awk 'function check() { if (!c) print rule " sans contrôle"; if (!r) print rule " sans raison"; if (!s) print rule " sans source" }
       /^### M[0-9]+\./ { if (rule != "") check(); rule = $2; sub(/\.$/, "", rule); c = r = s = 0; next }
       /^- Contrôle : ./ { c = 1 } /^- Raison : ./ { r = 1 } /^- Source : ./ { s = 1 }
       END { if (rule != "") check() }' "$model"
  # A source line is a list of parts separated by « ; ». A fact still to verify is cited in a part
  # that says so and gives its fallback (« secours »); an acquired fact is not cited in such a part.
  while IFS= read -r line; do
    while IFS= read -r part; do
      while IFS= read -r id; do
        [[ -n $id ]] || continue
        case $(jq -r --arg id "$id" '.[] | select(.id == $id) | .status' "$FACTS") in
          verified) [[ $part != *"à vérifier"* ]] || echo "fait « $id » acquis, cité comme à vérifier" ;;
          to-verify)
            if [[ $part != *"à vérifier"* ]]; then echo "fait « $id » cité comme acquis alors qu'il reste à vérifier"
            elif [[ $part != *"secours"* ]]; then echo "fait « $id » à vérifier, cité sans son secours"; fi ;;
          *) echo "fait cité absent de la base : $id" ;;
        esac
      done < <(grep -oE '`[a-z0-9]+(-[a-z0-9]+)+`' <<<"$part" | tr -d '`' | sort -u)
    done < <(sed 's/ ; /\n/g' <<<"${line#- Source : }")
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

errors=$(model_errors "$MODEL")
if [[ -z $errors ]]; then pass "docs/MODELE.md : chaque règle a son contrôle, sa raison et sa source"; else fail "docs/MODELE.md" "$errors"; fi
count=$(grep -cE '^### M[0-9]+\.' "$MODEL" 2>/dev/null)
((count >= 27)) && pass "$count règles" || fail "au moins vingt-sept règles" "trouvé ${count:-0}"

# The head of the model: what a source is. A fact is probed wherever a free probe can tell — by
# the validator or by one of the three session probes, none of which can spend — and « à
# vérifier » also covers a fact the documentation states and no free probe proves, which then
# carries its fallback.
head=$(awk '/^## / { exit } { print }' "$MODEL" 2>/dev/null)
has "en-tête : le validateur est une sonde" "$head" '`claude plugin validate --strict`'
for kind in init-only print-offline help; do
  has "en-tête : la sonde de session $kind" "$head" "\`$kind\`"
  ok "… et la base de faits porte une sonde $kind" jq -e --arg k "$kind" 'any(.[]; .probe.command == $k)' "$FACTS"
done
has "en-tête : une sonde de session ne dépense rien" "$head" "sans rien dépenser"
has "en-tête : chaque fait porte sa version et sa date, que l'outil donne" "$head" '`forge.sh facts show <id>`'
lacks "en-tête : aucune version figée pour toute la base, qui en porte plusieurs" "$head" "relevé sur Claude Code"
verify=$(grep -F '« à vérifier »' <<<"$head")
has "en-tête, « à vérifier » : un fait que la documentation du jour ne confirme pas" "$verify" "ne le confirme pas"
has "en-tête, « à vérifier » : ou qu'elle dit sans qu'une sonde gratuite le prouve" "$verify" "aucune sonde gratuite ne le prouve"
has "en-tête, « à vérifier » : un tel fait porte son secours dans son énoncé" "$verify" "« Fallback: … »"
has "en-tête, « à vérifier » : la base le refuse sans ce secours" "$verify" '`forge.sh facts check`'
has "en-tête, « à vérifier » : la règle qui le cite prévoit ce secours" "$verify" "secours"
ok "… comme la base : un fait à vérifier que la documentation dit porte « Fallback: »" jq -e '
  [.[] | select(.status == "to-verify" and (.source | startswith("https://code.claude.com/docs/en/")))]
  | length > 0 and all(.[]; .statement | contains("Fallback:"))' "$FACTS"

# The rules of the context. rule <n>: the text of rule M<n>, from its title to the next title.
rule() { awk -v t="### M$1. " '/^##+ / { inside = (index($0, t) == 1) } inside' "$MODEL" 2>/dev/null; }
# says <rule> <label> <needle>
says() { has "M$1 : $2" "$(rule "$1")" "$3"; }
# cites <rule> <fact>...: the source line of the rule names each fact.
cites() {
  local n=$1 source id
  shift
  source=$(rule "$n" | grep '^- Source : ')
  for id in "$@"; do has "M$n cite le fait $id" "$source" "\`$id\`"; done
}
# fr <number>: as the model writes it, thousands set apart by a space.
fr() { sed -E ':a; s/([0-9])([0-9]{3})($|[^0-9])/\1 \2\3/; ta' <<<"$1"; }
# The numbers are the tool's: the bounds of a usage memory and of the hook that gives it back.
. "$PLUGIN_ROOT/tests/usage-form.sh"
output=$(sed -n -E 's/^USAGE_OUTPUT_BYTES=([0-9]+)$/\1/p' "$PLUGIN_ROOT/scripts/lib/usage.sh")
default=$(sed -n -E 's/^USAGE_DEFAULT_MAX=([0-9]+)$/\1/p' "$PLUGIN_ROOT/scripts/lib/usage.sh")
same "les bornes d'une mémoire à l'usage, lues dans l'outil" "$USAGE_MAX_LINES $USAGE_LINE_BYTES $USAGE_BYTES ${default:-?} ${output:-?}" "100 200 8000 40 9700"
# … and the bound of plugin-forge's own resume hook, read in the hook.
own=$(sed -n -E 's/^  bounded "\$1" [0-9]+ [0-9]+ ([0-9]+)$/\1/p' "$PLUGIN_ROOT/hooks/scripts/resume.sh")
same "la borne du hook de reprise de plugin-forge, lue dans le hook" "${own:-?}" "4000"

says 24 "titre" "### M24. Mémoire à l'usage"
says 24 "ce n'est pas la mémoire de la fabrication du plugin" "docs/memoire/"
says 24 "le script d'état et son marqueur" '`# usage-memory: scope=<user|project> max=<n>`'
says 24 "portée user : le dossier de données de l'utilisateur" '`${XDG_DATA_HOME:-~/.local/share}/<plugin>/'
says 24 "portée project : sous .claude/ du projet" '`.claude/<plugin>/'
says 24 "jamais sous le dossier de données de la plateforme" '`${CLAUDE_PLUGIN_DATA}`'
says 24 "jamais dans le dossier du plugin" "dossier du plugin"
says 24 "forme : une ligne datée par clé" '`- <clé> : <valeur> — <AAAA-MM-JJ>`'
says 24 "borne en lignes" "$USAGE_MAX_LINES au plus"
says 24 "borne en lignes par défaut" "$default par défaut"
says 24 "borne en octets par ligne" "$USAGE_LINE_BYTES octets par ligne"
says 24 "borne en octets du fichier" "$(fr "$USAGE_BYTES") octets"
says 24 "au-delà d'une borne, la ligne la plus ancienne sort" "la plus anciennement écrite"
says 24 "le test de sa forme" '`tests/integration/test_usage_<nom>.sh`'
says 24 "le contrôle de forme partagé" '`tests/usage-form.sh`'
says 24 "aucun secret" "ucun secret"
says 24 "portée project : le skill passe le dossier du projet au script" 'CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/<nom>.sh"'
says 24 "un choix de l'interview : la ligne du cadrage" "« mémoire à l'usage »"
says 24 "contrôlée par check" "\`[mémoire à l'usage]\`"
cites 24 data-plugin-root-changes data-dir-lifecycle hook-additional-context-cap hook-env-project-dir \
  skill-project-dir-substitution data-path-variables-not-in-bash-tool

says 25 "titre" "### M25. Hook de reprise"
says 25 "sur SessionStart" '`SessionStart`'
says 25 "toutes les sources, traitées de la même façon" '`startup|resume|clear|compact|fork`'
says 25 "inerte sans état, sur les seuls builtins de bash" "builtins de bash"
says 25 "inerte en moins de 10 ms" "10 ms"
says 25 "fail-open : onFailure continue" '`"onFailure": "continue"`'
says 25 "fail-open : sortie 0" "sort toujours 0"
says 25 "tout hook sur SessionStart est fail-open, de reprise ou non" "de reprise ou non"
says 25 "sortie bornée sous ce que la plateforme ajoute au contexte" "10 000 caractères"
says 25 "sortie bornée d'un plugin généré" "$(fr "$output") octets"
says 25 "sortie bornée du hook de plugin-forge" "$(fr "${own:-?}") octets"
says 25 "il n'écrit rien" "n'écrit rien"
says 25 "testé sur entrées simulées" "entrées simulées"
says 25 "le marqueur d'un hook de reprise généré" '`# usage-resume: memory=<état> skill=<skill>`'
says 25 "un seul hook de reprise par état" "un seul hook de reprise par état"
says 25 "un choix de l'interview : sans lui, aucun écart" "n'est pas un écart"
says 25 "contrôlé par check" '`[reprise]`'
cites 25 hook-sessionstart-sources hook-sessionstart-context hook-additional-context-cap hook-sessionstart-exit-2-proceeds \
  hook-sessionstart-clear-compact

says 26 "titre" "### M26. Bascule"
says 26 "l'état sur le disque fait foi" "fait foi"
says 26 "un contexte, une unité de travail" "une unité"
says 26 "le seuil est une frontière lue sur le disque" "frontière"
says 26 "aucune règle ne dépend d'une mesure du remplissage" "mesure du remplissage"
says 26 "ni de /clear" '`/clear`'
says 26 "ni de /compact" '`/compact`'
says 26 "la consigne de plugin-forge à la frontière d'étape" '`forge.sh handoff`'
says 26 "la chaîne de sessions de plugin-forge, sur demande et sous plafond" '`forge.sh relay`'
says 26 "contrôlée par check dans un plugin généré" '`[reprise]`'
cites 26 context-fill-no-hook-measure context-fill-exceptions context-transcript-format-internal \
  context-clear-compact-not-scriptable agent-fresh-context agent-shares-session-id
# The catalogue soon (M23, M27): it changes only in a publication or a catalogue work, each opened by
# its command after Soon's approval; the rule of the catalogue says where the work happens, where its
# memory lives, the form of an entry, how a plugin leaves the catalogue, and what stays Soon's. What
# strict validation accepts is a verified fact; what a machine does on update stays to verify.
says 23 "la marketplace soon change pendant une publication, ouverte par sa commande" '`forge.sh release-open`'
says 23 "… ou pendant un travail sur le catalogue, ouvert par sa commande" '`forge.sh market-open`'
says 23 "… chacun après l'accord de Soon" "après l'accord de Soon"
says 23 "renvoi à la règle du catalogue" "(M27)"
says 27 "titre" "### M27. Catalogue soon"
says 27 "une copie complète du catalogue" "copie complète"
says 27 "jamais la copie que Claude Code tient à jour" "Claude Code tient à jour"
says 27 "ouverte sous l'accord d'un plan de catalogue" "plan de catalogue"
says 27 "refermée par market-close" '`forge.sh market-close`'
says 27 "la mémoire du catalogue vit sur le poste" '`${XDG_DATA_HOME:-~/.local/share}/plugin-forge/marketplace/docs/memoire/`'
says 27 "une branche et une pull request par plan" "une branche et une pull request"
says 27 "une entrée : source github" '`{"source": "github", "repo": "<propriétaire>/<nom>"}`'
says 27 "une entrée : sans version" "sans version"
says 27 "une entrée : la description du plugin.json" "description de son \`plugin.json\`"
says 27 "un retrait : le nom renvoyé vers null ou vers un successeur" '`renames`'
says 27 "renames en ajout seul" "ajout seul"
says 27 "forceRemoveDeletedPlugins au choix de Soon" '`forceRemoveDeletedPlugins`'
says 27 "fusions, archivages et désinstallations restent à Soon" "désinstallations"
says 27 "les gestes de Soon, donnés par market-commands" '`forge.sh market-commands`'
cites 27 marketplace-github-source marketplace-version-in-plugin-json marketplace-renames marketplace-renames-chain-keys-first \
  marketplace-force-remove-deleted marketplace-force-remove-effect marketplace-renames-effect
checked=$(grep -ohE '^# M[0-9]+' "$PLUGIN_ROOT/scripts/lib/check.sh" "$PLUGIN_ROOT/tests/components-form.sh" | tr -d '# ' | sort -u | tr '\n' ' ')
for n in 24 25 26; do has "un contrôle nomme la règle M$n" " $checked" " M$n "; done
# The rules these three lean on say it: a hook on SessionStart (M8), the test of a state (M16).
says 8 "sur SessionStart un hook est toujours fail-open : renvoi à M25" "(M25)"
says 16 "le test de la forme d'un état" '`tests/integration/test_usage_<nom>.sh`'
says 16 "le contrôle de forme partagé d'un état" '`tests/usage-form.sh`'
# The skill that reports the gaps sends to every rule of the model, the last one included.
has "le skill check renvoie à toutes les règles, M1 à M$count" "$(cat "$PLUGIN_ROOT/skills/check/SKILL.md" 2>/dev/null)" "M1 to M$count "

# The two kinds that are the model's own, not the platform's.
says 15 "les deux sortes propres au modèle : usage-memory" '`usage-memory`'
says 15 "les deux sortes propres au modèle : resume" '`resume`'
kinds=$(bash "$PLUGIN_ROOT/scripts/forge.sh" help 2>/dev/null | grep -E '^  kinds ')
has "forge.sh help : kinds liste les sortes de la plateforme" "$kinds" "plateforme"
has "forge.sh help : … et les deux sortes du modèle" "$kinds" "usage-memory et resume"
lacks "forge.sh help : kinds ne dit plus que toutes ses sortes sont celles de la plateforme" "$kinds" "les sortes de composants que la plateforme accepte :"

# The check refuses a falsified copy.
new_tmp
mutate() { # <label> <expected word> <sed program>
  sed -E "$3" "$MODEL" >"$TMP/MODELE.md" 2>/dev/null
  errors=$(model_errors "$TMP/MODELE.md")
  if [[ $errors == *"$2"* ]]; then pass "modèle faussé refusé : $1"; else fail "modèle faussé refusé : $1" "attendu « $2 », obtenu : ${errors:0:300}"; fi
}
mutate "règle sans source" "M3 sans source" '/^### M3\./,/^### M4\./{/^- Source : /d}'
mutate "règle sans raison" "M8 sans raison" '/^### M8\./,/^### M9\./{/^- Raison : /d}'
mutate "règle sans contrôle" "M17 sans contrôle" '/^### M17\./,/^### M18\./{/^- Contrôle : /d}'
mutate "mémoire à l'usage sans source" "M24 sans source" '/^### M24\./,/^### M25\./{/^- Source : /d}'
mutate "hook de reprise sans raison" "M25 sans raison" '/^### M25\./,/^### M26\./{/^- Raison : /d}'
mutate "bascule sans contrôle" "M26 sans contrôle" '/^### M26\./,${/^- Contrôle : /d}'
mutate "catalogue sans raison" "M27 sans raison" '/^### M27\./,${/^- Raison : /d}'
mutate "fait cité absent de la base" "fait cité absent" 's/`hook-exec-form`/`hook-forme-inventee`/'
mutate "fait à vérifier cité comme acquis" "reste à vérifier" 's/ \(à vérifier[^)]*\)//'
mutate "fait à vérifier cité sans son secours" "cité sans son secours" 's/ — secours : [^)]*\)/)/'
mutate "fait acquis rangé parmi les faits à vérifier" "« cli-plugin-tag » acquis, cité comme à vérifier" 's/`cli-plugin-tag` ; /`cli-plugin-tag`, /'
mutate "sorte de composant oubliée" "outputStyles" 's/`outputStyles`/styles/'
mutate "numérotation rompue" "numérotées" 's/^### M5\./### M55./'
mutate "règle nommée par un contrôle, retirée" "nommée par un contrôle" 's/^### M21\. /### M210. /'
mutate "règle de la mémoire à l'usage, nommée par un contrôle, retirée" "règle M24 nommée par un contrôle" 's/^### M24\. /### M240. /'
rm -f "$TMP/MODELE.md"
has "modèle absent relevé" "$(model_errors "$TMP/MODELE.md")" "absent"
finish
