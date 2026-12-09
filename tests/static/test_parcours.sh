#!/usr/bin/env bash
# The three rules that the skills new and change, docs/PARCOURS.md and docs/QUESTIONS.md carry for
# a work that outlives its context.
# Rule A, the guard's rule — without AskUserQuestion the approval on the disk decides: under a
# valid approval a session that cannot ask goes on, commits each step, pushes the branch and opens
# the pull request the plan lists; without one, hypotheses mode, nothing committed, nothing
# pushed; a subagent commits nothing in both cases. The rule it replaces — without
# AskUserQuestion nothing is committed, whatever the approval — is gone.
# Rule B, the switch — one context, one step: forge.sh handoff gives the brief at the step
# boundary, a fresh subagent does the step, the main session commits; no measure of the fill, the
# resume hook, the relay as a spend.
# Rule C, the session change — a fresh session is a fresh context too: woken up after a /clear of
# Soon's or opened by the launcher, it starts with forge.sh takeover and follows its brief; the
# command refuses outside the phase « travail » and without a valid approval, and then nothing
# starts alone; without the launcher the work goes on with a subagent per step and never stops to
# ask for a /clear, which Soon may type at any moment — the work goes on alone; under the
# launcher, where the boundary line of step done says so, the session commits the step, then ends
# its turn, the first step after the approval going to a subagent as usual; forge.sh
# atelier-install lays the launcher once the approval is valid, never before. A sentence against
# the model — a session that asks for a /clear, or that runs one — is caught in any wording.
# The wording is pinned by short key phrases, not by paragraphs: each is read where the rule must
# stand, case-blind, whatever the line breaks. The checks are proved on copies of the four files:
# an old sentence put back, a rule cut, a sentence against the model, a command or an option the
# tool does not have.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="règles du parcours : gestes sous accord valide, un contexte par étape, changement de session"
isolate

SKILLS=(skills/new/SKILL.md skills/change/SKILL.md)
PARCOURS=docs/PARCOURS.md
QUESTIONS=docs/QUESTIONS.md
FILES=("${SKILLS[@]}" "$PARCOURS" "$QUESTIONS")
# The always-on cost comes from the descriptions of the skills: these rules go into the bodies of
# the skills and into docs/, never into a description. The measure in tokens is the platform's
# and moves with its releases — the same text weighed 606 tokens under Claude Code 2.1.337 and
# 636 under 2.1.339 —, so what is pinned is the text itself: the bytes of the five descriptions
# before these rules. The budget and the alert stay the model's, whatever the release.
DESCRIPTIONS_BEFORE=1626
PINNED=(new change check release reaudit)
# A skill that came after these rules is pinned on its own text, the bytes of its description as
# written; a skill without a pin is a defect, so no description joins the cost unseen.
declare -A DESCRIPTION_ADDED=([marketplace]=306)

# The commands the tool lists, each with its options on its help line.
help=$(forge help 2>/dev/null)
commands=$(awk 'NR > 1 { print $1 } END { print "help" }' <<<"$help")
[[ $commands == *handoff* ]] && pass "forge.sh help liste ses commandes" || fail "forge.sh help liste ses commandes" "${help:0:200}"

