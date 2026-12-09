#!/usr/bin/env bash
# docs/MODELE.md: every rule carries its check, its reason and its source; every fact it cites is
# in the facts base, and a fact still to verify is cited as such, with its fallback; it covers
# every kind of component the validator declares, and the model's own two kinds; its head says
# what a probe is and what « à vérifier » covers; the rules of the context — where a usage memory
# lives, what a resume hook holds, the switch — say what the tool does, with its numbers; the
# change of session — what a wake-up hook is, the takeover of a fresh session, the launcher — is
# said by the rules of the hooks and of the switch, with its tests, its facts and Soon's words.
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

# The change of session (M8, M9, M25, M26). A wake-up hook is a SessionStart hook that sets
# asyncRewake: its exit code 2 wakes the session up and blocks nothing; it stays fail-open, keeps
# the form of any hook and is no resume hook. In plugin-forge a fresh session takes over — after a
# /clear of Soon's, or opened by the launcher —, and the switch keeps what it said: the threshold
# is the step boundary read on the disk, nothing measures the fill, nothing reads the transcript,
# nothing inside a session empties its context.
says 8 "un hook d'arrière-plan garde la forme de tout hook" "hook d'arrière-plan"
says 8 "… async ou asyncRewake" '`"asyncRewake": true`'
says 8 "… il déclare timeout et onFailure, bien que onFailure y soit sans effet" "sans effet"
says 8 "… la plateforme applique le timeout d'un hook à réveil" "lui applique son \`timeout\`"
says 8 "… son code 2 ne bloque rien : il réveille la session" "il réveille la session"
says 8 "sur Stop, le code 2 empêche l'arrêt : un hook fail-open n'y sort que par 0" "n'y sort que par 0"
cites 8 hook-on-failure hook-exit-2-per-event hook-async-rewake-field hook-async-rewake-timeout hook-async-rewake-wakes
says 9 "un hook d'arrière-plan est muet hors périmètre lui aussi" "hook à réveil"
cites 9 hook-async-rewake-sessionstart
says 25 "un hook à réveil n'est pas un hook de reprise" "n'est pas un hook de reprise"
says 25 "le hook à réveil : sur SessionStart, asyncRewake" '`"asyncRewake": true`'
says 25 "… il tourne en arrière-plan à chaque événement" "en arrière-plan"
says 25 "… son code 2 réveille la session, même au repos" "même au repos"
says 25 "… et ne bloque rien" "ne bloque rien"
says 25 "… ce qu'il a écrit sur stderr est montré à la session" "stderr"
says 25 "il reste fail-open : un échec n'y sort jamais 2" "ne sort jamais 2"
says 25 "… onFailure déclaré, sans effet sur un hook d'arrière-plan" "sans effet sur un hook d'arrière-plan"
says 25 "… il déclare timeout, que la plateforme lui applique" "que la plateforme lui applique"
says 25 "son texte : des faits, jamais un ordre" "jamais un ordre"
says 25 "… jamais au nom de l'utilisateur" "au nom de l'utilisateur"
says 25 "muet hors périmètre comme tout hook" "(M9)"
says 25 "la sortie 0 seule est la règle des hooks de reprise" "vaut pour les hooks de reprise"
says 25 "aucun hook à réveil posé dans un plugin généré : renvoi à la bascule" "(M26)"
cites 25 hook-on-failure hook-async-rewake-field hook-async-rewake-timeout hook-async-rewake-sessionstart \
  hook-async-rewake-wakes hook-wake-text-facts-not-order
says 26 "rien ne lit le transcript" "transcript"
says 26 "rien ne vide le contexte depuis l'intérieur d'une session" "depuis l'intérieur d'une session"
says 26 "/clear reste le geste de l'utilisateur" "gestes de l'utilisateur"
says 26 "ce qui change de session le fait du dehors" "du dehors"
says 26 "une session neuve prend la relève" "prend aussi la relève"
says 26 "… après un /clear de Soon" "après un \`/clear\` de Soon"
says 26 "… ou ouverte par le lanceur" "ouverte par le lanceur"
says 26 "le hook à réveil de plugin-forge" '`hooks/scripts/wake.sh`'
says 26 "… là où le disque dit le travail autonome : phase et accord" "sous un accord valide"
says 26 "… jamais à l'ouverture ordinaire de claude" "ouverture ordinaire"
says 26 "… ni dans un sous-agent, une session claude -p ou du relais" "session du relais"
says 26 "… trois réveils au plus pour un même état" "trois fois au plus"
says 26 "… son texte énonce des faits lus sur le disque" "faits lus sur le disque"
says 26 "la relève : forge.sh takeover" '`forge.sh takeover`'
says 26 "… recontrôle la phase et l'accord" "recontrôle la phase et l'accord"
says 26 "… sans eux, rien ne démarre seul" "rien ne démarre seul"
says 26 "… sans réveil, un mot de Soon suffit" "un mot de Soon suffit"
says 26 "le lanceur" '`scripts/atelier.sh`'
says 26 "… posé sur le poste par atelier-install" '`forge.sh atelier-install`'
says 26 "… une session fait une étape" "une session fait une étape"
says 26 "… step done note la frontière" '`forge.sh step … done`'
says 26 "… le hook Stop pose la marque" '`hooks/scripts/yield.sh`'
says 26 "… jamais avec une tâche d'arrière-plan en cours" "sans tâche d'arrière-plan"
says 26 "… le lanceur ferme la session et en ouvre une neuve" "en ouvre une neuve"
says 26 "le hook Stop ne bloque jamais un arrêt" "ne bloque jamais un arrêt"
says 26 "… et ne dit rien à la session" "n'imprime rien"
says 26 "rien n'est câblé sur SessionEnd" '`SessionEnd`'
ok "… comme hooks/hooks.json de plugin-forge" jq -e '.hooks | has("SessionEnd") | not' "$PLUGIN_ROOT/hooks/hooks.json"
says 26 "le réveil et le lanceur sont ceux de plugin-forge, non d'un plugin généré" "sont ceux de plugin-forge"
# What the rule names exists: the hooks, the launcher, the commands, and the tests of its check.
for file in hooks/scripts/wake.sh hooks/scripts/yield.sh scripts/atelier.sh; do
  ok "M26 nomme $file, qui existe" test -f "$PLUGIN_ROOT/$file"
