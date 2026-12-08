# shellcheck shell=bash
# forge.sh add: one component of any kind the platform accepts, in a plugin of the model.
# The component's test is written first and must be seen red before the component exists; then
# the component is written and the test run again. Nothing is committed.
# Every form below was read in the documentation of 2026-12-07 and, where the validator can tell,
# probed with `claude plugin validate --strict` (Claude Code 2.1.337). What goes INTO the plugin
# (skill bodies, agent prompts, comments) is written in English; what Soon reads is in French.
# Two kinds are the model's own, not the platform's: usage-memory, the state a plugin keeps for its
# users, and resume, the SessionStart hook that gives that state back to a fresh session, with the
# switch rule of a skill — their check, test and write functions are in usage.sh.

# kind|when to propose it|what it costs
KIND_TABLE=$(cat <<'EOF'
skill|un jugement que Claude porte à la demande, déclenché par une phrase de Soon|sa description entre au contexte permanent de chaque session (alerte au-delà de 150 tokens) ; le corps n'est chargé qu'à l'appel
command|une commande /nom lancée à la main ; forme ancienne, un skill la remplace|sa description entre au contexte permanent
agent|une tâche déléguée bornée, dans son propre contexte, sans question à Soon|sa description entre au contexte permanent ; chaque délégation est une session de sous-agent, en tokens
hook|un contrôle déterministe à un moment du cycle : refuser, vérifier, noter — sans dépendre du jugement de Claude|aucun token ; le script s'exécute dans chaque session : hors périmètre il doit rester sous 10 ms ; les types prompt et agent appellent un modèle à chaque déclenchement, http un service externe
script|un traitement déterministe que les skills appellent par son chemin|aucun token ; bash, git, jq
usage-memory|un état que le plugin tient pour ses utilisateurs d'une session à l'autre, quand le besoin montre un état à tenir ou un travail long ; un plugin à geste unique n'en porte pas|aucun token ; un fichier borné sur le poste de l'utilisateur (--scope user) ou dans son projet (--scope project), jamais dans le dossier du plugin ; un script d'état en bash seul et le test de sa forme
resume|un travail qui s'étend sur plusieurs sessions ou plusieurs contextes, dans un plugin qui tient une mémoire à l'usage : un hook rend l'état (--memory, à nommer quand le plugin en tient plusieurs) à chaque session neuve et un skill (--skill) reçoit la règle de bascule ; un plugin à geste unique n'en porte pas|aucun token permanent ; un hook SessionStart s'exécute au démarrage de chaque session et reste inerte sans état, sur les seuls builtins de bash ; l'état qu'il rend entre au contexte de la session, borné ; la règle de bascule s'ajoute au corps du skill, chargé à l'appel
bin|une commande nue dans le PATH de l'outil Bash — refusée par le modèle : script la remplace|la validation stricte échoue dès qu'un dossier bin/ existe (claude.ai et Cowork refusent un tel plugin) ; forge.sh add le refuse
mcp|un système externe dont le serveur MCP existe déjà|les noms et descriptions de ses outils entrent au contexte ; dépend du lanceur ou du service distant, que le plugin n'installe pas
mcp-server|un système externe sans serveur MCP : le serveur est écrit dans le plugin, en bash et jq|les noms et descriptions de ses outils entrent au contexte ; un processus par session
lsp|des diagnostics et la navigation de code pour un langage|aucun token au repos ; dépend du binaire du serveur de langage, que le plugin n'installe pas
output-style|une voix, une longueur ou un format pour toutes les réponses d'une session|aucun token tant qu'il n'est pas choisi ; actif, il s'ajoute au prompt système de chaque requête
theme|des couleurs pour l'interface|aucun token
monitor|une veille continue : un journal, un état qui change|un processus en tâche de fond pendant toute la session, hors bac à sable ; chaque ligne qu'il imprime arrive à Claude en notification, en tokens
workflow|une orchestration répétable de plusieurs sous-agents|chaque exécution lance des sous-agents : en tokens, à l'usage
channel|des messages venus d'un système extérieur (messagerie) dans la session|lié à un serveur MCP du plugin ; hors liste approuvée il faut --dangerously-load-development-channels ; non testable sans session
option|une valeur que Soon donne à l'activation : une adresse, un jeton|aucun token ; une question à l'activation du plugin
dependency|un autre plugin sans lequel celui-ci ne marche pas|le plugin ne se charge pas sans elle
mod|du code qui change l'interface ou le comportement de Claude Code lui-même|du JavaScript exécuté dans Claude Code ; l'annuaire a ses propres règles pour ce code ; non testable sans session
eval|un cas d'évaluation payante d'un skill ou d'un agent|jamais lancé par plugin-forge ; un passage coûte cas × exécutions (3 par défaut) × bras (2 avec la référence sans plugin)
EOF
)

# The hook events of the documentation; a hook under another name is ignored at runtime.
HOOK_EVENTS=' SessionStart Setup InstructionsLoaded UserPromptSubmit UserPromptExpansion PreSkillShellCommand MessageDisplay PreToolUse PermissionRequest PostToolUse PostToolUseFailure PostToolBatch PermissionDenied Notification SubagentStart SubagentStop TaskCreated TaskCompleted Stop StopFailure TeammateIdle ConfigChange CwdChanged DirectoryAdded FileChanged WorktreeCreate WorktreeRemove PreCompact PostCompact PreModelSwitch PostModelSwitch SessionEnd Elicitation ElicitationResult '
# Events whose input carries a tool call: a hook example there is a tool_input.
TOOL_EVENTS=' PreToolUse PostToolUse PostToolUseFailure PermissionRequest PermissionDenied '

declare -A OPT=()
PHRASES=() NEARS=() ARGS=() EXTS=() RULES=()
ADD_DIR='' ADD_NAME='' ADD_SLUG='' ADD_STEP='' ADD_PLUGIN='' ADD_TEST='' ADD_COST='' ADD_LOGIC=''
ADD_CODE=0 ADD_LINE='' ADD_OUT='' ADD_FIXTURE=''

# @cmd kinds — les sortes de composants, quand proposer chacune et son coût : celles que la plateforme accepte, et les deux du modèle, usage-memory et resume
cmd_kinds() {
  local kind when cost
  while IFS='|' read -r kind when cost; do
    printf '%s — %s — coût : %s\n' "$kind" "$when" "$cost"
  done <<<"$KIND_TABLE"
}

kind_field() { awk -F '|' -v k="$1" -v n="$2" '$1 == k { print $n }' <<<"$KIND_TABLE"; }