# flat: stdin on one line, blanks squeezed — a key phrase holds across a line break.
flat() { tr -s '[:space:]' ' '; }
# section <heading line>: of stdin, the section under that heading, up to the next heading of the
# same level or above; a « # » line inside a code block is not a heading.
section() {
  H="$1" awk 'BEGIN { h = ENVIRON["H"]; level = index(h, " ") }
    /^```/ { fence = !fence }
    !fence && inside && /^#+ / && index($0, " ") <= level { exit }
    !fence && $0 == h { inside = 1 }
    inside { print }'
}
# key_rule <title>: of stdin — a skill —, the numbered rule of « ## Key rules », the first
# section, whose bold title starts with <title>.
key_rule() {
  T="**$1" awk '/^## / { n++ }
    n == 1 && /^[0-9]+\. / { rule = $0; sub(/^[0-9]+\. /, "", rule); if (index(rule, ENVIRON["T"]) == 1) print }'
}
# want <where> <what> <text> <ERE>: a defect unless the text says the key phrase.
want() { grep -qiE -- "$4" <<<"$3" || printf '%s : %s — attendu : %s\n' "$1" "$2" "$4"; }
# gone <where> <what> <text> <phrase>: a defect when the text still says the phrase.
gone() { ! grep -qiF -- "$4" <<<"$3" || printf '%s : %s — reste : %s\n' "$1" "$2" "$4"; }

# rule_a <where> <text>: rule A where it must stand — the approval read on the disk, its two
# cases, the subagent clause.
rule_a() {
  local where=$1 text
  text=$(flat <<<"$2")
  if [[ -z ${text// /} ]]; then echo "$where : règle A absente — « Without AskUserQuestion » introuvable"; return; fi
  want "$where" "règle A, l'accord se lit sur le disque" "$text" 'forge\.sh accord'
  want "$where" "règle A, sous accord valide" "$text" 'valid approval'
  want "$where" "règle A, sous accord valide chaque étape est commitée" "$text" 'commits? each step'
  want "$where" "règle A, sous accord valide la branche est poussée" "$text" 'push(es)? the branch'
  want "$where" "règle A, sous accord valide la PR que le plan liste est ouverte" "$text" 'pull request the plan lists'
  want "$where" "règle A, jamais d'accord demandé, supposé ni écrit" "$text" 'never asks?, assumes? or writes? an approval'
  want "$where" "règle A, sans accord valide" "$text" '(no|without a) valid approval'
  want "$where" "règle A, sans accord valide : mode hypothèses" "$text" 'hypotheses mode'
  want "$where" "règle A, sans accord valide rien n'est commité ni poussé" "$text" 'commits? nothing(,| and) push(es)? nothing'
  want "$where" "règle A, un sous-agent ne commite rien dans les deux cas" "$text" 'subagent commits nothing in both cases'
  want "$where" "règle A, la session principale commite" "$text" 'main session'
}

# old_rule <where> <file>: the rule that is gone, in any wording — a line that says what happens
# without AskUserQuestion, ties it to the hypotheses or to « nothing is committed », and leaves
# out the case of the valid approval. The subagent clause, which holds in both cases, is no trace
# of it.
old_rule() {
  local line rest
  while IFS= read -r line; do
    rest=${line//[Ss]ubagent commits nothing/}
    grep -qiE 'hypothes[ei]s|commits? nothing|nothing is committed' <<<"$rest" || continue
    if grep -qiE 'commits? nothing|nothing is committed' <<<"$rest"; then
      ! { grep -qi 'valid approval' <<<"$rest" && grep -qiE 'commits? each step' <<<"$rest"; } || continue
    else
      ! grep -qi 'valid approval' <<<"$rest" || continue
    fi
    printf "%s : l'ancienne règle, sans condition — une ligne lie l'absence d'AskUserQuestion au mode hypothèses sans le cas de l'accord valide : %s\n" "$1" "${line:0:100}"
  done < <(grep -iE '(without|no) `?AskUserQuestion|AskUserQuestion`? is not there' "$2")
}

# rule_c <where> <text>: rule C as a skill and the path both state it, on one line — the takeover
# of a session that wakes up, nothing starting alone where the command refuses, the /clear that
# goes on alone, the launcher's « commit, then end the turn » and its first step, the launcher
# laid once the approval is valid.
rule_c() {
  local where=$1 text=$2
  want "$where" "règle C, la relève : forge.sh takeover d'abord" "$text" 'forge\.sh takeover <dir>'
  want "$where" "règle C, la relève : une session réveillée après un /clear" "$text" '(woken up|wakes up)[^.]{0,80}after a `/clear`|after a `/clear`[^.]{0,120}(woken up|wakes up)'
  want "$where" "règle C, la relève : ou ouverte par le lanceur" "$text" 'opened by the launcher'
  want "$where" "règle C, la relève : la session suit sa consigne" "$text" 'follows its brief'
  want "$where" "règle C, la relève : elle fait cette étape elle-même" "$text" 'that one step,? itself'
  want "$where" "règle C, hors de la phase travail ou sans accord valide la relève refuse" "$text" '`(forge\.sh )?takeover( <dir>)?`[^.]{0,80}refuses'
  want "$where" "règle C, hors de la phase travail ou sans accord valide : la phase" "$text" 'phase (other than )?« travail »'
  want "$where" "règle C, hors de la phase travail ou sans accord valide : l'accord" "$text" '(no|without a) valid approval'
  want "$where" "règle C, hors de la phase travail ou sans accord valide rien ne démarre seul" "$text" 'nothing starts alone'
  want "$where" "règle C, hors de la phase travail ou sans accord valide la session le dit à Soon" "$text" '(tell|says? so to) Soon'
  want "$where" "règle C, le /clear : le travail ne s'arrête jamais pour en demander un" "$text" 'never stops? to ask for a `/clear`'
  want "$where" "règle C, le /clear : Soon le tape quand il veut" "$text" 'Soon may type'
  want "$where" "règle C, le /clear : le travail continue seul" "$text" 'the work goes on alone'
  want "$where" "règle C, sous le lanceur : la ligne de frontière de step done le dit" "$text" 'boundary line of `forge\.sh step <dir> done <n>` says « sous le lanceur »'
  want "$where" "règle C, sous le lanceur : commiter l'étape, puis finir le tour" "$text" 'commit the step, then end the turn'
  want "$where" "règle C, sous le lanceur : ni autre commande ni sous-agent" "$text" 'no other command, no subagent'
  want "$where" "règle C, la première étape sous le lanceur va à un sous-agent" "$text" 'first (step|boundary) after the approval'
  want "$where" "règle C, le lanceur posé après l'accord : forge.sh atelier-install" "$text" 'forge\.sh atelier-install <dir>'
  want "$where" "règle C, le lanceur posé après l'accord : une fois l'accord valide" "$text" 'once the approval is valid'
}

# against_model <where> <file>: a sentence against the model (M26), in any wording. The autonomous
# work never stops to ask for a /clear, and nothing inside a session runs one: a clause — up to a
# full stop, a semicolon or a colon — that ties a verb of asking to a /clear, or a verb of running
# to a /clear or a /compact, in either order, must carry its negation. What Soon does is no trace
# of it: Soon types a /clear, nobody asks him for one.
against_model() {
  local clause
  local asking='(ask(s|ed|ing)?|requests?|requested|prompts?|prompted|invites?|invited|reminds?|reminded|waits?|waiting)'
  local running='(runs?|ran|running|launch(es|ed|ing)?|triggers?|triggered|sends?|sent|issues?|issued|executes?|executed|calls?|called)'
  while IFS= read -r clause; do
    grep -qiE "\b(never|not|no|nor|cannot|can't|don't|doesn't)\b" <<<"$clause" \
      || printf '%s : contre le modèle — une phrase fait demander un /clear, que le travail autonome ne demande jamais : %s\n' "$1" "${clause:0:100}"
  done < <(flat <"$2" | grep -oiE "[^.;:]*(\b$asking\b[^.;:]*/clear|/clear[^.;:]*\b$asking\b)[^.;:]*")
  while IFS= read -r clause; do
    grep -qiE "\b(never|not|no|nor|nothing|neither|cannot|can't|don't|doesn't)\b" <<<"$clause" \
      || printf '%s : contre le modèle — une phrase fait lancer /clear ou /compact depuis une session, ce que rien ne peut : %s\n' "$1" "${clause:0:100}"
  done < <(flat <"$2" | grep -oiE "[^.;:]*(\b$running\b[^.;:]*/(clear|compact)|/(clear|compact)[^.;:]*\b$running\b)[^.;:]*")
}

# cited <where> <file>: every forge.sh command the file names exists, and the commands of the
# switch and of the session change — handoff, relay, resume, takeover, atelier-install — get only
# the options their help line gives; what follows « -- » goes to claude.
cited() {
  local name span opt unknown=''
  while IFS= read -r name; do
    [[ -z $name ]] || grep -qx -- "$name" <<<"$commands" || unknown+="$name "
  done < <(grep -oE 'forge\.sh"? [a-z][a-z-]+' "$2" | awk '{ print $NF }' | sort -u)
  [[ -z $unknown ]] || echo "$1 : commande forge.sh citée que l'outil n'a pas : $unknown"
  while IFS= read -r span; do
    name=${span#forge.sh } name=${name%% *}
    span=${span%% -- *}
    while IFS= read -r opt; do
      [[ -z $opt ]] || grep -E "^  $name " <<<"$help" | grep -qF -- "$opt" \
        || echo "$1 : commande forge.sh $name : option $opt que l'outil n'a pas"
    done < <(grep -oE -- '--[a-z][a-z-]*' <<<"$span" | sort -u)
  done < <(grep -oE 'forge\.sh (handoff|relay|resume|takeover|atelier-install)[^`#]*' "$2")
}

