#!/usr/bin/env bash
# plugin-forge keeps its own model: no gap, a memory in form, a README Soon can read whole —
# what the plugin does, that it succeeds plugin-plugin, the limits of its guard, how it manages
# the context: the resume hook, the switch at the step boundary, the relay and its cost, the two
# kinds a generated plugin may carry, the session change — the /clear that goes on alone, the
# launcher, what never starts alone, the known limits, the real trial —, what the platform makes
# impossible — and a CHANGELOG that names what the version carries, and what is not published yet.
# What the README names is checked against the disk: a command, an option, a kind of component, a
# hook script, a hook event, a source of SessionStart, a kind of probe, a bound, a fact, the alias
# line and the settings of the launcher, a file it links to. A fact is said « à vérifier » exactly
# when the base says so.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="plugin-forge suit son propre modèle"
isolate
export PLUGIN_FORGE_SKILL_DIRS="$TMP/aucun-skill-installe"

# section <heading line>: of stdin, the section under that heading, up to the next heading of the
# same level or above; a « # » line inside a code block is not a heading.
section() {
  H="$1" awk 'BEGIN { h = ENVIRON["H"]; level = index(h, " ") }
    /^```/ { fence = !fence }
    !fence && inside && /^#+ / && index($0, " ") <= level { exit }
    !fence && $0 == h { inside = 1 }
    inside { print }'
}
# thousands <n>: the number as the README writes it, « 8 000 ».
thousands() { sed -E ':a; s/^([0-9]+)([0-9]{3})/\1 \2/; ta' <<<"$1"; }

same "check : aucun écart au modèle" "$(forge check "$PLUGIN_ROOT" 2>&1)" "aucun écart au modèle"
ok "mémoire en forme" forge memory-check "$PLUGIN_ROOT"
ok "déclencheurs en ordre" forge triggers "$PLUGIN_ROOT"
ok "base de faits en forme" forge facts check

readme=$(<"$PLUGIN_ROOT/README.md")
has "README : succède à plugin-plugin (critère i)" "$readme" 'succède à `plugin-plugin`'
# Soon decided on 2026-12-08 that plugin-forge replaces plugin-plugin in the marketplace soon: the
# README says the decision, no longer that it is still to take.
has "README : plugin-forge remplace plugin-plugin dans la marketplace, décidé par Soon" "$readme" 'remplace `plugin-plugin` dans la marketplace `soon`'
lacks "README : le remplacement n'est plus dit à décider" "$readme" "reste une décision de Soon"
lacks "README : plus rien « à venir »" "$readme" "à venir"
for section in "## Installation" "## Usage" "## Dépendances" "## Sécurité" "## Dépannage" "## Licence"; do
  has "README : section $section" "$readme" $'\n'"$section"$'\n'
done
for skill in new change check release reaudit marketplace; do has "README : /plugin-forge:$skill" "$readme" "/plugin-forge:$skill"; done
has "README : la ligne d'installation" "$readme" "/plugin install plugin-forge@soon"
# plugin-forge takes plugin-plugin's place in the marketplace soon: a machine that had plugin-plugin
# must not keep both, which answer the same requests.
has "README, installation : plugin-plugin désinstallé s'il reste listé" "$(section "## Installation" <<<"$readme")" \
  "claude plugin uninstall plugin-plugin@soon --scope user"
has "README : la mémoire par plugin" "$readme" "docs/memoire/"
has "README : les leçons transverses" "$readme" "LECONS.md"
has "README : ce que la garde refuse" "$readme" "pousser sur \`main\`"
has "README : les limites de la garde" "$readme" "contournement délibéré"
has "README : le secours de l'accord" "$readme" "accord-line"
has "README : le renommage du dépôt" "$readme" "gh repo rename"
words=$(wc -w <"$PLUGIN_ROOT/README.md")
((words >= 400)) && pass "README : un vrai mode d'emploi ($words mots)" || fail "README : un vrai mode d'emploi" "$words mots, 400 au moins"
commands=$(forge help | awk 'NR > 1 { print $1 } END { print "help" }')
unknown=''
while IFS= read -r name; do
  [[ -z $name ]] || grep -qx "$name" <<<"$commands" || unknown+="$name "
done < <(grep -oE 'forge\.sh [a-z][a-z-]+' "$PLUGIN_ROOT/README.md" | awk '{ print $NF }' | sort -u)
same "README : chaque commande forge.sh citée existe" "$unknown" ""

help=$(forge help)
kinds=$(forge kinds)
facts=$(forge facts list)
hooks_json="$PLUGIN_ROOT/hooks/hooks.json"

echo "-- le contexte : le hook de reprise"
# Every hook script and every hook event of the plugin is named, not two of them only.
for script in "$PLUGIN_ROOT"/hooks/scripts/*.sh; do
  has "README : le script de hook ${script##*/}" "$readme" "hooks/scripts/${script##*/}"
done
while IFS= read -r event; do
  has "README : l'événement de hook $event" "$readme" "\`$event\`"
done < <(jq -r '.hooks | keys[]' "$hooks_json")
lacks "README : plus « Deux hooks »" "$readme" "Deux hooks"
has "README : la section du contexte" "$readme" $'\n'"### Le contexte : reprise et bascule"$'\n'
context=$(section "### Le contexte : reprise et bascule" <<<"$readme")
has "README : le hook rend le point de reprise" "$context" "point de reprise"
# The sources the hook is wired on, as hooks.json has them.
while IFS= read -r source; do
  has "README : la source $source de SessionStart" "$context" "\`$source\`"
done < <(jq -r '.hooks.SessionStart[].matcher' "$hooks_json" | tr '|' '\n')
has "README : la consigne au résumé d'une compaction" "$context" "ce que le résumé doit garder"
has "README : le hook se tait ailleurs" "$context" "n'imprime rien"
security=$(section "## Sécurité" <<<"$readme")
has "README, sécurité : le hook de reprise" "$security" "hooks/scripts/resume.sh"
has "README, sécurité : le hook de reprise n'écrit rien" "$security" "n'écrit rien"
has "README, sécurité : le hook de reprise échoue ouvert" "$security" "ne bloque ni une session ni une compaction"

echo "-- le contexte : la bascule et le relais"
has "README : le seuil est la frontière d'étape" "$context" "frontière d'étape"
has "README : un contexte, une étape" "$context" "Un contexte ne fait qu'une étape"
has "README : forge.sh handoff" "$context" '`forge.sh handoff <dossier>`'
has "README : pas de bascule au milieu d'une étape" "$context" "refuse tant qu'une étape est en cours"
has "README : chaque étape à un sous-agent neuf" "$context" "sous-agent neuf"
has "README : la session principale relit, lance la suite et commite" "$context" "relit son travail, lance la suite"
has "README : forge.sh relay et ses options" "$context" '`forge.sh relay <dossier> --budget <dollars par session> -- <options passées à claude>`'
has "README : une session claude -p neuve par étape" "$context" 'une session `claude -p` neuve par étape'
has "README : le relais est une dépense" "$context" "une dépense"
has "README : le relais refuse sans accord valide" "$context" "sans accord valide"
has "README : le relais refuse sans la ligne du cadrage" "$context" "« relais payant"
has "README : le relais annonce son coût maximal" "$context" "coût maximal"
has "README : le relais à blanc" "$context" '`--dry-run`'
has "README : les options de permission viennent de Soon" "$context" "mode Manuel"
has "README : deux sessions sans finir bloquent l'étape" "$context" "Deux sessions de suite"
has "README : la suite ne lance jamais le relais en vrai" "$context" 'faux `claude`'

echo "-- sans AskUserQuestion : l'accord sur le disque décide"
# The rule it replaces — nothing is committed, whatever the approval — is gone under any wording:
# a line that says nothing is committed names the approval that decides it.
old=$(grep -nE "rien n'est commité|ni commité ni poussé" "$PLUGIN_ROOT/README.md" | grep -v "accord valide" | cut -c1-120)
same "README : plus de « rien n'est commité » sans condition" "$old" ""
lacks "README : plus « Sans personne pour répondre »" "$readme" "Sans personne pour répondre"
asking=$(grep -F 'Sans `AskUserQuestion`' "$PLUGIN_ROOT/README.md")
has "README : sans AskUserQuestion, l'accord sur le disque décide" "$asking" "l'accord inscrit sur le disque décide"
has "README : sous accord valide, chaque étape est commitée" "$asking" "commite chaque étape"
has "README : sous accord valide, la branche est poussée" "$asking" "pousse la branche"
has "README : sous accord valide, la pull request du plan" "$asking" "pull request que le plan liste"
has "README : sans accord valide, mode hypothèses" "$asking" "Sans accord valide"
has "README : sans accord valide, rien n'est commité ni poussé" "$asking" "rien n'est commité ni poussé"
has "README : un sous-agent ne commite rien" "$asking" "Un sous-agent ne commite rien"

echo "-- le contexte dans un plugin généré"
# shellcheck source=/dev/null
. "$PLUGIN_ROOT/tests/usage-form.sh"
default_max=$(sed -n 's/^USAGE_DEFAULT_MAX=//p' "$PLUGIN_ROOT/scripts/lib/usage.sh")
output_bytes=$(sed -n 's/^USAGE_OUTPUT_BYTES=//p' "$PLUGIN_ROOT/scripts/lib/usage.sh")
for kind in usage-memory resume; do
  has "forge.sh kinds : la sorte $kind" $'\n'"$kinds" $'\n'"$kind — "
  has "README : forge.sh add … $kind" "$context" "forge.sh add <dossier> $kind <nom>"
done
has "README : la mémoire à l'usage est un choix de l'interview" "$context" "« mémoire à l'usage »"
has "README : la portée de la mémoire à l'usage" "$context" "--scope <user|project>"
has "README : où vit l'état, portée user" "$context" '${XDG_DATA_HOME:-~/.local/share}/<plugin>/<nom>.md'
has "README : où vit l'état, portée project" "$context" '.claude/<plugin>/<nom>.md'
has "README : la borne par défaut de l'état" "$context" "${default_max:-?} lignes par défaut"
has "README : la borne la plus large de l'état" "$context" "$USAGE_MAX_LINES au plus"
has "README : la borne d'une ligne de l'état" "$context" "$USAGE_LINE_BYTES octets par ligne"
has "README : la borne du fichier d'état" "$context" "$(thousands "$USAGE_BYTES") octets en tout"
has "README : le test de forme de l'état" "$context" "tests/usage-form.sh"
has "README : le hook de reprise d'un plugin généré et son skill" "$context" "--skill <skill>"
has "README : la borne du hook de reprise d'un plugin généré" "$context" "$(thousands "${output_bytes:-0}") octets"
has "README : le hook de reprise est refusé sans mémoire à l'usage" "$context" "refusé sans mémoire à l'usage"
has "README : un plugin à geste unique n'en porte aucun" "$context" "geste unique"

echo "-- le changement de session"
# A fresh session is a fresh context too. What Soon does to change session during the autonomous
# work, and what then goes on by itself, has a section of its own, in five parts.
has "README : la section du changement de session" "$readme" $'\n'"### Le changement de session"$'\n'
change=$(section "### Le changement de session" <<<"$readme")
# part <title>: of that section, the part under the « #### » heading of that title.
part() { section "#### $1" <<<"$change"; }
for title in '`/clear` reprend seul' 'Le lanceur — sans même taper `/clear`' "Ce qui ne démarre jamais seul" \
  "Les limites connues" "Ce que l'essai réel a montré"; do
  has "README, changement de session : la partie « $title »" "$change" $'\n'"#### $title"$'\n'
done

# 1. The /clear that goes on alone.
cleared=$(part '`/clear` reprend seul')
has "README, /clear : Soon tape /clear" "$cleared" 'Soon tape `/clear`'
has "README, /clear : un dépôt géré, en phase travail" "$cleared" "phase « travail »"
has "README, /clear : sous un plan approuvé" "$cleared" "plan approuvé"
has "README, /clear : la session neuve se réveille d'elle-même" "$cleared" "se réveille d'elle-même"
has "README, /clear : forge.sh takeover dit où en est le travail" "$cleared" '`forge.sh takeover <dossier>`'
has "README, /clear : aucun message à taper" "$cleared" "aucun message à taper"
has "README, /clear : à tout moment, étape en cours comprise" "$cleared" "étape en cours comprise"

# 2. The launcher: what it is, how it is laid and started, its alias line, its options, what it
# does at a step boundary, what it takes out of the environment, its cap, how it stops.
launcher=$(part 'Le lanceur — sans même taper `/clear`')
atelier="$PLUGIN_ROOT/scripts/atelier.sh"
has "README, lanceur : à la place de claude" "$launcher" 'à la place de `claude`'
has "README, lanceur : jamais depuis une session" "$launcher" "jamais depuis une session"
has "README, lanceur : forge.sh atelier-install" "$launcher" '`forge.sh atelier-install <dossier>`'
has "README, lanceur : le fichier du poste" "$launcher" '`${XDG_DATA_HOME:-~/.local/share}/plugin-forge/atelier`'
has "README, lanceur : ./atelier dans le dépôt du plugin" "$launcher" '`./atelier`'
has "README, lanceur : ./atelier reste hors de git" "$launcher" "hors de git"
# The alias line is the one forge.sh atelier-install prints: the machine's file, which the README
# writes under the default data folder, the home as « ~ ».
ok "forge.sh atelier-install pose le lanceur dans le dossier de données de l'essai" forge atelier-install
alias_line=$(grep -oE "alias atelier='[^']*'" <<<"$OUT" | head -n 1)
# shellcheck disable=SC2088  # the tilde is the README's own: it is compared, never expanded
default_home='~/.local/share/plugin-forge'
alias_line=${alias_line/"$PLUGIN_FORGE_HOME"/$default_home}
same "forge.sh atelier-install donne la ligne d'alias du fichier du poste" "$alias_line" "alias atelier='$default_home/atelier'"
has "README, lanceur : la ligne d'alias, telle que forge.sh atelier-install la donne" "$launcher" $'\n'"${alias_line:-alias introuvable}"$'\n'
has "README, lanceur : l'alias est le geste de Soon" "$launcher" "plugin-forge n'écrit rien dans la configuration du système"
has "README, lanceur : la configuration NixOS" "$launcher" "NixOS"
has "README, lanceur : ses options vont à claude" "$launcher" 'vont à `claude`'
# The options it does not replay when it reopens a session, and those it refuses, as
# scripts/atelier.sh lists them.
replayed=0
while IFS= read -r option; do
  [[ -n $option ]] || continue
  replayed=$((replayed + 1))
  has "README, lanceur : l'option $option n'est pas rejouée" "$launcher" "\`$option\`"
done < <(sed -n 's/^ *\(-c | .*\)) dropping=1 ;;$/\1/p' "$atelier" | tr -d ' ' | tr '|' '\n')
((replayed >= 8)) && pass "scripts/atelier.sh : les options non rejouées ($replayed)" || fail "scripts/atelier.sh : les options non rejouées" "$replayed lue(s), 8 au moins"
for option in -p --print; do
  ok "scripts/atelier.sh refuse l'option $option" grep -qE "\[\[ .*\\\$arg != $option( |$)" "$atelier"
  has "README, lanceur : l'option $option est refusée" "$launcher" "\`$option\`"
done
has "README, lanceur : à la frontière d'étape, une session neuve" "$launcher" "frontière d'étape"
has "README, lanceur : la session neuve prend l'étape suivante" "$launcher" "prend l'étape suivante"
# What the launcher says when it reopens a session, word for word.
said="frontière d'étape — session fermée, session neuve dans"
ok "scripts/atelier.sh dit la session neuve qu'il ouvre" grep -qF "say \"$said " "$atelier"
has "README, lanceur : ce que le lanceur dit à la frontière d'étape" "$launcher" "atelier : $said"
for key in ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN; do
  ok "scripts/atelier.sh retire $key de ses sessions" grep -qE "^unset .*$key( |$)" "$atelier"
  has "README, lanceur : $key retirée de ses sessions" "$launcher" "\`$key\`"
done
has "README, lanceur : ses sessions restent sur l'abonnement" "$launcher" "restent sur l'abonnement"
relaunches=$(sed -n 's/^max=\${PLUGIN_FORGE_ATELIER_MAX:-\([0-9]*\)}$/\1/p' "$atelier")
has "README, lanceur : le plafond de relances par heure" "$launcher" "${relaunches:-?} relances par heure"
has "README, lanceur : quitter la session arrête le lanceur" "$launcher" "le lanceur s'arrête avec elle"
# A setting of the launcher the README names is one scripts/atelier.sh reads.
unknown=''
while IFS= read -r name; do
  [[ -z $name ]] || grep -q "\${$name:-" "$atelier" || unknown+="$name "
done < <(grep -oE 'PLUGIN_FORGE_ATELIER_[A-Z]+' "$PLUGIN_ROOT/README.md" | sort -u)
same "README : chaque réglage du lanceur cité existe" "$unknown" ""
has "README : le réglage du plafond de relances" "$launcher" '`PLUGIN_FORGE_ATELIER_MAX`'
has "README, sécurité : le lanceur" "$security" "scripts/atelier.sh"

# 3. What never starts alone.
never=$(part "Ce qui ne démarre jamais seul")
has "README, jamais seul : une ouverture ordinaire de claude" "$never" 'ouverture ordinaire de `claude`'
has "README, jamais seul : sans accord valide" "$never" "Sans accord valide"
has "README, jamais seul : hors de la phase travail" "$never" "ors de la phase « travail »"
has "README, jamais seul : forge.sh takeover recontrôle la phase et l'accord" "$never" '`forge.sh takeover <dossier>`'
has "README, jamais seul : ni dans un sous-agent" "$never" "sous-agent"
has "README, jamais seul : ni dans une session claude -p" "$never" '`claude -p`'
has "README, jamais seul : ni dans une session du relais" "$never" "session du relais"
# The cap of the wake-up hook, as hooks/scripts/wake.sh has it.
same "wake.sh : trois réveils au plus pour un même état" "$(sed -n 's/^((count < \([0-9]*\))) || exit 0$/\1/p' "$SCRIPTS/wake.sh")" "3"
has "README, jamais seul : trois réveils au plus pour un même état" "$never" "rois réveils au plus pour un même état"
has "README, jamais seul : les gestes interdits le restent" "$never" "es gestes interdits le restent"
has "README, jamais seul : rien que ce que le plan approuvé liste" "$never" "ce que le plan approuvé liste"

# 4. The known limits of the wake-up.
known=$(part "Les limites connues")
report=docs/essais/releve-2026-12-09.md
has "README, limites connues : la session neuve juge" "$known" "a session neuve juge"
has "README, limites connues : un mot de Soon suffit" "$known" "un mot de Soon suffit"
# The versions of Claude Code the behaviours were seen with are those of the trial report.
for seen in 2.1.340 2.1.341; do
  has "README, limites connues : vu avec Claude Code $seen" "$known" "$seen"
  has "compte rendu de l'essai : Claude Code $seen" "$(cat "$PLUGIN_ROOT/$report" 2>/dev/null)" "$seen"
done
has "README, limites connues : SIGTERM ferme une session" "$known" "SIGTERM"
# The delay before SIGKILL, as scripts/atelier.sh has it.
grace=$(sed -n 's/^grace=\${PLUGIN_FORGE_ATELIER_GRACE:-\([0-9]*\)}$/\1/p' "$atelier")
has "README, limites connues : SIGKILL après le délai du lanceur" "$known" "SIGKILL après ${grace:-?} secondes"
has "README, limites connues : comment le réveil s'affiche" "$known" "« Stop hook feedback »"
has "README, limites connues : la question du dossier de confiance" "$known" "« dossier de confiance »"
has "README, limites connues : les hooks veulent le plugin installé et activé" "$known" "installé et activé"
has "README, limites connues : ou chargé par --plugin-dir" "$known" '`--plugin-dir`'
has "README, limites connues : un modèle léger et la méthode" "$known" "modèle léger"
# In this part every name between backticks made of words joined by hyphens is a fact of the base
# that the base says to verify, and the README says so before it names it, on the same line.
wrong='' cited=0
while IFS= read -r line; do
  line=${line//À vérifier/à vérifier}
  while IFS= read -r id; do
    [[ -n $id ]] || continue
    cited=$((cited + 1))
    status=$(awk -v id="$id" '$1 == id { print $3 }' <<<"$facts")
    [[ $status == to-verify ]] || wrong+="$id : la base dit « ${status:-absent} », le README « à vérifier » ; "
    [[ ${line%%"\`$id\`"*} == *"à vérifier"* ]] || wrong+="$id : le README ne le dit pas « à vérifier » ; "
  done < <(grep -oE '`[a-z][a-z0-9]*(-[a-z0-9]+)+`' <<<"$line" | tr -d '`')
done <<<"$known"
same "README, limites connues : chaque fait cité est dans la base, « à vérifier »" "$wrong" ""
((cited >= 3)) && pass "README, limites connues : elles citent leurs faits ($cited)" || fail "README, limites connues : elles citent leurs faits" "$cited cité(s), 3 au moins"
has "README, limites connues : le secours" "$known" "Secours"

# 5. What the real trial showed, and the report it links to.
trial=$(part "Ce que l'essai réel a montré")
has "README, essai réel : le lien vers le compte rendu" "$trial" "]($report)"
[[ -s $PLUGIN_ROOT/$report ]] && pass "le compte rendu de l'essai existe ($report)" || fail "le compte rendu de l'essai existe" "$report absent ou vide"
has "README, essai réel : huit sessions réelles" "$trial" "huit sessions réelles"
has "compte rendu de l'essai : 8 sessions sur 8" "$(cat "$PLUGIN_ROOT/$report" 2>/dev/null)" "8 sur 8"
has "README, essai réel : les six sessions à réveiller l'ont été" "$trial" "six sessions"
has "README, essai réel : les deux ouvertures ordinaires sont restées au repos" "$trial" "deux ouvertures ordinaires"
for name in "Haiku 5.5" "Opus 5.5"; do has "README, essai réel : $name" "$trial" "$name"; done
has "README, essai réel : ce qu'il n'a pas essayé" "$trial" "n'a pas essayé"
# A link of the README to a file of the repository leads to a file that is there.
missing=''
while IFS= read -r target; do
  [[ -z $target || -e $PLUGIN_ROOT/${target%%#*} ]] || missing+="$target "
done < <(grep -oE '\]\([^)]+\)' "$PLUGIN_ROOT/README.md" | sed -E 's/^\]\((.*)\)$/\1/' | grep -vE '^([a-z]+:|#)')
same "README : chaque lien vers un fichier du dépôt mène à un fichier" "$missing" ""

echo "-- le catalogue soon"
has "README : la section du catalogue" "$readme" $'\n'"### Le catalogue \`soon\`"$'\n'
catalogue=$(section "### Le catalogue \`soon\`" <<<"$readme")
for name in market-status market-open market-close market-add market-sync market-remove market-commands; do
  has "README, catalogue : forge.sh $name" "$catalogue" "\`forge.sh $name <copie>"
done
has "README, catalogue : la copie par défaut" "$catalogue" '`$(forge.sh market-home)/claude-plugins`'
has "README, catalogue : jamais la copie de Claude Code" "$catalogue" '`~/.claude/plugins/`'
has "README, catalogue : où vit sa mémoire" "$catalogue" '`${XDG_DATA_HOME:-~/.local/share}/plugin-forge/marketplace/docs/memoire/`'
has "README, catalogue : une seule pull request" "$catalogue" "une seule pull request"
has "README, catalogue : ce qui reste à Soon" "$catalogue" "Les fusions, les archivages de dépôts et les désinstallations restent à Soon"
has "README, sécurité : la garde nomme les deux skills qui ouvrent la marketplace" \
  "$(grep -F 'modifier la marketplace `soon` hors' <<<"$security")" "/plugin-forge:marketplace"

echo "-- ce que la plateforme ne permet pas"
has "README : la section des limites de la plateforme" "$readme" $'\n'"### Ce que la plateforme ne permet pas"$'\n'
limits=$(section "### Ce que la plateforme ne permet pas" <<<"$readme")
has "README : aucune mesure du remplissage du contexte" "$limits" "Aucune mesure du remplissage du contexte"
has "README : ni un hook, ni un skill, ni un script" "$limits" "Ni un hook, ni un skill, ni un script"
has "README : rien ne lance /clear" "$limits" '`/clear`'
has "README : rien ne lance /compact" "$limits" '`/compact`'
has "README : pas de session neuve sans l'utilisateur" "$limits" "sans l'utilisateur"
has "README : contexte neuf, un sous-agent par étape" "$limits" "un sous-agent par étape"
has "README : contexte neuf, une session claude -p" "$limits" 'une session `claude -p` neuve'
has "README : contexte neuf, la compaction de la plateforme" "$limits" "la compaction de la plateforme"
has "README : un sous-agent ne pose pas de question" "$limits" "ne pose pas de question"
has "README : un agent de plugin ne porte pas de hooks" "$limits" "ne porte pas de hooks"
has "README : le secours d'un fait à vérifier" "$limits" "Secours"
for id in context-fill-no-hook-measure context-clear-compact-not-scriptable agent-fresh-context \
  askuserquestion-availability agent-plugin-ignored-fields hook-sessionstart-clear-compact hook-precompact \
  hook-postcompact-input marketplace-force-remove-deleted marketplace-force-remove-effect marketplace-renames-effect; do
  has "README : la limite cite le fait $id" "$limits" "\`$id\`"
done
# In this section every name between backticks made of words joined by hyphens is a fact of the
# base, and the README says of it what the base says: on a line, the facts named before the words
# « à vérifier » are verified, those named after are to verify.
wrong='' cited=0
while IFS= read -r line; do
  line=${line//À vérifier/à vérifier}
  before=${line%%à vérifier*}
  for said in verified to-verify; do
    if [[ $said == verified ]]; then text=$before; else text=${line#"$before"}; fi
    while IFS= read -r id; do
      [[ -n $id ]] || continue
      cited=$((cited + 1))
      status=$(awk -v id="$id" '$1 == id { print $3 }' <<<"$facts")
      [[ $status == "$said" ]] || wrong+="$id : la base dit « ${status:-absent} », le README « $said » ; "
    done < <(grep -oE '`[a-z][a-z0-9]*(-[a-z0-9]+)+`' <<<"$text" | tr -d '`')
  done
done <<<"$limits"
same "README : chaque fait cité par les limites est dans la base, avec son statut" "$wrong" ""
((cited >= 8)) && pass "README : les limites citent leurs faits ($cited)" || fail "README : les limites citent leurs faits" "$cited cité(s), 8 au moins"

echo "-- la base de faits : les sondes de session"
model=$(section "### Le modèle et l'outil" <<<"$readme")
for kind in init-only print-offline help; do
  has "README : la sonde de session $kind" "$model" "\`$kind\`"
  ok "base de faits : une sonde $kind" jq -e --arg k "$kind" 'any(.[]; .probe.command == $k)' "$PLUGIN_ROOT/scripts/facts/facts.json"
done
has "README : une sonde de session ne joint aucun service" "$model" "adresse d'API locale et fermée"
has "README : une sonde de session n'a pas de clé" "$model" "clé factice"
has "README : une sonde de session a son dossier personnel" "$model" "dossier personnel à part"
has "README : un fait sans sonde gratuite reste à vérifier" "$model" "« à vérifier »"
# The commands of the session change are among those the README lists, with the argument their
# help line gives them.
has "forge.sh help liste takeover" $'\n'"$help" $'\n''  takeover <dir> — '
has "forge.sh help liste atelier-install" $'\n'"$help" $'\n''  atelier-install [<dir>] — '
has "README, commandes de l'outil : forge.sh takeover" "$model" '`forge.sh takeover <dossier>`'
has "README, commandes de l'outil : forge.sh atelier-install" "$model" '`forge.sh atelier-install [<dossier>]`'

echo "-- ce que le README et le CHANGELOG citent existe"
# An option given to a forge.sh command, between backticks, is on the help line of that command —
# or, for add, in what forge.sh kinds says of a kind. What follows « -- » is not the command's.
unknown=''
while IFS= read -r span; do
  rest=${span#*forge.sh }
  rest=${rest%\`}
  name=${rest%% *}
  line=$(grep -E "^  $name( |\$)" <<<"$help")
  [[ $name != add ]] || line+=$'\n'$kinds
  for option in $(grep -oE '(^| )--[a-z][a-z-]*' <<<"${rest%% -- *}"); do
    [[ $line =~ (^|[^a-z-])$option($|[^a-z-]) ]] || unknown+="$name $option ; "
  done
done < <(grep -ohE '`[^`]*forge\.sh [a-z][a-z-]+[^`]*`' "$PLUGIN_ROOT/README.md" "$PLUGIN_ROOT/CHANGELOG.md")
same "README et CHANGELOG : chaque option citée sur une commande forge.sh existe" "$unknown" ""
# The measure in tokens is the platform's and moves with its releases: a figure other than the
# budget names the Claude Code version that measured it.
loose=$(sed 's/1 000 tokens//g' "$PLUGIN_ROOT/README.md" "$PLUGIN_ROOT/CHANGELOG.md" | grep -E '[0-9] tokens' | grep -vE 'Claude Code [0-9]+\.[0-9]+\.[0-9]+' | cut -c1-120)
same "README et CHANGELOG : aucun coût en tokens sans la version qui l'a mesuré" "$loose" ""

changelog=$(<"$PLUGIN_ROOT/CHANGELOG.md")
version=$(jq -r .version "$PLUGIN_ROOT/.claude-plugin/plugin.json")
has "CHANGELOG : l'entrée de la version du manifeste" "$changelog" "## [$version]"
# 0.1.0 is plugin-forge's first publication: forge.sh release-prepare dated its entry, which never
# says « non publiée » again.
if grep -qE '^## \[0\.1\.0\] — [0-9]{4}-[0-9]{2}-[0-9]{2}$' <<<"$changelog"; then pass "CHANGELOG : l'entrée 0.1.0, première publication, est datée"
else fail "CHANGELOG : l'entrée 0.1.0, première publication, est datée" "$(grep -F '## [0.1.0]' <<<"$changelog")"; fi
for word in "skills" "garde" "mémoire" "plugin-plugin" "base de faits"; do has "CHANGELOG : dit « $word »" "$changelog" "$word"; done
# The context management is carried by the entry of the manifest's version, not by a new one.
entry=$(V="## [$version]" awk 'index($0, "## [") == 1 { inside = (index($0, ENVIRON["V"]) == 1) } inside' <<<"$changelog")
for word in "hook de reprise" "hooks/scripts/resume.sh" "PreCompact" "frontière d'étape" "forge.sh handoff" "forge.sh relay" \
  "relais payant" "AskUserQuestion" "usage-memory" "resume" "mémoire à l'usage" "init-only" "print-offline"; do
  has "CHANGELOG, entrée $version : dit « $word »" "$entry" "$word"
done
unknown=''
while IFS= read -r name; do
  [[ -z $name ]] || grep -qx "$name" <<<"$commands" || unknown+="$name "
done < <(grep -oE 'forge\.sh [a-z][a-z-]+' "$PLUGIN_ROOT/CHANGELOG.md" | awk '{ print $NF }' | sort -u)
same "CHANGELOG : chaque commande forge.sh citée existe" "$unknown" ""
# The rules of the model, as docs/MODELE.md numbers them today.
last=$(grep -oE '^### M[0-9]+\.' "$PLUGIN_ROOT/docs/MODELE.md" | tail -n 1 | tr -dc 0-9)
same "CHANGELOG : les règles du modèle, de M1 à M$last" "$(grep -oE 'M1 à M[0-9]+' <<<"$changelog" | sort -u)" "M1 à M$last"
# The session change is not in 0.1.0, which is published: the CHANGELOG carries it above that
# entry, and under no version ahead of the manifest's — this change does not raise the version.
same "CHANGELOG : aucune version au-dessus de celle du manifeste" "$(grep -oE '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' <<<"$changelog" | head -n 1)" "## [$version]"
novelty=$(awk 'index($0, "## [0.1.0]") == 1 { exit } { print }' <<<"$changelog")
published=$(awk 'index($0, "## [0.1.0]") == 1 { inside = 1 } inside' <<<"$changelog")
for word in "changement de session" "forge.sh takeover" "forge.sh atelier-install" "hooks/scripts/wake.sh" "hooks/scripts/yield.sh" \
  "scripts/atelier.sh" '`/clear`' "lanceur" "M26" "base de faits" "docs/PARCOURS.md" "$report" "dernière étape"; do
  has "CHANGELOG, au-dessus de l'entrée 0.1.0 : dit « $word »" "$novelty" "$word"
done
for word in "forge.sh takeover" "forge.sh atelier-install" "hooks/scripts/wake.sh"; do
  lacks "CHANGELOG, entrée 0.1.0, publiée : ne dit pas « $word »" "$published" "$word"
done

if command -v claude >/dev/null 2>&1; then
  ok "validation stricte verte (critère f)" claude plugin validate "$PLUGIN_ROOT" --strict
  lacks "validation : le README n'est plus jugé trop court" "$OUT" "README_TRIVIAL"
  ok "coût en contexte sous 1 000 tokens (critère f)" forge cost "$PLUGIN_ROOT"
else
  skip "validation stricte et coût" "claude introuvable"
fi
finish