done
commands=$(bash "$PLUGIN_ROOT/scripts/forge.sh" help 2>/dev/null)
for name in takeover atelier-install handoff relay; do has "M26 nomme forge.sh $name, que l'outil connaît" "$commands" "  $name "; done
ok "… le hook à réveil est câblé sur SessionStart avec asyncRewake" jq -e '
  any(.hooks.SessionStart[].hooks[]; .asyncRewake == true and (.args[0] | endswith("/hooks/scripts/wake.sh"))
    and (.timeout | type == "number") and .onFailure == "continue")' "$PLUGIN_ROOT/hooks/hooks.json"
ok "… le hook de la marque est câblé sur Stop" jq -e '
  any(.hooks.Stop[].hooks[]; .args[0] | endswith("/hooks/scripts/yield.sh"))' "$PLUGIN_ROOT/hooks/hooks.json"
check=$(rule 26 | grep '^- Contrôle : ')
for file in tests/integration/test_handoff.sh tests/integration/test_relay.sh tests/hooks/test_wake.sh tests/hooks/test_yield.sh \
  tests/integration/test_takeover.sh tests/integration/test_atelier.sh; do
  has "M26, contrôle : $file" "$check" "\`$file\`"
  ok "… un test qui existe" test -f "$PLUGIN_ROOT/$file"
done
source=$(rule 26 | grep '^- Source : ')
for words in "besoin changement de session" "lanceur"; do
  has "M26, source : les mots de Soon — « $words »" "$source" "« $words »"
  ok "… une ligne que Soon a dite, au cadrage" grep -qE "^- $words : .* — \\[dit\\] [0-9-]+\$" "$PLUGIN_ROOT/docs/memoire/CADRAGE.md"
done
cites 26 hook-env-session-id hook-env-claudecode hook-exit-2-per-event hook-async-rewake-wakes context-clear-starts-new-session \
  hook-wake-text-facts-not-order hook-sessionstart-not-in-subagent hook-stop-input hook-sessionend-reasons \
  context-bash-tool-session-env hook-env-entrypoint cli-sigterm-ends-session
# Every fact of the change of session is cited by a rule, on a source line: none sits in the
# base unused. The base says the status of each, and the source line follows it (model_errors).
sources=$(grep '^- Source : ' "$MODEL")
for id in hook-async-rewake-field hook-async-rewake-timeout hook-async-rewake-sessionstart hook-async-rewake-wakes \
  hook-wake-text-facts-not-order hook-sessionstart-not-in-subagent hook-env-claudecode hook-env-entrypoint hook-stop-input \
  hook-sessionend-reasons context-bash-tool-session-env context-clear-starts-new-session cli-sigterm-ends-session; do
  has "le fait $id du changement de session est cité par une règle" "$sources" "\`$id\`"
  ok "… et la base le porte" jq -e --arg id "$id" 'any(.[]; .id == $id)' "$FACTS"
done
# The model names no other plugin where a sighting is attributed: « vu sur ce poste ».
has "M26 dit d'où vient ce qui a été vu, sans nommer un autre plugin" "$source" "vu sur ce poste"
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
mutate "fait du réveil cité, absent de la base" "fait cité absent de la base : hook-async-rewake-invente" 's/`hook-async-rewake-field`/`hook-async-rewake-invente`/'
mutate "fait du réveil à vérifier, cité comme acquis" "« hook-async-rewake-wakes » cité comme acquis" 's/`hook-async-rewake-timeout` ; `hook-async-rewake-wakes` \(à vérifier[^)]*\)/`hook-async-rewake-timeout`, `hook-async-rewake-wakes`/'
mutate "fait du lanceur à vérifier, cité sans son secours" "« cli-sigterm-ends-session » à vérifier, cité sans son secours" '/`cli-sigterm-ends-session`/s/ — secours : [^)]*\)/)/g'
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