# rules_errors <root>: one line per defect, « <file> : <defect> »; nothing when the four files of
# <root> carry the three rules, the old one is gone and no sentence goes against the model.
rules_errors() {
  local root=$1 rel text part four quote
  for rel in "${FILES[@]}"; do
    if [[ ! -f $root/$rel ]]; then echo "$rel : règle A absente — fichier introuvable"; continue; fi
    cited "$rel" "$root/$rel"
    old_rule "$rel" "$root/$rel"
    against_model "$rel" "$root/$rel"
  done

  # The skills: both rules among the key rules, short, the detail in PARCOURS.md.
  for rel in "${SKILLS[@]}"; do
    [[ -f $root/$rel ]] || continue
    text=$(<"$root/$rel")
    gone "$rel" "l'ancienne règle, sans condition" "$(flat <<<"$text")" 'generate, commit nothing and push nothing'
    part=$(key_rule 'Without `AskUserQuestion`' <<<"$text")
    rule_a "$rel" "$part"
    [[ -z $part ]] || want "$rel" "règle A, renvoie à PARCOURS.md pour le détail" "$part" 'PARCOURS\.md'
    part=$(key_rule 'One context, one step' <<<"$text" | flat)
    if [[ -z ${part// /} ]]; then echo "$rel : règle B absente — règle clé « One context, one step » introuvable"; continue; fi
    want "$rel" "règle B, la consigne à la frontière d'étape" "$part" 'forge\.sh handoff'
    want "$rel" "règle B, un sous-agent neuf par étape" "$part" 'fresh subagent'
    want "$rel" "règle B, la session principale relit et commite" "$part" 'main session'
    want "$rel" "règle B, renvoie à PARCOURS.md pour le détail" "$part" 'PARCOURS\.md'
    # Rule C: the same key rule says the session change, and the first key rule — where a session
    # starts again — names the takeover of a session that was woken up.
    rule_c "$rel" "$part"
    part=$(key_rule 'The disk is the authority' <<<"$text" | flat)
    want "$rel" "règle C, règle clé « The disk is the authority » : une session réveillée commence par la relève" "$part" '(woken up|wakes up)[^.]{0,120}forge\.sh takeover <dir>'
    part=$(section '## The path, in short' <<<"$text" | flat)
    want "$rel" "règle C, le lanceur posé après l'accord : parmi les gestes du travail" "$part" '\*\*Work\*\*.*forge\.sh atelier-install <dir>'
  done

  # PARCOURS.md: the approval (section 3) points to both cases; the autonomous work (section 4)
  # states rule A and rule B; its head and the inventory say the hook gives the resume point.
  rel=$PARCOURS
  if [[ -f $root/$rel ]]; then
    text=$(<"$root/$rel")
    part=$(flat <<<"$text")
    gone "$rel" "l'ancienne règle, sans condition (section 3)" "$part" 'none is assumed — hypotheses mode, section 4'
    gone "$rel" "l'ancienne règle, sans condition (mode hypothèses)" "$part" '`claude -p` — or without a valid approval'
    gone "$rel" "l'ancienne règle, des sous-agents au choix" "$part" 'may go to subagents'
    part=$(section '## 3. Un seul accord' <<<"$text" | grep -F 'Without `AskUserQuestion`' | flat)
    if [[ -z ${part// /} ]]; then echo "$rel : règle A absente de la section 3 — « Without \`AskUserQuestion\` » introuvable"
    else
      want "$rel" "règle A, section 3 : aucun accord demandé" "$part" 'no approval is asked'
      want "$rel" "règle A, section 3 : sous accord valide" "$part" 'valid approval'
      want "$rel" "règle A, section 3 : sinon mode hypothèses" "$part" 'hypotheses mode'
      want "$rel" "règle A, section 3 : renvoie à la section 4" "$part" 'section 4'
    fi
    four=$(section '## 4. Travail autonome' <<<"$text")
    part=$(section '### Without `AskUserQuestion`' <<<"$four")
    rule_a "$rel" "$part"
    if [[ -n $part ]]; then
      part=$(flat <<<"$part")
      want "$rel" "règle A, les gestes interdits restent refusés" "$part" 'stay refused'
      want "$rel" "règle A, la session principale relit, lance la suite, clôt l'étape et commite" "$part" 'marks the step done and commits'
    fi
    part=$(section '### Hypotheses mode' <<<"$four" | flat)
    want "$rel" "règle A, mode hypothèses : sans accord valide" "$part" 'without a valid approval'
    want "$rel" "règle A, mode hypothèses : aucun dépôt créé" "$part" 'no repository is created'
    want "$rel" "règle A, mode hypothèses : le bilan dit l'accord à demander" "$part" 'approval is still to be asked'
    part=$(section '### One context, one step' <<<"$four" | flat)
    if [[ -z ${part// /} ]]; then echo "$rel : règle B absente — « ### One context, one step » introuvable en section 4"
    else
      want "$rel" "règle B, la consigne de forge.sh handoff" "$part" 'forge\.sh handoff <dir>'
      want "$rel" "règle B, à la frontière d'étape" "$part" 'step boundary'
      want "$rel" "règle B, pas de bascule au milieu d'une étape" "$part" 'refuses while a step is in progress'
      want "$rel" "règle B, un sous-agent neuf" "$part" 'fresh subagent'
      want "$rel" "règle B, une étape à la fois" "$part" 'one step at a time'
      want "$rel" "règle B, le sous-agent ne commite rien" "$part" 'commits nothing'
      want "$rel" "règle B, la session principale relit" "$part" 'main session'
      want "$rel" "règle B, la session principale clôt l'étape" "$part" 'forge\.sh step <dir> done <n>'
      want "$rel" "règle B, la session principale commite" "$part" 'and commits'
      want "$rel" "règle B, aucune mesure du remplissage" "$part" 'no measure of the context fill'
      want "$rel" "règle B, /clear ne se lance pas d'une session" "$part" '`/clear`'
      want "$rel" "règle B, /compact ne se lance pas d'une session" "$part" '`/compact`'
      want "$rel" "règle B, le hook de reprise" "$part" 'resume\.sh'
      want "$rel" "règle B, le point de reprise injecté" "$part" 'resume point'
      want "$rel" "règle B, rien n'est redemandé" "$part" 'asks? nothing again'
      want "$rel" "règle B, le relais et son plafond" "$part" 'forge\.sh relay <dir> --budget'
      want "$rel" "règle B, le relais : une session claude -p par étape" "$part" 'claude -p'
      want "$rel" "règle B, le relais est une dépense" "$part" 'a spend'
      want "$rel" "règle B, le relais sur demande de Soon seulement" "$part" 'only when Soon asks'
      want "$rel" "règle B, le relais et la ligne du cadrage" "$part" 'relais payant'
      want "$rel" "règle B, sans outil de sous-agent" "$part" 'does the step itself'
      # Rule C, in the same section: what the skills say, and the detail they point to.
      rule_c "$rel" "$part"
      want "$rel" "règle C, la relève : étape en cours comprise" "$part" 'a step in progress included'
      want "$rel" "règle C, la relève : le hook de réveil" "$part" 'wake\.sh'
      want "$rel" "règle C, la relève : le réveil n'est pas un message de Soon" "$part" 'not a message from Soon'
      want "$rel" "règle C, la relève : le réveil énonce des faits lus sur le disque" "$part" 'facts read on the disk'
      want "$rel" "règle C, la relève : un mot à Soon, en français, deux lignes au plus" "$part" 'a word to Soon in French, two lines at most'
      want "$rel" "règle C, la relève : aucune confirmation demandée" "$part" 'no confirmation asked'
      want "$rel" "règle C, la relève : une étape en cours est reprise, pas recommencée" "$part" 'resumed, not started again'
      want "$rel" "règle C, la relève : l'étape est marquée faite et commitée sous l'accord valide" "$part" 'marks the step done and commits under the valid approval'
      want "$rel" "règle C, la relève : l'accord couvre le travail autonome quelle que soit la session" "$part" 'covers the autonomous work whatever the session'
      want "$rel" "règle C, hors de la phase travail ou sans accord valide : sortie 2" "$part" 'refuses \(exit 2\) outside the phase « travail » and without a valid approval'
      want "$rel" "règle C, une ouverture ordinaire de claude ne réveille rien" "$part" 'ordinary opening of `claude` wakes nothing'
      want "$rel" "règle C, une ouverture ordinaire : le mot de Soon décide" "$part" "Soon's word decides"
      want "$rel" "règle C, jamais réveillés : sous-agent, session claude -p, session du relais" "$part" 'a subagent, a `claude -p` session and a session of the relay are never woken up'
      want "$rel" "règle C, trois réveils au plus pour un même état" "$part" 'three wake-ups at most'
      want "$rel" "règle C, le /clear : sans lanceur la session réveillée redevient la session principale" "$part" 'is the main session again'
      want "$rel" "règle C, le /clear : chaque étape suivante va à un sous-agent neuf" "$part" 'each following step to a fresh subagent'
      want "$rel" "règle C, sous le lanceur : une session fait une étape" "$part" 'one session does one step'
      want "$rel" "règle C, sous le lanceur : la session porte PLUGIN_FORGE_ATELIER" "$part" 'PLUGIN_FORGE_ATELIER'
      want "$rel" "règle C, sous le lanceur : le hook Stop pose la marque" "$part" 'Stop hook `yield\.sh` lays the mark'
      want "$rel" "règle C, sous le lanceur : le lanceur ferme la session et en ouvre une neuve" "$part" 'closes the session and opens a fresh one'
      want "$rel" "règle C, la première étape sous le lanceur va à un sous-agent, comme d'habitude" "$part" 'gives the first step to a subagent as usual'
      want "$rel" "règle C, la première étape sous le lanceur : la chaîne part du premier step done" "$part" 'first `step done`'
      want "$rel" "règle C, sous le lanceur : jamais de fin de tour sur un travail non commité" "$part" 'uncommitted work outside `docs/memoire/`'
      want "$rel" "règle C, sous le lanceur : ni tant qu'une tâche d'arrière-plan tourne" "$part" 'background task'
      want "$rel" "règle C, sous le lanceur : la marque n'est alors pas posée" "$part" 'the mark is not laid'
      want "$rel" "règle C, sous le lanceur : sans la ligne, la session ne finit pas son tour" "$part" 'does not end its turn'
      want "$rel" "règle C, le lanceur posé après l'accord : jamais avant" "$part" 'never before the approval'
      want "$rel" "règle C, le lanceur posé après l'accord : il écrit hors de docs/memoire/" "$part" 'writes outside `docs/memoire/`'
      want "$rel" "règle C, le lanceur : lancé par Soon depuis un terminal, à la place de claude" "$part" 'from a terminal, in place of `claude`'
      want "$rel" "règle C, le lanceur : jamais depuis une session" "$part" 'never from inside a session'
      want "$rel" "règle C, le lanceur : hors de git" "$part" 'kept out of git'
      want "$rel" "règle C, le lanceur : une ligne en français à Soon, sans s'arrêter" "$part" 'one French line'
      want "$rel" "règle C, le lanceur : le travail ne s'arrête pas pour lui" "$part" 'do not stop for it'
      want "$rel" "règle C, le lanceur : l'alias est le geste de Soon" "$part" "alias is Soon's gesture"
      want "$rel" "règle C, le lanceur : rien n'est écrit dans la configuration du système" "$part" 'writes nothing in the system configuration'
    fi
    part=$(section '### Before the first step' <<<"$four" | flat)
    want "$rel" "règle C, le lanceur posé après l'accord : parmi les gestes d'avant la première étape" "$part" 'forge\.sh atelier-install <dir>'
    want "$rel" "règle C, le lanceur posé après l'accord : sous accord valide seulement" "$part" 'valid approval'
    part=$(section '### Each step: red, green, one commit' <<<"$four" | flat)
    want "$rel" "règle C, la relève : la session qui a pris la relève fait l'étape en entier" "$part" 'session that took over'
    part=$(section '### Without `AskUserQuestion`' <<<"$four" | flat)
    want "$rel" "règle C, la relève : une session réveillée poursuit sous accord valide" "$part" 'wake-up'
    part=$(section '## 5. Bilan' <<<"$text" | flat)
    want "$rel" "règle C, bilan : ce que dit l'inventaire du lanceur" "$part" 'forge\.sh inventory <dir>'
    want "$rel" "règle C, bilan : la ligne pour ouvrir Claude avec le lanceur" "$part" 'open Claude with it'
    want "$rel" "règle C, bilan : la ligne d'alias" "$part" 'alias line'
    want "$rel" "règle C, bilan : telles que forge.sh atelier-install les donne" "$part" 'forge\.sh atelier-install <dir>'
    part=$(awk '/^## / { exit } { print }' <<<"$text" | flat)
    want "$rel" "règle B, en tête : le hook de reprise" "$part" 'resume\.sh'
    want "$rel" "règle B, en tête : le point de reprise" "$part" 'resume point'
    want "$rel" "règle B, en tête : pour une session neuve" "$part" 'fresh session'
    want "$rel" "règle C, en tête : un /clear de Soon suffit" "$part" "a \`/clear\` of Soon's is enough"
    want "$rel" "règle C, en tête : le hook de réveil met la session neuve au travail" "$part" 'wake\.sh'
    want "$rel" "règle C, en tête : elle commence par la relève" "$part" 'forge\.sh takeover <dir>'
    want "$rel" "règle C, en tête : sous accord valide" "$part" 'valid approval'
    part=$(section '## 0. Inventory, without a question' <<<"$text" | flat)
    want "$rel" "règle B, inventaire : le hook de reprise" "$part" 'resume\.sh'
    want "$rel" "règle B, inventaire : le point de reprise" "$part" 'resume point'
    want "$rel" "règle C, inventaire : une session réveillée commence par la relève" "$part" 'forge\.sh takeover <dir>'
    want "$rel" "règle C, inventaire : le lanceur du poste" "$part" 'launcher of the machine'
    for quote in "« lanceur : absent »" "« lanceur : à jour »" "« lanceur : périmé »"; do
      want "$rel" "règle C, inventaire : la ligne $quote" "$part" "$quote"
    done
  fi

  # QUESTIONS.md: what a session does when nobody answers.
  rel=$QUESTIONS
  if [[ -f $root/$rel ]]; then
    text=$(<"$root/$rel")
    gone "$rel" "l'ancienne règle, sans condition" "$(flat <<<"$text")" 'Then: take the recommended values as hypotheses'
    part=$(section '## Without AskUserQuestion' <<<"$text")
    rule_a "$rel" "$part"
    if [[ -n $part ]]; then
      part=$(flat <<<"$part")
      want "$rel" "règle A, les gestes interdits restent refusés" "$part" 'stay refused'
      want "$rel" "règle A, la session principale relit, lance la suite, clôt l'étape et commite" "$part" 'marks the step done and commits'
      want "$rel" "règle A, sans accord valide aucun dépôt créé" "$part" 'no repository created'
      want "$rel" "règle A, une réponse absente n'est jamais un « Oui »" "$part" 'Never treat a missing answer as a « Oui »'
    fi
  fi
}

# 1. The four files as they are.
errors=$(rules_errors "$PLUGIN_ROOT")
# verdict <label> <file> <kind of defect>
verdict() {
  local found
  found=$(grep -F -- "$2 : $3" <<<"$errors")
  if [[ -z $found ]]; then pass "$2 : $1"; else fail "$2 : $1" "$found"; fi
}
for rel in "${FILES[@]}"; do
  verdict "règle A — sans AskUserQuestion, l'accord sur le disque décide" "$rel" "règle A"
  [[ $rel == "$QUESTIONS" ]] || verdict "règle B — un contexte, une étape" "$rel" "règle B"
  [[ $rel == "$QUESTIONS" ]] || verdict "règle C — le changement de session : la relève, le /clear qui reprend seul, le lanceur" "$rel" "règle C"
  verdict "l'ancienne règle, sans condition, a disparu" "$rel" "l'ancienne règle"
  verdict "aucune phrase contre le modèle : ni /clear demandé, ni /clear lancé d'une session" "$rel" "contre le modèle"
  verdict "chaque commande forge.sh citée existe, avec ses options" "$rel" "commande forge.sh"
done
same "aucun autre défaut" "$(grep -vE " : (règle [ABC]|l'ancienne règle|contre le modèle|commande forge\.sh)" <<<"$errors")" ""

# The lines of the tool that the path quotes are the tool's, word for word: read in the code, then
# in the path. A line the tool rewords is a line the path must reword.
quoted() { # <label> <code file> <line of the tool>
  if grep -qF -- "$3" "$PLUGIN_ROOT/$2" 2>/dev/null && grep -qF -- "$3" "$PLUGIN_ROOT/$PARCOURS" 2>/dev/null; then pass "le parcours cite l'outil mot pour mot : $1"
  else fail "le parcours cite l'outil mot pour mot : $1" "« $3 » attendu dans $2 et dans $PARCOURS"; fi
}
quoted "la frontière d'étape sous le lanceur" scripts/lib/handoff.sh "sous le lanceur, commiter l'étape, puis finir le tour"
quoted "la frontière d'étape sans lanceur" scripts/lib/handoff.sh "après un /clear de Soon, à tout moment, le travail continue seul"
quoted "le lanceur absent, à l'inventaire" scripts/lib/atelier.sh "lanceur : absent"
quoted "le lanceur à jour, à l'inventaire" scripts/lib/atelier.sh "lanceur : à jour"
quoted "le lanceur périmé, à l'inventaire" scripts/lib/atelier.sh "lanceur : périmé"

# 2. The checks bite: each falsified copy is refused, by the name of its defect.
copy=$TMP/copie
fresh_copy() {
  local rel
  rm -rf "$copy"
  for rel in "${FILES[@]}"; do
    mkdir -p "$copy/$(dirname "$rel")"
    cp "$PLUGIN_ROOT/$rel" "$copy/$rel" 2>/dev/null
  done
}
# refused <label> <file> <defect>: the copy carries that defect of that file.
refused() {
  local found
  if cmp -s "$PLUGIN_ROOT/$2" "$copy/$2"; then fail "copie faussée refusée : $1" "la copie de $2 n'a pas changé"; return; fi
  found=$(rules_errors "$copy")
  if [[ $found == *"$2 : $3"* ]]; then pass "copie faussée refusée : $1"
  else fail "copie faussée refusée : $1" "attendu « $2 : $3 », obtenu : ${found:0:300}"; fi
}
# put_back <label> <file> <sentence>: the old rule, added to the file.
put_back() { fresh_copy; printf '\n%s\n' "$3" >>"$copy/$2"; refused "$1" "$2" "l'ancienne règle"; }
# falsified <label> <file> <sed -E program> <defect>
falsified() { fresh_copy; sed -E -i "$3" "$copy/$2" 2>/dev/null; refused "$1" "$2" "$4"; }

for rel in "${SKILLS[@]}"; do
  put_back "$rel, l'ancienne règle clé remise" "$rel" \
    '10. **Without `AskUserQuestion`** (subagent, `claude -p`): recommended values as hypotheses, generate, commit nothing and push nothing.'
done
put_back "PARCOURS, l'ancienne règle de la section 3 remise" "$PARCOURS" \
  '- Without `AskUserQuestion`: no approval is asked and none is assumed — hypotheses mode, section 4.'
put_back "PARCOURS, l'ancien mode hypothèses remis" "$PARCOURS" \
  'Without `AskUserQuestion` — a subagent, `claude -p` — or without a valid approval: the recommended values are hypotheses, the plugin is generated in its folder, and nothing is committed, nothing is pushed, no repository is created.'
put_back "PARCOURS, les sous-agents au choix remis" "$PARCOURS" \
  '- Independent steps — files that do not overlap — may go to subagents.'
put_back "QUESTIONS, l'ancienne règle remise" "$QUESTIONS" \
  'In a subagent, or under `claude -p` without a permission host, `AskUserQuestion` is not there and nobody answers a message. Then: take the recommended values as hypotheses (`forge.sh cadrage-assume`), write the plan, generate — and commit nothing, push nothing: no commit, no push, no repository created, no pull request.'
put_back "l'ancienne règle dite autrement" "$QUESTIONS" \
  'A session without `AskUserQuestion` works on hypotheses and never commits: it commits nothing.'
put_back "l'ancienne règle dite autrement, l'accord nommé sans son cas" "${SKILLS[0]}" \
  'Without `AskUserQuestion`, even under a valid approval: nothing is committed.'

falsified "skill new sans la règle B" "${SKILLS[0]}" '/\*\*One context, one step/d' "règle B absente"
falsified "skill change sans le cas de l'accord valide" "${SKILLS[1]}" 's/commit each step/work/' "règle A, sous accord valide chaque étape"
falsified "skill change sans le mode hypothèses" "${SKILLS[1]}" 's/hypotheses mode/hypotheses/g' "règle A, sans accord valide : mode hypothèses"
falsified "skill new sans la clause du sous-agent" "${SKILLS[0]}" 's/in both cases/at times/' "règle A, un sous-agent"
falsified "PARCOURS sans la section de la règle B" "$PARCOURS" 's/^### One context, one step$/### Autre chose/' "règle B absente"
falsified "PARCOURS sans la section de la règle A" "$PARCOURS" 's/^### Without `AskUserQuestion`$/### Autre chose/' "règle A absente"
falsified "PARCOURS, une mesure du remplissage prétendue" "$PARCOURS" 's/no measure of the context fill/a measure of the context fill/' "règle B, aucune mesure"
falsified "PARCOURS, le relais sans dire la dépense" "$PARCOURS" 's/a spend/a gesture/g' "règle B, le relais est une dépense"
falsified "PARCOURS, le hook de reprise absent de l'inventaire" "$PARCOURS" '/^## 0\. /,/^## 1\. /s/resume\.sh/the tool/' "règle B, inventaire : le hook"
falsified "QUESTIONS sans le cas de l'accord valide" "$QUESTIONS" '/commits each step/d' "règle A, sous accord valide"
falsified "QUESTIONS, un accord que la session écrirait" "$QUESTIONS" 's/never asks, assumes or writes an approval/asks nothing/' "règle A, jamais d'accord"
falsified "PARCOURS cite une commande que l'outil n'a pas" "$PARCOURS" 's/forge\.sh handoff/forge.sh bascule/g' "commande forge.sh citée que l'outil n'a pas"
falsified "PARCOURS donne au relais une option qu'il n'a pas" "$PARCOURS" 's/--budget/--plafond/' "commande forge.sh relay : option --plafond"

# Rule C: a rule cut, a rule turned round, and the sentences that go against the model.
# against <label> <file> <sentence>: a sentence against the model, added to the file.
against() { fresh_copy; printf '\n%s\n' "$3" >>"$copy/$2"; refused "$1" "$2" "contre le modèle"; }
for rel in "${SKILLS[@]}"; do
  falsified "$rel sans la relève" "$rel" 's/forge\.sh takeover <dir>/forge.sh resume <dir>/g' "règle C, la relève : forge.sh takeover"
  falsified "$rel, sous le lanceur la session continuerait" "$rel" 's/commit the step, then end the turn/commit the step, then take the next brief/' "règle C, sous le lanceur : commiter l'étape, puis finir le tour"
  falsified "$rel, la relève démarrerait sans accord" "$rel" 's/nothing starts alone/the work starts all the same/' "règle C, hors de la phase travail ou sans accord valide rien ne démarre seul"
  falsified "$rel, le travail s'arrêterait pour demander un /clear" "$rel" 's/never stop to ask for a `\/clear`/stop to ask for a `\/clear`/' "contre le modèle"
  falsified "$rel sans la première étape sous le lanceur" "$rel" 's/first step after the approval/next step/' "règle C, la première étape sous le lanceur"
  falsified "$rel sans le lanceur posé après l'accord" "$rel" 's/forge\.sh atelier-install <dir>/the launcher/g' "règle C, le lanceur posé après l'accord"
  falsified "$rel, la règle clé du disque sans la relève" "$rel" '/\*\*The disk is the authority/s/forge\.sh takeover <dir>/the tool/' "règle C, règle clé « The disk is the authority »"
  against "$rel, un /clear demandé à Soon" "$rel" \
    'When the context looks heavy, ask Soon for a `/clear` before the next step.'
done
against "PARCOURS, un arrêt à chaque frontière pour demander /clear" "$PARCOURS" \
  '- At each step boundary the main session stops and asks Soon to type `/clear`.'
against "PARCOURS, une session qui attend un /clear" "$PARCOURS" \
  '- Under the launcher the session waits for a `/clear` of Soon before the next step.'
against "PARCOURS, un /clear lancé depuis la session" "$PARCOURS" \
  '- At the boundary the session runs `/clear` and goes on.'
against "QUESTIONS, un /compact lancé par un hook" "$QUESTIONS" \
  'A hook triggers `/compact` when the context is full.'
falsified "PARCOURS, le travail s'arrêterait pour demander un /clear" "$PARCOURS" 's/the autonomous work never stops to ask for a `\/clear`/the autonomous work stops to ask for a `\/clear`/' "contre le modèle"
falsified "PARCOURS sans la relève" "$PARCOURS" 's/forge\.sh takeover/forge.sh resume/g' "règle C, la relève : forge.sh takeover"
falsified "PARCOURS, la relève absente de l'en-tête" "$PARCOURS" '1,/^## 0\. /s/forge\.sh takeover/forge.sh resume/' "règle C, en tête : elle commence par la relève"
falsified "PARCOURS, la relève absente de l'inventaire" "$PARCOURS" '/^## 0\. /,/^## 1\. /s/forge\.sh takeover/forge.sh resume/' "règle C, inventaire : une session réveillée"
falsified "PARCOURS, le lanceur absent de l'inventaire" "$PARCOURS" '/^## 0\. /,/^## 1\. /s/« lanceur : périmé »/« périmé »/' "règle C, inventaire : la ligne « lanceur : périmé »"
falsified "PARCOURS, la relève démarrerait hors de la phase travail" "$PARCOURS" 's/refuses \(exit 2\) outside the phase « travail »/warns outside the phase « travail »/' "règle C, hors de la phase travail ou sans accord valide"
falsified "PARCOURS, une ouverture ordinaire réveillerait" "$PARCOURS" 's/ordinary opening of `claude` wakes nothing/ordinary opening of `claude` wakes the session/' "règle C, une ouverture ordinaire de claude ne réveille rien"
falsified "PARCOURS, une session du relais réveillée" "$PARCOURS" 's/are never woken up/are woken up too/' "règle C, jamais réveillés"
falsified "PARCOURS, sous le lanceur la session continuerait" "$PARCOURS" 's/commit the step, then end the turn/commit the step, then take the next brief/' "règle C, sous le lanceur : commiter l'étape, puis finir le tour"
falsified "PARCOURS, la première étape sous le lanceur faite par la session" "$PARCOURS" 's/gives the first step to a subagent as usual/does the first step itself/' "règle C, la première étape sous le lanceur va à un sous-agent, comme d'habitude"
falsified "PARCOURS, une fin de tour sur un travail non commité" "$PARCOURS" 's/uncommitted work outside `docs\/memoire\/`/a clean tree/' "règle C, sous le lanceur : jamais de fin de tour sur un travail non commité"
falsified "PARCOURS, le lanceur posé avant l'accord" "$PARCOURS" 's/never before the approval/even before the approval/' "règle C, le lanceur posé après l'accord : jamais avant"
falsified "PARCOURS, le lanceur absent des gestes d'avant la première étape" "$PARCOURS" '/^### Before the first step$/,/^### One context, one step$/s/forge\.sh atelier-install/forge.sh check/' "règle C, le lanceur posé après l'accord : parmi les gestes"
falsified "PARCOURS, le lanceur lancé depuis une session" "$PARCOURS" 's/never from inside a session/even from inside a session/' "règle C, le lanceur : jamais depuis une session"
falsified "PARCOURS, un alias écrit par plugin-forge" "$PARCOURS" 's/writes nothing in the system configuration/writes the alias in the system configuration/' "règle C, le lanceur : rien n'est écrit dans la configuration du système"
falsified "PARCOURS, le bilan sans la ligne d'alias" "$PARCOURS" '/^## 5\. /,$s/alias line/line/' "règle C, bilan : la ligne d'alias"
falsified "PARCOURS donne à la relève une option qu'elle n'a pas" "$PARCOURS" 's/forge\.sh takeover <dir>` first/forge.sh takeover <dir> --force` first/' "commande forge.sh takeover : option --force"
falsified "PARCOURS donne à la pose du lanceur une option qu'elle n'a pas" "$PARCOURS" 's/forge\.sh atelier-install <dir>` lays/forge.sh atelier-install <dir> --alias` lays/' "commande forge.sh atelier-install : option --alias"

# 3. The rules cost nothing in every session: no description grew, no skill body passes the alert.
if command -v claude >/dev/null 2>&1; then
  bytes=0 unpinned=''
  for file in "$PLUGIN_ROOT"/skills/*/SKILL.md; do
    skill=$(basename "$(dirname "$file")")
    size=$(sed -n 's/^description: //p' "$file" | head -n 1 | LC_ALL=C wc -c)
    if [[ " ${PINNED[*]} " == *" $skill "* ]]; then bytes=$((bytes + size))
    elif [[ -n ${DESCRIPTION_ADDED[$skill]-} ]]; then
      if ((size <= DESCRIPTION_ADDED[$skill])); then pass "description de $skill inchangée ou plus courte : $size octets, ${DESCRIPTION_ADDED[$skill]} épinglés"
      else fail "description de $skill inchangée ou plus courte" "${DESCRIPTION_ADDED[$skill]} octets épinglés, lu : $size"; fi
    else unpinned+="$skill "; fi
  done
  if ((bytes > 0 && bytes <= DESCRIPTIONS_BEFORE)); then pass "descriptions inchangées ou plus courtes : $bytes octets, $DESCRIPTIONS_BEFORE avant ces règles"
  else fail "descriptions inchangées ou plus courtes" "$DESCRIPTIONS_BEFORE octets avant ces règles, lu : $bytes"; fi
  same "chaque skill a son épingle de description" "$unpinned" ""
  ok "coût permanent sous le budget, mesuré sans --alert" forge cost "$PLUGIN_ROOT"
  ok "coût mesuré par claude plugin details" forge cost "$PLUGIN_ROOT" --alert
  lacks "aucune alerte : ni description ni corps de skill au-delà de son seuil" "$OUT" "alerte"
else
  skip "coût permanent inchangé" "claude introuvable"
fi
finish