# add_options <argument...>: the options of `add`, into OPT and the repeatable lists.
add_options() {
  while (($#)); do
    case $1 in
      --manual | --sensitive) OPT[${1#--}]=1; shift; continue ;;
      --phrase | --near | --arg | --ext | --rule | --description | --tools | --event | --matcher | --mode | --catch | --pass | \
        --type | --url | --server | --tool | --prompt | --model | --command | --base | --when | --title | --marketplace | \
        --skill | --criteria | --scope | --max | --memory | --step) ;;
      *) die "option « $1 » inconnue — forge.sh kinds liste les sortes, docs/MODELE.md leurs formes" ;;
    esac
    (($# >= 2)) || die "option $1 sans valeur"
    case $1 in
      --phrase) PHRASES+=("$(one_line "$2")") ;;
      --near) NEARS+=("$(one_line "$2")") ;;
      --arg) ARGS+=("$2") ;;
      --ext) EXTS+=("$2") ;;
      --rule) RULES+=("$(one_line "$2")") ;;
      *) OPT[${1#--}]=$2 ;;
    esac
    shift 2
  done
}

# required <option> <what it is for>
required() { [[ -n ${OPT[$1]-} ]] || die "$2 : --$1 est requis"; }
# absent <path> : the component must not exist yet.
absent() { [[ ! -e $ADD_DIR/$1 ]] || die "$1 existe déjà : add n'écrase rien"; }
# manifest_edit <jq filter> [jq arguments...]: plugin.json rewritten through jq.
manifest_edit() {
  local f=$ADD_DIR/.claude-plugin/plugin.json filter=$1
  shift
  jq "$@" "$filter" "$f" >"$f.tmp" && mv "$f.tmp" "$f"
}
# mcp_servers: the names of the plugin's MCP servers, with or without the mcpServers wrapper.
mcp_servers() { jq -r '(.mcpServers // .) | keys[]' "$ADD_DIR/.mcp.json" 2>/dev/null; }
# mcp_merge <name> <entry json>: the server joins .mcp.json, in the shape the file already has.
mcp_merge() {
  local f=$ADD_DIR/.mcp.json
  [[ -f $f ]] || echo '{"mcpServers": {}}' >"$f"
  jq --arg n "$1" --argjson e "$2" 'if has("mcpServers") or . == {} then .mcpServers[$n] = $e else .[$n] = $e end' "$f" >"$f.tmp" \
    && mv "$f.tmp" "$f"
}
# hooks_merge <event> <matcher> <handler json>: one more entry in hooks/hooks.json.
hooks_merge() {
  local f=$ADD_DIR/hooks/hooks.json
  mkdir -p "$ADD_DIR/hooks"
  [[ -f $f ]] || echo '{"hooks": {}}' >"$f"
  jq --arg e "$1" --arg m "$2" --argjson h "$3" '
    .hooks = (.hooks // {})
    | .hooks[$e] = ((.hooks[$e] // []) + [(if $m == "" then {} else {matcher: $m} end) + {hooks: [$h]}])' "$f" >"$f.tmp" \
    && mv "$f.tmp" "$f"
}
hooks_readable() {
  [[ ! -e $ADD_DIR/hooks/hooks.json ]] || jq -e 'type == "object"' "$ADD_DIR/hooks/hooks.json" >/dev/null 2>&1 \
    || die "hooks/hooks.json illisible : à réparer avant d'y ajouter un hook"
}
# block_scalar <text>: a YAML folded scalar, so a description needs no quoting.
block_scalar() { printf '>-\n  %s\n' "$(one_line "$1")"; }
# always_on <component> <description>: what the component adds to every session, as
# `claude plugin details` projects it; an estimate from the description when claude is absent.
always_on() {
  local measured='' n
  if command -v claude >/dev/null 2>&1; then
    measured=$( (cd "$ADD_DIR" && claude --plugin-dir . plugin details "$ADD_PLUGIN" 2>/dev/null) \
      | awk -v n="$1" '/^[[:space:]]*component[[:space:]]+always-on/ { inside = 1; next } inside && NF == 0 { exit }
                       inside { gsub(/< +/, "<") } inside && $1 == n { print $2; exit }')
  fi
  if [[ -z $measured ]]; then
    echo "~$(((${#2} + 3) / 4)) tokens estimés, à 4 caractères par token (« claude plugin details » donne la mesure)"
    return
  fi
  n=${measured//[~<,]/}
  if [[ $n == *k || ($n =~ ^[0-9]+$ && $n -gt 150) ]]; then echo "$measured tokens, mesuré par « claude plugin details » — au-delà de 150 : description à raccourcir"
  else echo "$measured tokens, mesuré par « claude plugin details »"; fi
}
# shell_quote <text>: the text as one single-quoted shell word, readable in a generated test.
shell_quote() { printf "'%s'" "${1//\'/\'\\\'\'}"; }
# json_list <value...>: a JSON array of strings; a value may begin with a dash.
json_list() {
  local value
  for value in "$@"; do jq -n --arg v "$value" '$v'; done | jq -sc .
}

# test_head <comment> <suite> [form]: the first lines of a generated test; with « form », the
# test also loads the form checks every plugin carries.
test_head() {
  printf '#!/usr/bin/env bash\n# %s\n. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"\n' "$1"
  [[ -z ${3:-} ]] || printf '. "$PLUGIN_ROOT/tests/components-form.sh"\n'
  printf 'SUITE="%s"\n' "$2"
}
# test_form <fragment...>: no form error names the component.
test_form() {
  local fragment
  printf 'same "forme tenue" "$(components_form_errors "$PLUGIN_ROOT" | grep -F'
  for fragment in "$@"; do printf ' -e %s' "$(shell_quote "$fragment")"; done
  printf ')" ""\n'
}

# --- skill, command, agent -------------------------------------------------------------------

# lower <text>: lowercased, the way a trigger phrase is compared with a description.
lower() { tr '[:upper:]' '[:lower:]' <<<"$1"; }

skill_check() {
  local description text phrase
  required description "un skill se décrit par ses phrases déclencheuses et sa frontière"
  description=$(one_line "${OPT[description]}") text=$(lower "$(one_line "${OPT[description]}")")
  absent "skills/$ADD_NAME"
  if [[ -z ${OPT[manual]-} ]]; then
    ((${#PHRASES[@]})) || die "un skill que Claude déclenche cite au moins une phrase de Soon : --phrase \"…\" (ou --manual s'il ne se lance qu'à la main)"
    ((${#NEARS[@]})) || die "un skill que Claude déclenche nomme au moins une phrase proche qui ne doit pas le déclencher : --near \"…\""
    grep -qiE '(not for|pas pour|ne pas |do not use)' <<<"$description" \
      || die "la description n'a pas de frontière : ce que le skill ne fait pas (« Not for … »)"
  fi
  for phrase in "${PHRASES[@]}"; do
    [[ $text == *"$(lower "$phrase")"* ]] || die "la description ne cite pas la phrase déclencheuse « $phrase »"
  done
  for phrase in "${NEARS[@]}"; do
    [[ $text != *"$(lower "$phrase")"* ]] || die "la description cite la phrase proche « $phrase », qui ne doit pas déclencher"
  done
  ((${#description} <= 1536)) || die "description de ${#description} caractères : la plateforme la tronque au-delà de 1 536"
  ADD_TEST=tests/static/test_skill_$ADD_SLUG.sh
  if [[ -n ${OPT[manual]-} ]]; then
    ADD_COST="skill manuel, hors du contexte de Claude tant que disable-model-invocation est vrai ; compté tout de même dans le coût permanent : @TOKENS@ ; corps chargé à l'appel"
  else
    ADD_COST="contexte permanent de chaque session : @TOKENS@ ; corps chargé à l'appel"
  fi
}
skill_test() {
  if ((${#PHRASES[@]} + ${#NEARS[@]})); then
    mkdir -p "$ADD_DIR/tests/triggers"
    {
      for phrase in "${PHRASES[@]}"; do printf '+ %s\n' "$phrase"; done
      for phrase in "${NEARS[@]}"; do printf -- '- %s\n' "$phrase"; done
    } >"$ADD_DIR/tests/triggers/$ADD_NAME.txt"
    ADD_FIXTURE=tests/triggers/$ADD_NAME.txt
  fi
  test_head "Skill $ADD_NAME: present, in form, its description quoting each trigger phrase and no near phrase." "skill $ADD_NAME" form
  cat <<EOF
file=\$PLUGIN_ROOT/skills/$ADD_NAME/SKILL.md
[[ -f \$file ]] && pass "SKILL.md présent" || fail "SKILL.md présent"
same "name de l'en-tête" "\$(fm_value "\$file" name)" "$ADD_NAME"
# What the platform reads to decide, lowercased: a phrase is compared without its case.
description=\$(printf '%s %s' "\$(fm_value "\$file" description)" "\$(fm_value "\$file" when_to_use)" | tr '[:upper:]' '[:lower:]')
[[ -n \${description// /} ]] && pass "description présente" || fail "description présente"
triggers=\$PLUGIN_ROOT/tests/triggers/$ADD_NAME.txt
if [[ -f \$triggers ]]; then
  while IFS= read -r line; do
    line=\$(tr '[:upper:]' '[:lower:]' <<<"\$line")
    case \$line in
      '+ '*) has "la description cite « \${line#+ } »" "\$description" "\${line#+ }" ;;
      '- '*) lacks "la description ne cite pas « \${line#- } »" "\$description" "\${line#- }" ;;
    esac
  done <"\$triggers"
fi
heading=\$(awk 'f < 2 && \$0 == "---" { f++; next } f == 2 && /^#+ / { print; exit }' "\$file" 2>/dev/null)
same "les règles clés en tête du corps" "\$heading" "## Key rules"
EOF
  [[ -z ${OPT[manual]-} ]] || echo 'same "lancé à la main seulement" "$(fm_value "$file" disable-model-invocation)" "true"'
  test_form "skills/$ADD_NAME/"
  echo finish
}
skill_write() {
  local rule
  mkdir -p "$ADD_DIR/skills/$ADD_NAME"
  {
    printf -- '---\nname: %s\ndescription: %s' "$ADD_NAME" "$(block_scalar "${OPT[description]}")"
    [[ -z ${OPT[manual]-} ]] || printf '\ndisable-model-invocation: true'
    printf -- '\n---\n\n## Key rules\n\n'
    if ((${#RULES[@]})); then
      for rule in "${RULES[@]}"; do printf -- '- %s\n' "$rule"; done
    else
      printf -- '- Write here the rules that must hold even after a compaction: what to read first, what never to do.\n'
    fi
    printf '\n## Steps\n\n1. Write here the first thing Claude does when this skill runs.\n'
  } >"$ADD_DIR/skills/$ADD_NAME/SKILL.md"
}

command_check() {
  required description "une commande se décrit"
  absent "commands/$ADD_NAME.md"
  ADD_TEST=tests/static/test_command_$ADD_SLUG.sh
  ADD_COST="contexte permanent de chaque session : @TOKENS@ ; forme ancienne, qu'un skill remplace"
}
command_test() {
  test_head "Command $ADD_NAME: present, with a description and a body." "commande $ADD_NAME" form
  cat <<EOF
file=\$PLUGIN_ROOT/commands/$ADD_NAME.md
[[ -f \$file ]] && pass "commande présente" || fail "commande présente"
[[ -n \$(fm_value "\$file" description) ]] && pass "description présente" || fail "description présente"
awk 'f < 2 && \$0 == "---" { f++; next } f == 2 && /[^[:space:]]/ { found = 1 } END { exit !found }' "\$file" 2>/dev/null \\
  && pass "corps présent" || fail "corps présent"
EOF
  test_form "commands/$ADD_NAME.md"
  echo finish
}
command_write() {
  mkdir -p "$ADD_DIR/commands"
  printf -- '---\ndescription: %s\n---\n\n%s\n\nArguments given by the user: $ARGUMENTS\n' \
    "$(block_scalar "${OPT[description]}")" "$(one_line "${OPT[description]}")" >"$ADD_DIR/commands/$ADD_NAME.md"
}

agent_check() {
  required description "un agent se décrit : ce qu'il fait et quand lui déléguer"
  absent "agents/$ADD_NAME.md"
  [[ -n ${OPT[tools]-} ]] || OPT[tools]='Read, Grep, Glob'
  ADD_TEST=tests/static/test_agent_$ADD_SLUG.sh
  ADD_COST="contexte permanent de chaque session : @TOKENS@ ; chaque délégation est une session de sous-agent, en tokens ; un agent ne peut rien demander à Soon"
}
agent_test() {
  test_head "Agent $ADD_NAME: present, named after its file, with a description and explicit tools." "agent $ADD_NAME" form
  cat <<EOF
file=\$PLUGIN_ROOT/agents/$ADD_NAME.md
[[ -f \$file ]] && pass "agent présent" || fail "agent présent"
same "name de l'en-tête" "\$(fm_value "\$file" name)" "$ADD_NAME"
[[ -n \$(fm_value "\$file" description) ]] && pass "description présente" || fail "description présente"
[[ -n \$(fm_value "\$file" tools) ]] && pass "outils explicites" || fail "outils explicites"
EOF
  test_form "agents/$ADD_NAME.md"
  echo finish
}
agent_write() {
  mkdir -p "$ADD_DIR/agents"
  cat >"$ADD_DIR/agents/$ADD_NAME.md" <<EOF
---
name: $ADD_NAME
description: $(block_scalar "${OPT[description]}")
tools: $(one_line "${OPT[tools]}")
---

You are the $ADD_NAME subagent of the $ADD_PLUGIN plugin. The session that delegates to you knows you by
this description: $(one_line "${OPT[description]}")

## Key rules

- You cannot ask the user anything: when information is missing, say in your report which assumption you made.
- End with a report: what you did, what you verified, what remains open.
EOF
}

# --- hooks -----------------------------------------------------------------------------------

hook_check() {
  local type=${OPT[type]:-command} event=${OPT[event]-} mode example
  required event "un hook s'attache à un événement"
  [[ $HOOK_EVENTS == *" $event "* ]] || die "événement « $event » inconnu de la plateforme — parmi :$HOOK_EVENTS"
  hooks_readable
  case $type in
    command)
      absent "hooks/scripts/$ADD_NAME.sh"
      for example in catch pass; do
        [[ -n ${OPT[$example]-} ]] || die "un hook se cadre par deux exemples : --catch '<JSON à attraper>' et --pass '<JSON à laisser passer>' (--$example manque)"
        jq -e 'type == "object"' <<<"${OPT[$example]}" >/dev/null 2>&1 || die "--$example n'est pas un objet JSON : ${OPT[$example]:0:80}"
      done
      mode=${OPT[mode]-}
      if [[ -z $mode ]]; then [[ $event == PreToolUse ]] && mode=closed || mode=open; fi
      [[ $mode == closed || $mode == open ]] || die "mode « $mode » inconnu — closed (fail-closed) ou open (fail-open)"
      OPT[mode]=$mode
      # The tool of the examples: --tool, else the matcher when it is a plain tool name.
      if [[ -z ${OPT[tool]-} ]]; then
        OPT[tool]=${OPT[matcher]-}
        OPT[tool]=${OPT[tool]%%|*}
        [[ ${OPT[tool]} =~ ^[A-Za-z][A-Za-z0-9_]*$ ]] || OPT[tool]=Bash
      fi
      ADD_TEST=tests/hooks/test_$ADD_SLUG.sh ADD_LOGIC=hooks/scripts/$ADD_NAME.sh
      ADD_COST="aucun token ; le script s'exécute dans chaque session à chaque $event${OPT[matcher]+ [${OPT[matcher]}]} : hors périmètre il doit rester sous 10 ms, son test le mesure" ;;
    http)
      required url "un hook http envoie l'événement à une adresse"
      [[ ${OPT[url]} =~ ^https://|^http://(localhost|127\.0\.0\.1) ]] || die "url « ${OPT[url]} » : https attendu"
      ADD_COST="aucun token ; une requête réseau à chaque $event, vers un service que le plugin ne fournit pas" ;;
    mcp_tool)
      required server "un hook mcp_tool appelle un outil d'un serveur MCP"
      required tool "un hook mcp_tool appelle un outil d'un serveur MCP"
      # A server of this plugin is named by its scoped name, not by its bare key.
      ! grep -qxF -- "${OPT[server]}" <(mcp_servers) || OPT[server]="plugin:$ADD_PLUGIN:${OPT[server]}"
      ADD_COST="aucun token ; un appel d'outil MCP à chaque $event : le serveur doit être démarré" ;;
    prompt | agent)
      required prompt "un hook $type envoie un prompt à un modèle"
      ADD_COST="un appel de modèle à chaque $event : des tokens à chaque déclenchement, dans toute session où le plugin est actif" ;;
    *) die "type de hook « $type » inconnu — command, http, mcp_tool, prompt ou agent" ;;
  esac
  OPT[type]=$type
  [[ $type == command ]] || ADD_TEST=tests/static/test_hook_$ADD_SLUG.sh
}
hook_test() {
  local event=${OPT[event]} type=${OPT[type]} key value
  if [[ $type != command ]]; then
    case $type in http) key=url ;; mcp_tool) key=tool ;; *) key=prompt ;; esac
    value=${OPT[$key]}
    test_head "Hook $ADD_NAME: a $type hook on $event, declared in hooks/hooks.json." "hook $ADD_NAME" form
    printf 'value=%s\n' "$(shell_quote "$value")"
    cat <<EOF
ok "entrée $type sous $event" jq -e --arg e "$event" --arg t "$type" --arg k "$key" --arg v "\$value" \\
  '[.hooks[\$e][]?.hooks[]? | select(.type == \$t and .[\$k] == \$v)] | length == 1' "\$PLUGIN_ROOT/hooks/hooks.json"
EOF
    test_form "hooks/hooks.json"
    echo finish
    return
  fi
  test_head "Hook $ADD_NAME ($event${OPT[matcher]+, matcher ${OPT[matcher]}}): one example to catch, one to let through, on simulated
# inputs and without a session; then the cost of the path where the hook has nothing to say." "hook $ADD_NAME"
  printf 'HOOK="$SCRIPTS/%s.sh"\ncatch=%s\nlet_through=%s\n' "$ADD_NAME" "$(shell_quote "$(jq -c . <<<"${OPT[catch]}")")" \
    "$(shell_quote "$(jq -c . <<<"${OPT[pass]}")")"
  if [[ $TOOL_EVENTS == *" $event "* ]]; then
    printf 'input() { tool_input %s "$1" "${2:-/work/proj}" %s; }\n' "${OPT[tool]}" "$event"
  else
    printf 'input() { jq -nc --argjson x "$1" --arg d "${2:-/work/proj}" '"'"'{session_id: "test", cwd: $d, hook_event_name: "%s", permission_mode: "default"} + $x'"'"'; }\n' "$event"
  fi
  cat <<'EOF'
run_hook "$HOOK" "$(input "$catch")"
expect_blocked "à attraper : sortie 2 avec sa raison"
run_hook "$HOOK" "$(input "$let_through")"
expect_silent_allow "à laisser passer : silence"
# A plugin hook fires in every session: where it has nothing to say it must cost next to nothing.
new_tmp
input '{}' /ailleurs >"$TMP/hors-perimetre.json"
out_of_scope() { bash "$HOOK" <"$TMP/hors-perimetre.json"; }
ms=$(median_ms 9 out_of_scope)
if ((ms <= 10)); then pass "hors périmètre : médiane de $ms ms"; else skip "hors périmètre : médiane de $ms ms" "au-delà de 10 ms, à alléger"; fi
finish
EOF
}
hook_write() {
  local event=${OPT[event]} type=${OPT[type]} handler closed
  case $type in
    http) handler=$(jq -nc --arg u "${OPT[url]}" '{type: "http", url: $u, timeout: 30}') ;;
    mcp_tool) handler=$(jq -nc --arg s "${OPT[server]}" --arg t "${OPT[tool]}" '{type: "mcp_tool", server: $s, tool: $t, timeout: 30}') ;;
    prompt | agent)
      handler=$(jq -nc --arg t "$type" --arg p "${OPT[prompt]}" --arg m "${OPT[model]-}" \
        '{type: $t, prompt: $p} + (if $m == "" then {} else {model: $m} end) + {timeout: (if $t == "agent" then 60 else 30 end)}') ;;
    command)
      [[ ${OPT[mode]} == closed ]] && closed=1 || closed=''
      handler=$(jq -nc --arg s "\${CLAUDE_PLUGIN_ROOT}/hooks/scripts/$ADD_NAME.sh" --arg f "${closed:+block}" \
        '{type: "command", command: "bash", args: [$s], timeout: 10, onFailure: (if $f == "" then "continue" else $f end)}')
      mkdir -p "$ADD_DIR/hooks/scripts"
      {
        printf '#!/usr/bin/env bash\n# %s hook %s%s.\n' "$event" "$ADD_NAME" "${OPT[matcher]+, matcher ${OPT[matcher]}}"
        if [[ -n $closed ]]; then printf '# Fail-closed: if this script crashes, the call is blocked (onFailure: block).\n'
        else printf '# Fail-open: if this script crashes, the session goes on (onFailure: continue).\n'; fi
        cat <<'EOF'
#
# A plugin hook fires in every session. Decide first, with bash builtins only, whether the call
# is in scope, and leave silently when it is not. To refuse: a reason on stderr, then exit 2.

IFS= read -r -d '' input
# In scope? For example: [[ $input == *'needle'* ]] || exit 0

exit 0
EOF
      } >"$ADD_DIR/hooks/scripts/$ADD_NAME.sh" ;;
  esac
  hooks_merge "$event" "${OPT[matcher]-}" "$handler"
}

mod_check() {
  hooks_readable
  absent "hooks/$ADD_NAME.js"
  [[ $(jq -r '(.modules // []) | length' "$ADD_DIR/hooks/hooks.json" 2>/dev/null) -lt 1 ]] \
    || die "hooks/hooks.json liste déjà un module de hooks : la plateforme en accepte un seul par plugin"
  ADD_TEST=tests/static/test_mod_$ADD_SLUG.sh
  ADD_COST="du JavaScript exécuté dans Claude Code à chaque session ; l'annuaire de plugins a ses propres règles pour ce code ; aucun test sans session au-delà de sa forme"
}
mod_test() {
  test_head "Hooks module $ADD_NAME: listed under modules in hooks/hooks.json, exporting register(on)." "module de hooks $ADD_NAME" form
  cat <<EOF
file=\$PLUGIN_ROOT/hooks/$ADD_NAME.js
[[ -f \$file ]] && pass "module présent" || fail "module présent"
grep -qE 'export (async )?function register *\(' "\$file" 2>/dev/null && pass "register exporté" || fail "register exporté"
ok "module listé dans hooks.json" jq -e '.modules == ["./$ADD_NAME.js"]' "\$PLUGIN_ROOT/hooks/hooks.json"
EOF
  test_form "hooks/$ADD_NAME.js" "modules"
  echo finish
}
mod_write() {
  local f=$ADD_DIR/hooks/hooks.json
  mkdir -p "$ADD_DIR/hooks"
  [[ -f $f ]] || jq -n --arg d "Hooks module of $ADD_PLUGIN" '{description: $d}' >"$f"
  jq --arg m "./$ADD_NAME.js" '.modules = [$m]' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
  cat >"$ADD_DIR/hooks/$ADD_NAME.js" <<EOF
// Hooks module of $ADD_PLUGIN: code that runs inside Claude Code.
// Claude Code calls register() once when the plugin loads; each on() call registers a handler
// for the event it names.
export function register(on) {
  // Runs when the session starts, before the first prompt.
  on('session.start', async (\$, e, next) => {
    // Let the session start as usual.
    return next(e)
  })
}
EOF
}

# --- scripts, executables --------------------------------------------------------------------

# shell_tool <path> <usage name> <description>: a bash tool that knows --help and refuses the rest.
shell_tool() {
  cat >"$ADD_DIR/$1" <<EOF
#!/usr/bin/env bash
# $2: $3
# Usage: $2 [--help]
# Exit codes: 0 done, 1 failed, 2 usage.
set -u

usage() { echo "usage: $2 [--help]"; }

case \${1:-} in
  --help | -h) usage; exit 0 ;;
  '') ;;
  *) usage >&2; exit 2 ;;
esac
EOF
}
shell_tool_test() { # <comment> <suite> <variable assignment>
  test_head "$1" "$2"
  printf '%s\n' "$3"
  cat <<'EOF'
ok "--help sort 0" bash "$tool" --help
has "--help donne l'usage" "$OUT" "usage"
ko "une option inconnue est refusée" bash "$tool" --option-inconnue
EOF
}

script_check() {
  absent "scripts/$ADD_NAME.sh"
  ADD_TEST=tests/integration/test_script_$ADD_SLUG.sh
  ADD_COST="aucun token ; bash, git, jq — toute autre dépendance se signale dans le README"
}
script_test() {
  shell_tool_test "Script $ADD_NAME: its usage; add here one case per behaviour, seen red first." "script $ADD_NAME" \
    "tool=\"\$PLUGIN_ROOT/scripts/$ADD_NAME.sh\""
  echo finish
}
script_write() {
  mkdir -p "$ADD_DIR/scripts"
  shell_tool "scripts/$ADD_NAME.sh" "$ADD_NAME.sh" "$(one_line "${OPT[description]:-what this script does, in one line.}")"
}

# bin/ puts a bare command on the PATH of the Bash tool, and makes the strict validation fail:
# claude.ai and Cowork refuse a plugin that carries one. The model keeps executables in scripts/.
bin_check() {
  die "le modèle refuse bin/ : la validation stricte échoue dès que ce dossier existe (claude.ai et Cowork refusent un tel plugin) — l'exécutable se range sous scripts/ : forge.sh add $ADD_DIR script $ADD_NAME"
}

# --- MCP and LSP servers ---------------------------------------------------------------------

mcp_new_name() {
  [[ ! -e $ADD_DIR/.mcp.json ]] || jq -e 'type == "object"' "$ADD_DIR/.mcp.json" >/dev/null 2>&1 \
    || die ".mcp.json illisible : à réparer avant d'y ajouter un serveur"
  ! grep -qxF -- "$ADD_NAME" <(mcp_servers) || die "le serveur MCP « $ADD_NAME » est déjà déclaré dans .mcp.json"
}
mcp_check() {
  mcp_new_name
  if [[ -n ${OPT[url]-} ]]; then
    [[ ${OPT[url]} =~ ^https://|^http://(localhost|127\.0\.0\.1) ]] || die "url « ${OPT[url]} » : https attendu"
    ADD_COST="les noms et descriptions des outils du serveur entrent au contexte ; dépend du service distant ${OPT[url]}"
  else
    [[ -n ${OPT[command]-} ]] || die "un serveur MCP se déclare par --command <lanceur> [--arg …] ou par --url https://…"
    ADD_COST="les noms et descriptions des outils du serveur entrent au contexte ; dépend de « ${OPT[command]} » sur le poste, que le plugin n'installe pas"
  fi
  ADD_TEST=tests/static/test_mcp_$ADD_SLUG.sh
}
mcp_test() {
  test_head "MCP server $ADD_NAME: declared in .mcp.json, by its launcher or its https address." "serveur MCP $ADD_NAME" form
  cat <<EOF
ok "serveur déclaré" jq -e '(.mcpServers // .)["$ADD_NAME"] | (.command | type == "string") or ((.url | type == "string") and (.type | type == "string"))' "\$PLUGIN_ROOT/.mcp.json"
EOF
  test_form "serveur $ADD_NAME "
  echo finish
}
mcp_write() {
  if [[ -n ${OPT[url]-} ]]; then
    # A remote server names its transport: without « type » the entry is read as stdio and dropped.
    mcp_merge "$ADD_NAME" "$(jq -nc --arg u "${OPT[url]}" '{type: "http", url: $u}')"
  else
    mcp_merge "$ADD_NAME" "$(jq -nc --arg c "${OPT[command]}" --argjson a "$(json_list "${ARGS[@]}")" '{command: $c, args: $a}')"
  fi
}

mcp_server_check() {
  mcp_new_name
  absent "servers/$ADD_NAME.sh"
  ADD_TEST=tests/integration/test_server_$ADD_SLUG.sh
  ADD_COST="les noms et descriptions de ses outils entrent au contexte ; un processus bash par session, jq à chaque message ; aucune autre dépendance"
}
mcp_server_test() {
  test_head "MCP server $ADD_NAME: speaks JSON-RPC 2.0 over stdio — initialize, tools/list, tools/call, and
# an error for an unknown method. No session: the test is the client." "serveur MCP $ADD_NAME"
  cat <<EOF
server="\$PLUGIN_ROOT/servers/$ADD_NAME.sh"
new_tmp
printf '%s\\n' \\
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"0"}}}' \\
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \\
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \\
  '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"ping","arguments":{"text":"hello"}}}' \\
  '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"absent","arguments":{}}}' \\
  '{"jsonrpc":"2.0","id":5,"method":"no/such/method"}' | bash "\$server" >"\$TMP/out" 2>"\$TMP/err"
same "une réponse par requête, aucune pour la notification" "\$(grep -c . "\$TMP/out")" "5"
ok "chaque ligne est un message JSON-RPC 2.0" jq -es 'all(.[]; .jsonrpc == "2.0")' "\$TMP/out"
ok "initialize : version du protocole, capacité tools, nom du serveur" jq -es '.[] | select(.id == 1) | .result
  | .protocolVersion == "2025-06-18" and (.capabilities.tools | type == "object") and (.serverInfo.name | type == "string")' "\$TMP/out"
ok "tools/list : chaque outil a un nom, une description et un schéma d'entrée" jq -es '.[] | select(.id == 2) | .result.tools
  | length > 0 and all(.[]; (.name | type == "string") and (.description | type == "string") and .inputSchema.type == "object")' "\$TMP/out"
ok "tools/call : un contenu texte" jq -es '.[] | select(.id == 3) | .result | .isError == false and .content[0].type == "text"' "\$TMP/out"
ok "outil inconnu : erreur -32602" jq -es '.[] | select(.id == 4) | .error.code == -32602' "\$TMP/out"
ok "méthode inconnue : erreur -32601" jq -es '.[] | select(.id == 5) | .error.code == -32601' "\$TMP/out"
echo 'pas du json' | bash "\$server" >"\$TMP/out" 2>/dev/null
ok "message illisible : erreur -32700" jq -e '.error.code == -32700' "\$TMP/out"
finish
EOF
}
mcp_server_write() {
  local about template
  about=$(one_line "${OPT[description]:-what this server gives Claude, in one line.}")
  mkdir -p "$ADD_DIR/servers"
  template=$(cat <<'EOF'
#!/usr/bin/env bash
# MCP server @NAME@: @ABOUT@
# JSON-RPC 2.0 over stdio, one message per line. Needs bash and jq, nothing else.
# stdout carries protocol messages only: anything to log goes to stderr.

reply() { jq -nc --argjson id "$1" --argjson result "$2" '{jsonrpc: "2.0", id: $id, result: $result}'; }
refuse() { jq -nc --argjson id "$1" --argjson code "$2" --arg message "$3" '{jsonrpc: "2.0", id: $id, error: {code: $code, message: $message}}'; }

# The tools Claude sees: their names and descriptions enter its context. « ping » is the example
# to replace.
TOOLS='[{"name": "ping", "description": "Answer pong, followed by the text it was given.",
  "inputSchema": {"type": "object", "properties": {"text": {"type": "string"}}}}]'

while IFS= read -r line; do
  [[ -n $line ]] || continue
  if ! method=$(jq -er '.method | strings' <<<"$line" 2>/dev/null); then
    refuse null -32700 "Parse error"
    continue
  fi
  id=$(jq -c '.id // null' <<<"$line")
  case $method in
    initialize)
      reply "$id" "$(jq -c '{protocolVersion: (.params.protocolVersion // "2025-06-18"), capabilities: {tools: {}},
        serverInfo: {name: "@NAME@", version: "0.1.0"}}' <<<"$line")" ;;
    # A notification carries no id and gets no answer.
    notifications/*) ;;
    ping) reply "$id" '{}' ;;
    tools/list) reply "$id" "$(jq -nc --argjson tools "$TOOLS" '{tools: $tools}')" ;;
    tools/call)
      case $(jq -r '.params.name // empty' <<<"$line") in
        ping) reply "$id" "$(jq -c '{content: [{type: "text", text: ("pong " + (.params.arguments.text // ""))}], isError: false}' <<<"$line")" ;;
        *) refuse "$id" -32602 "Unknown tool" ;;
      esac ;;
    *) [[ $id == null ]] || refuse "$id" -32601 "Method not found" ;;
  esac
done
EOF
  )
  template=${template//@NAME@/"$ADD_NAME"}
  printf '%s\n' "${template//@ABOUT@/"$about"}" >"$ADD_DIR/servers/$ADD_NAME.sh"
  mcp_merge "$ADD_NAME" "$(jq -nc --arg s "\${CLAUDE_PLUGIN_ROOT}/servers/$ADD_NAME.sh" '{command: "bash", args: [$s]}')"
}

lsp_check() {
  local ext
  [[ ! -e $ADD_DIR/.lsp.json ]] || jq -e 'type == "object"' "$ADD_DIR/.lsp.json" >/dev/null 2>&1 \
    || die ".lsp.json illisible : à réparer avant d'y ajouter un serveur"
  [[ $(jq -r --arg n "$ADD_NAME" 'has($n)' "$ADD_DIR/.lsp.json" 2>/dev/null) != true ]] || die "le serveur LSP « $ADD_NAME » est déjà déclaré dans .lsp.json"
  required command "un serveur LSP se lance par son binaire"
  [[ ${OPT[command]} != *' '* || ${OPT[command]} == /* ]] || die "command « ${OPT[command]} » : le binaire seul, ses arguments par --arg"
  ((${#EXTS[@]})) || die "un serveur LSP sert au moins une extension : --ext .go=go"
  for ext in "${EXTS[@]}"; do
    [[ $ext =~ ^\.[^=]+=.+$ ]] || die "extension « $ext » hors forme : .<extension>=<langage>, le point en tête"
  done
  ADD_TEST=tests/static/test_lsp_$ADD_SLUG.sh
  ADD_COST="aucun token au repos ; dépend du binaire « ${OPT[command]} » dans le PATH, que le plugin n'installe pas ; le validateur ne lit pas .lsp.json : seule la forme est contrôlée"
}
lsp_test() {
  test_head "LSP server $ADD_NAME: declared in .lsp.json with its binary and at least one extension." "serveur LSP $ADD_NAME" form
  cat <<EOF
ok "serveur déclaré" jq -e '.["$ADD_NAME"] | (.command | type == "string") and (.extensionToLanguage | length > 0)' "\$PLUGIN_ROOT/.lsp.json"
EOF
  test_form ".lsp.json"
  echo finish
}
lsp_write() {
  local f=$ADD_DIR/.lsp.json map
  [[ -f $f ]] || echo '{}' >"$f"
  map=$(printf '%s\n' "${EXTS[@]}" | jq -Rn '[inputs | {key: (split("=")[0]), value: (split("=")[1:] | join("="))}] | from_entries')
  jq --arg n "$ADD_NAME" --arg c "${OPT[command]}" --argjson m "$map" --argjson a "$(json_list "${ARGS[@]}")" \
    '.[$n] = ({command: $c} + (if ($a | length) > 0 then {args: $a} else {} end) + {extensionToLanguage: $m})' \
    "$f" >"$f.tmp" && mv "$f.tmp" "$f"
}

# --- output styles, themes, monitors, workflows ----------------------------------------------

output_style_check() {
  required description "un style de sortie se décrit"
  absent "output-styles/$ADD_NAME.md"
  ADD_TEST=tests/static/test_output_style_$ADD_SLUG.sh
  ADD_COST="aucun token tant qu'il n'est pas choisi ; actif, son texte s'ajoute au prompt système de chaque requête"
}
output_style_test() {
  test_head "Output style $ADD_NAME: a name, a description and instructions." "style de sortie $ADD_NAME" form
  cat <<EOF
file=\$PLUGIN_ROOT/output-styles/$ADD_NAME.md
[[ -f \$file ]] && pass "style présent" || fail "style présent"
same "name de l'en-tête" "\$(fm_value "\$file" name)" "$ADD_NAME"
[[ -n \$(fm_value "\$file" description) ]] && pass "description présente" || fail "description présente"
EOF
  test_form "output-styles/$ADD_NAME.md"
  echo finish
}
output_style_write() {
  mkdir -p "$ADD_DIR/output-styles"
  cat >"$ADD_DIR/output-styles/$ADD_NAME.md" <<EOF
---
name: $ADD_NAME
description: $(block_scalar "${OPT[description]}")
keep-coding-instructions: true
---

Follow this style in every response: $(one_line "${OPT[description]}")
EOF
}

theme_check() {
  absent "themes/$ADD_NAME.json"
  [[ ${OPT[base]:-dark} =~ ^(dark|light)(-daltonized|-ansi)?$ ]] \
    || die "base « ${OPT[base]} » : un thème intégré attendu — dark, light, dark-daltonized, light-daltonized, dark-ansi ou light-ansi"
  ADD_TEST=tests/static/test_theme_$ADD_SLUG.sh
  ADD_COST="aucun token ; le validateur ne lit pas le contenu d'un thème : seule sa forme est contrôlée"
}
theme_test() {
  test_head "Theme $ADD_NAME: a name, a base preset and its overrides." "thème $ADD_NAME" form
  cat <<EOF
ok "thème en forme" jq -e '(.name | type == "string") and (.base | type == "string") and (.overrides | type == "object")' "\$PLUGIN_ROOT/themes/$ADD_NAME.json"
EOF
  test_form "themes/$ADD_NAME.json"
  echo finish
}
theme_write() {
  mkdir -p "$ADD_DIR/themes"
  jq -n --arg n "$ADD_NAME" --arg b "${OPT[base]:-dark}" '{name: $n, base: $b, overrides: {}}' >"$ADD_DIR/themes/$ADD_NAME.json"
}

monitor_check() {
  local f=$ADD_DIR/monitors/monitors.json when=${OPT[when]-}
  required command "un moniteur est une commande shell qui tourne en tâche de fond"
  required description "un moniteur se décrit"
  [[ ! -e $f ]] || jq -e 'type == "array"' "$f" >/dev/null 2>&1 || die "monitors/monitors.json illisible : à réparer avant d'y ajouter un moniteur"
  [[ $(jq -r --arg n "$ADD_NAME" 'any(.[]; .name == $n)' "$f" 2>/dev/null) != true ]] || die "le moniteur « $ADD_NAME » existe déjà"
  [[ ${OPT[command]} != *'${user_config.'* ]] || die "la commande d'un moniteur ne reçoit pas \${user_config.…} : un tel moniteur ne démarre pas"
  if [[ -n $when && $when != always ]]; then
    [[ $when == on-skill-invoke:?* ]] || die "when « $when » hors forme — always ou on-skill-invoke:<skill>"
    [[ -f $ADD_DIR/skills/${when#on-skill-invoke:}/SKILL.md ]] || die "when « $when » : le skill ${when#on-skill-invoke:} n'existe pas dans le plugin"
  fi
  ADD_TEST=tests/static/test_monitor_$ADD_SLUG.sh
  ADD_COST="un processus en tâche de fond pendant toute la session, avec les droits de Soon et hors bac à sable ; chaque ligne qu'il imprime arrive à Claude en notification, en tokens ; ne démarre pas avec -p"
}
monitor_test() {
  test_head "Monitor $ADD_NAME: declared in monitors/monitors.json with its command and description." "moniteur $ADD_NAME" form
  cat <<EOF
ok "moniteur déclaré" jq -e '[.[] | select(.name == "$ADD_NAME")] | length == 1 and (.[0].command | type == "string") and (.[0].description | type == "string")' "\$PLUGIN_ROOT/monitors/monitors.json"
EOF
  test_form "monitors/monitors.json"
  echo finish
}
monitor_write() {
  local f=$ADD_DIR/monitors/monitors.json
  mkdir -p "$ADD_DIR/monitors"
  [[ -f $f ]] || echo '[]' >"$f"
  jq --arg n "$ADD_NAME" --arg c "${OPT[command]}" --arg d "$(one_line "${OPT[description]}")" --arg w "${OPT[when]-}" \
    '. + [{name: $n, command: $c, description: $d} + (if $w == "" then {} else {when: $w} end)]' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
}

workflow_check() {
  required description "un workflow se décrit"
  absent "workflows/$ADD_NAME.js"
  ADD_TEST=tests/static/test_workflow_$ADD_SLUG.sh
  ADD_COST="chaque exécution lance des sous-agents : en tokens, à l'usage ; le validateur ne lit pas le script : seule la forme de meta est contrôlée"
}
workflow_test() {
  test_head "Workflow $ADD_NAME: meta first, a plain literal with a name and a description." "workflow $ADD_NAME" form
  cat <<EOF
file=\$PLUGIN_ROOT/workflows/$ADD_NAME.js
[[ -f \$file ]] && pass "workflow présent" || fail "workflow présent"
grep -qE "name: *['\\"]$ADD_NAME['\\"]" "\$file" 2>/dev/null && pass "meta.name vaut $ADD_NAME" || fail "meta.name vaut $ADD_NAME"
EOF
  test_form "workflows/$ADD_NAME.js"
  echo finish
}
workflow_write() {
  local description
  description=$(one_line "${OPT[description]}" | sed "s/\\\\/\\\\\\\\/g; s/'/\\\\'/g")
  mkdir -p "$ADD_DIR/workflows"
  cat >"$ADD_DIR/workflows/$ADD_NAME.js" <<EOF
export const meta = {
  name: '$ADD_NAME',
  description: '$description',
}

// The body is plain JavaScript with top-level await: agent() runs one subagent, pipeline() one
// per item of a list, parallel() several at once. Replace this single call with the real steps.
const report = await agent('$description')
return report
EOF
}

# --- manifest fields: channels, options, dependencies ----------------------------------------

channel_check() {
  grep -qxF -- "$ADD_NAME" <(mcp_servers) \
    || die "un channel se lie à un serveur MCP du plugin : « $ADD_NAME » n'est pas déclaré dans .mcp.json (forge.sh add <dir> mcp-server $ADD_NAME d'abord)"
  [[ $(jq -r --arg s "$ADD_NAME" '(.channels // []) | any(.[]; .server == $s)' "$ADD_DIR/.claude-plugin/plugin.json") != true ]] \
    || die "un channel est déjà lié au serveur « $ADD_NAME »"
  ADD_TEST=tests/static/test_channel_$ADD_SLUG.sh
  ADD_COST="des messages d'un système extérieur entrent dans la session ; le serveur doit déclarer la capacité de channel ; hors liste approuvée il faut --dangerously-load-development-channels ; non testable sans session"
}
channel_test() {
  test_head "Channel $ADD_NAME: a channels entry of the manifest, bound to an MCP server of the plugin." "channel $ADD_NAME" form
  cat <<EOF
ok "channel déclaré" jq -e '[.channels[]? | select(.server == "$ADD_NAME")] | length == 1' "\$PLUGIN_ROOT/.claude-plugin/plugin.json"
ok "son serveur MCP existe" jq -e '(.mcpServers // .) | has("$ADD_NAME")' "\$PLUGIN_ROOT/.mcp.json"
EOF
  test_form "channels"
  echo finish
}
channel_write() { manifest_edit '.channels = ((.channels // []) + [{server: $s}])' --arg s "$ADD_NAME"; }

option_check() {
  local type=${OPT[type]:-string}
  required title "une option a un libellé"
  required description "une option s'explique"
  [[ $type =~ ^(string|number|boolean|directory|file)$ ]] || die "type d'option « $type » inconnu — string, number, boolean, directory ou file"
  OPT[type]=$type
  [[ $(jq -r --arg k "$ADD_NAME" '(.userConfig // {}) | has($k)' "$ADD_DIR/.claude-plugin/plugin.json") != true ]] || die "l'option « $ADD_NAME » existe déjà"
  ADD_TEST=tests/static/test_option_$ADD_SLUG.sh
  ADD_COST="aucun token ; une question posée à Soon à l'activation du plugin${OPT[sensitive]:+ ; valeur masquée, gardée hors de settings.json}"
}
option_test() {
  test_head "Option $ADD_NAME: a userConfig entry of the manifest, asked when the plugin is enabled." "option $ADD_NAME" form
  cat <<EOF
ok "option déclarée" jq -e '.userConfig["$ADD_NAME"] | (.type | type == "string") and (.title | type == "string") and (.description | type == "string")' "\$PLUGIN_ROOT/.claude-plugin/plugin.json"
EOF
  test_form "userConfig"
  echo finish
}
option_write() {
  manifest_edit '.userConfig = ((.userConfig // {}) + {($k): ({type: $t, title: $l, description: $d} + (if $s == "" then {} else {sensitive: true} end))})' \
    --arg k "$ADD_NAME" --arg t "${OPT[type]}" --arg l "$(one_line "${OPT[title]}")" --arg d "$(one_line "${OPT[description]}")" --arg s "${OPT[sensitive]-}"
}

dependency_check() {
  [[ -z ${OPT[marketplace]-} || ${OPT[marketplace]} =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "marketplace « ${OPT[marketplace]} » hors forme"
  [[ $(jq -r --arg n "$ADD_NAME" '(.dependencies // []) | any(.[]; (if type == "object" then .name else . end | tostring | split("@")[0]) == $n)' \
    "$ADD_DIR/.claude-plugin/plugin.json") != true ]] || die "la dépendance « $ADD_NAME » est déjà déclarée"
  ADD_TEST=tests/static/test_dependency_$ADD_SLUG.sh
  ADD_COST="le plugin ne se charge pas sans $ADD_NAME, activé depuis ${OPT[marketplace]:-la même marketplace} ; ce que cette dépendance ajoute au contexte s'ajoute au sien"
}
dependency_test() {
  test_head "Dependency $ADD_NAME: a plugin that must be enabled for this one to work." "dépendance $ADD_NAME" form
  cat <<EOF
ok "dépendance déclarée" jq -e '[.dependencies[]? | (if type == "object" then .name else . end) | tostring | split("@")[0] | select(. == "$ADD_NAME")] | length == 1' "\$PLUGIN_ROOT/.claude-plugin/plugin.json"
EOF
  test_form "dependencies"
  echo finish
}
dependency_write() { manifest_edit '.dependencies = ((.dependencies // []) + [$d])' --arg d "$ADD_NAME${OPT[marketplace]:+@${OPT[marketplace]}}"; }

# --- eval cases ------------------------------------------------------------------------------

eval_check() {
  required prompt "un cas d'évaluation porte la demande telle que Soon la taperait"
  absent "evals/$ADD_NAME"
  [[ -z ${OPT[skill]-} || -f $ADD_DIR/skills/${OPT[skill]}/SKILL.md ]] || die "le skill « ${OPT[skill]} » n'existe pas dans le plugin"
  ADD_TEST=tests/static/test_eval_$ADD_SLUG.sh
  ADD_COST="rien tant que le cas n'est pas lancé, et plugin-forge ne le lance jamais ; un passage coûte cas × exécutions (3 par défaut) × bras (2 avec la référence sans plugin), plus le juge du grader llm — à plafonner par « claude plugin eval --max-cost-usd »"
}
eval_test() {
  test_head "Eval case $ADD_NAME: a prompt and at least one grader. Written and checked for free, never run here." "cas d'évaluation $ADD_NAME" form
  cat <<EOF
case_dir=\$PLUGIN_ROOT/evals/$ADD_NAME
[[ -s \$case_dir/prompt.md ]] && pass "prompt.md présent" || fail "prompt.md présent"
graders=(\$case_dir/graders/*.md)
[[ -f \${graders[0]} ]] && pass "au moins un grader" || fail "au moins un grader"
EOF
  test_form "evals/$ADD_NAME"
  echo finish
}
eval_write() {
  local c=$ADD_DIR/evals/$ADD_NAME
  mkdir -p "$c/graders"
  printf -- '---\nmax_turns: 10\nallowed_tools: [Read, Glob, Grep, Skill]\n---\n\n%s\n' "${OPT[prompt]}" >"$c/prompt.md"
  printf -- '---\ntype: llm\n---\n\n%s\n' \
    "${OPT[criteria]:-PASS if the response carries out the request completely and correctly.
FAIL if it refuses, answers something else, or leaves the request half done.}" >"$c/graders/criteria.md"
  [[ -z ${OPT[skill]-} ]] || printf -- "---\ntype: tool_used\ntool: Skill\ninput_match: '\"skill\"\\\\s*:\\\\s*\"(?:[\\\\w-]+:)?%s\"'\n---\n" "${OPT[skill]}" >"$c/graders/skill-fired.md"
}

# --- add -------------------------------------------------------------------------------------

# add_run [note]: the generated test, run from the plugin; with --step and a memory, the run
# goes to the journal, the note in front of its decisive line.
add_run() {
  ADD_OUT=$(cd "$ADD_DIR" && bash "$ADD_TEST" 2>&1)
  ADD_CODE=$?
  ADD_LINE=$(grep -v '^[[:space:]]*$' <<<"$ADD_OUT" | tail -n 1)
  [[ -z $ADD_STEP || ! -f $ADD_DIR/$MEMORY/ETAT.md ]] \
    || journal_add "$ADD_DIR" "$ADD_STEP" "bash $ADD_TEST" "$ADD_CODE" "${1:+$1 : }$ADD_LINE"
}

# @cmd add <dir> <sorte> <nom> [options] [--step <n>] — ajoute un composant : son test d'abord, vu rouge, puis le composant ; rien n'est commité ; forge.sh kinds liste les sortes
cmd_add() {
  local kind=${2:-} fn
  (($# >= 3)) || die "usage : add <dir> <sorte> <nom> [options] — forge.sh kinds liste les sortes"
  ADD_DIR=$(abs_dir "$1") || exit 2
  ADD_NAME=$3
  shift 3
  need jq
  [[ -f $ADD_DIR/.claude-plugin/plugin.json ]] || die "$ADD_DIR ne porte pas de plugin (.claude-plugin/plugin.json) : forge.sh scaffold d'abord"
  [[ -n $(kind_field "$kind" 1) ]] || die "sorte « $kind » inconnue — forge.sh kinds liste les sortes"
  add_options "$@"
  if [[ $kind == option ]]; then
    [[ $ADD_NAME =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || die "clé d'option « $ADD_NAME » hors forme : lettres, chiffres et _, sans chiffre en tête"
  else
    [[ $ADD_NAME =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "nom « $ADD_NAME » hors forme : kebab-case, en minuscules, chiffres et tirets"
  fi
  [[ -z ${OPT[step]-} || ${OPT[step]} =~ ^[0-9]+$ ]] || die "--step attend le numéro d'une étape du plan"
  ADD_SLUG=${ADD_NAME//-/_} ADD_STEP=${OPT[step]-} ADD_PLUGIN=$(plugin_name "$ADD_DIR")
  fn=${kind//-/_}

  # Every refusal comes before the first write.
  "${fn}_check"
  absent "$ADD_TEST"
  [[ -f $ADD_DIR/tests/lib.sh && -f $ADD_DIR/tests/components-form.sh ]] \
    || die "le harnais du plugin manque (tests/lib.sh, tests/components-form.sh) : forge.sh check dit ce qui s'écarte du modèle"

  mkdir -p "$(dirname "$ADD_DIR/$ADD_TEST")"
  "${fn}_test" >"$ADD_DIR/$ADD_TEST"
  add_run "avant le composant"
  if ((ADD_CODE == 0)); then
    rm -f "$ADD_DIR/$ADD_TEST" ${ADD_FIXTURE:+"$ADD_DIR/$ADD_FIXTURE"}
    die "le test $ADD_TEST passe avant que le composant existe : il ne prouve rien, rien n'est ajouté"
  fi
  say "rouge : bash $ADD_TEST — $ADD_LINE"
  "${fn}_write"
  add_run
  if ((ADD_CODE == 0)); then
    say "vert : bash $ADD_TEST — $ADD_LINE"
  elif [[ -n $ADD_LOGIC && -z $(grep 'ÉCHEC' <<<"$ADD_OUT" | grep -v 'à attraper') ]]; then
    # The skeleton lets everything through: only the example to catch may still be red.
    say "rouge attendu : $ADD_LINE — le squelette laisse tout passer : écris la logique dans $ADD_LOGIC puis relance « forge.sh run $ADD_DIR ${ADD_STEP:-<étape>} -- bash $ADD_TEST » jusqu'au vert"
  else
    say "$ADD_OUT"
    say "ÉCHEC : le test du composant écrit reste rouge — bash $ADD_TEST"
    return 1
  fi
  say "$kind $ADD_NAME ajouté — rien n'est commité"
  [[ $ADD_COST != *@TOKENS@* ]] || ADD_COST=${ADD_COST//@TOKENS@/"$(always_on "$ADD_NAME" "$(one_line "${OPT[description]-}")")"}
  say "coût : $ADD_COST"
}
