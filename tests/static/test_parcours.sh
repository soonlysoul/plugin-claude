#!/usr/bin/env bash
# The two rules that the skills new and change, docs/PARCOURS.md and docs/QUESTIONS.md carry for a
# work that outlives its context.
# Rule A, the guard's rule — without AskUserQuestion the approval on the disk decides: under a
# valid approval a session that cannot ask goes on, commits each step, pushes the branch and opens
# the pull request the plan lists; without one, hypotheses mode, nothing committed, nothing
# pushed; a subagent commits nothing in both cases. The rule it replaces — without
# AskUserQuestion nothing is committed, whatever the approval — is gone.
# Rule B, the switch — one context, one step: forge.sh handoff gives the brief at the step
# boundary, a fresh subagent does the step, the main session commits; no measure of the fill, the
# resume hook, the relay as a spend.
# The wording is pinned by short key phrases, not by paragraphs: each is read where the rule must
# stand, case-blind, whatever the line breaks. The checks are proved on copies of the four files:
# an old sentence put back, a rule cut, a command or an option the tool does not have.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="règles du parcours : gestes sous accord valide, un contexte par étape"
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

# cited <where> <file>: every forge.sh command the file names exists, and the commands of the
# switch — handoff, relay, resume — get only the options their help line gives; what follows
# « -- » goes to claude.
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
  done < <(grep -oE 'forge\.sh (handoff|relay|resume)[^`#]*' "$2")
}

# rules_errors <root>: one line per defect, « <file> : <defect> »; nothing when the four files of
# <root> carry both rules and the old one is gone.
rules_errors() {
  local root=$1 rel text part four
  for rel in "${FILES[@]}"; do
    if [[ ! -f $root/$rel ]]; then echo "$rel : règle A absente — fichier introuvable"; continue; fi
    cited "$rel" "$root/$rel"
    old_rule "$rel" "$root/$rel"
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
    fi
    part=$(awk '/^## / { exit } { print }' <<<"$text" | flat)
    want "$rel" "règle B, en tête : le hook de reprise" "$part" 'resume\.sh'
    want "$rel" "règle B, en tête : le point de reprise" "$part" 'resume point'
    want "$rel" "règle B, en tête : pour une session neuve" "$part" 'fresh session'
    part=$(section '## 0. Inventory, without a question' <<<"$text" | flat)
    want "$rel" "règle B, inventaire : le hook de reprise" "$part" 'resume\.sh'
    want "$rel" "règle B, inventaire : le point de reprise" "$part" 'resume point'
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
  verdict "l'ancienne règle, sans condition, a disparu" "$rel" "l'ancienne règle"
  verdict "chaque commande forge.sh citée existe, avec ses options" "$rel" "commande forge.sh"
done
same "aucun autre défaut" "$(grep -vE " : (règle [AB]|l'ancienne règle|commande forge\.sh)" <<<"$errors")" ""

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
