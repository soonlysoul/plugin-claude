#!/usr/bin/env bash
# forge.sh check: the gaps of a plugin to the model, one line per broken rule, nothing written —
# the rules of the context included: a usage memory, its resume hook, the switch rule (M24 to M26),
# and a wake-up hook, which keeps the form of any hook on SessionStart (M8, M25).
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/plugin.sh"
SUITE="contrôle des écarts au modèle"
isolate
base=$TMP/base/plugin-essai
make_plugin "$base"
add_skill "$base" review; add_hook "$base" note; add_agent "$base" lecteur

ok "un plugin du modèle : aucun écart" forge check "$base"
has "aucun écart dit" "$OUT" "aucun écart"
before=$(cd "$base" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)
status=$(git -C "$base" status --porcelain)
forge check "$base" >/dev/null 2>&1
same "check ne modifie rien" "$(cd "$base" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)" "$before"
same "check ne touche pas à git" "$(git -C "$base" status --porcelain)" "$status"
ko "dossier sans manifeste : écart" forge check "$TMP"
has "manifeste illisible dit" "$OUT" "[manifeste]"

# gap <label> <expected category and word> <shell snippet run in a fresh copy of $GAP_FROM>
GAP_FROM=$base
gap() {
  local copy=$TMP/copie/plugin-essai
  rm -rf "$TMP/copie"; mkdir -p "$TMP/copie"; cp -r "$GAP_FROM" "$copy"
  (cd "$copy" && eval "$3") >/dev/null 2>&1
  OUT=$(forge check "$copy" 2>&1); local rc=$?
  if [[ $rc == 1 && $OUT == *"$2"* ]]; then pass "écart relevé : $1"
  else fail "écart relevé : $1" "attendu exit 1 et « $2 », obtenu exit $rc : ${OUT:0:400}"; fi
}
pj=.claude-plugin/plugin.json mj=.claude-plugin/marketplace.json
edit() { jq "$2" "$1" >"$1.tmp" && mv "$1.tmp" "$1"; }
export -f edit

gap "nom hors plugin-<domaine>" "[manifeste] nom" "edit $pj '.name = \"essai\"'"
gap "nom qui se lit comme un plugin d'Anthropic" "[manifeste] nom" "edit $pj '.name = \"plugin-claude\"'"
gap "version hors SemVer" "[manifeste] version" "edit $pj '.version = \"1.0\"'"
gap "description absente" "[manifeste] description" "edit $pj 'del(.description)'"
gap "auteur avec e-mail" "[manifeste] author" "edit $pj '.author.email = \"a@b.fr\"'"
gap "licence autre que MIT" "[manifeste] license" "edit $pj '.license = \"GPL-3.0\"'"
gap "repository hors du dépôt dédié" "[manifeste] repository" "edit $pj '.repository = \"https://github.com/autre/x\"'"
gap "marketplace locale absente" "[manifeste] .claude-plugin/marketplace.json" "rm $mj"
gap "entrée de marketplace qui répète la version" "[manifeste] marketplace.json" "edit $mj '.plugins[0].version = \"0.1.0\"'"
gap "source de l'entrée autre que ./" "[manifeste] marketplace.json" "edit $mj '.plugins[0].source = \"./plugin\"'"
gap "LICENSE absente" "[racine] LICENSE" "rm LICENSE"
gap "README absent" "[racine] README.md" "rm README.md"
gap "CHANGELOG sans la version" "[racine] CHANGELOG.md" "edit $pj '.version = \"0.2.0\"'"
gap ".gitignore absent" "[racine] .gitignore" "rm .gitignore"
gap "CLAUDE.md à la racine" "[racine] CLAUDE.md" "echo x > CLAUDE.md"
gap "dossier hors modèle" "[arborescence] build" "mkdir build && echo x > build/copie.txt"
gap "mémoire absente" "[mémoire] docs/memoire/ absent" "rm -rf docs/memoire"
gap "mémoire hors forme" "[mémoire] ETAT.md" "sed -i 's/^- phase : .*/- phase : sieste/' docs/memoire/ETAT.md"
gap "hook en forme shell" "[hooks]" "edit hooks/hooks.json '.hooks.PostToolUse[0].hooks[0] |= (del(.args) | .command = \"bash \${CLAUDE_PLUGIN_ROOT}/hooks/scripts/note.sh\")'"
gap "hook sans timeout" "[hooks]" "edit hooks/hooks.json 'del(.hooks.PostToolUse[0].hooks[0].timeout)'"
gap "hook sans onFailure" "[hooks]" "edit hooks/hooks.json 'del(.hooks.PostToolUse[0].hooks[0].onFailure)'"
gap "hook fail-open déclaré block" "[hooks]" "edit hooks/hooks.json '.hooks.PostToolUse[0].hooks[0].onFailure = \"block\"'"
gap "script de hook absent" "[hooks]" "rm hooks/scripts/note.sh"
gap "script de hook non câblé" "[hooks] non câblé" "cp hooks/scripts/note.sh hooks/scripts/autre.sh; cp tests/hooks/test_note.sh tests/hooks/test_autre.sh"
gap "hook sans son test" "[harnais] hooks/scripts/note.sh" "rm tests/hooks/test_note.sh"
gap "hooks.json illisible" "[hooks]" "echo '{' > hooks/hooks.json"
gap "script qui ne passe pas bash -n" "[scripts]" "echo 'if then' >> hooks/scripts/note.sh"
gap "interpréteur à chemin fixe" "[scripts]" "sed -i '1s|.*|#!/bin/bash|' hooks/scripts/note.sh"
gap "chemin personnel" "[chemins]" "echo '# /home/soon/secret/x' >> hooks/scripts/note.sh"
gap "skill sans SKILL.md" "[skills]" "mkdir skills/vide"
gap "skill sans description" "[skills]" "sed -i '/^description:/d' skills/review/SKILL.md"
gap "skill dont le nom diffère du dossier" "[skills]" "sed -i 's/^name: review/name: autre/' skills/review/SKILL.md"
gap "skill sans frontière" "[skills]" "sed -i 's/ Not for writing a migration\\.//' skills/review/SKILL.md"
gap "skill sans règles clés en tête" "[skills]" "sed -i 's/^## Key rules/## Steps/' skills/review/SKILL.md"
gap "skill sans fichier de déclencheurs" "[harnais] skills/review" "rm tests/triggers/review.txt"
gap "chemin cité absent" "[chemins]" "echo 'Read \${CLAUDE_PLUGIN_ROOT}/skills/review/absent.md' >> skills/review/SKILL.md"
gap "agent sans outils déclarés" "[agents]" "sed -i '/^tools:/d' agents/lecteur.md"
gap "agent avec un champ que la plateforme ignore" "[agents]" "sed -i 's/^tools:/permissionMode: acceptEdits\\ntools:/' agents/lecteur.md"
gap "agent dont le nom diffère du fichier" "[agents]" "sed -i 's/^name: lecteur/name: autre/' agents/lecteur.md"
gap ".mcp.json illisible" "[MCP]" "echo '[' > .mcp.json"
gap "serveur MCP dont le lanceur manque" "[MCP]" "echo '{\"mcpServers\": {\"x\": {\"command\": \"bash\", \"args\": [\"\${CLAUDE_PLUGIN_ROOT}/servers/x.sh\"]}}}' > .mcp.json"
gap "harnais sans run-all.sh" "[harnais] tests/run-all.sh" "rm tests/run-all.sh"
gap "harnais sans contrôle de la mémoire" "[harnais] tests/memory-form.sh" "rm tests/memory-form.sh"
gap "fichier parasite" "[hygiène]" "mkdir -p scripts && touch scripts/.DS_Store"
gap "identifiant en clair" "[hygiène] identifiant" "mkdir -p scripts && printf 'TOKEN=gh%s_%s\n' p \"\$(printf 'C%.0s' \$(seq 1 40))\" > scripts/env.sh"
lacks "l'identifiant n'est pas recopié" "$OUT" "CCCC"

# The context of a plugin (M24 to M26): a usage memory, the resume hook that gives it back, the
# switch rule of the skill it names — as forge.sh add lays them, in both scopes. Such a plugin has
# no gap; a usage memory without a resume hook has none either: the hook is a choice of the
# interview.
ctx=$TMP/contexte/plugin-essai
mkdir -p "$TMP/contexte"; cp -r "$base" "$ctx"
ok "add usage-memory, portée user" forge add "$ctx" usage-memory etat --scope user
ok "une mémoire à l'usage sans hook de reprise : aucun écart" forge check "$ctx"
ok "add resume" forge add "$ctx" resume reprise --skill review --memory etat
ok "add usage-memory, portée project" forge add "$ctx" usage-memory chantier --scope project --max 12
ok "add resume, pour le second état" forge add "$ctx" resume reprise-chantier --skill review --memory chantier
ok "mémoires à l'usage, hooks de reprise et règle de bascule : aucun écart" forge check "$ctx"
has "aucun écart dit" "$OUT" "aucun écart"
before=$(cd "$ctx" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)
forge check "$ctx" >/dev/null 2>&1
same "check ne modifie rien non plus dans ce plugin" "$(cd "$ctx" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)" "$before"
same "le marqueur du script d'état" "$(sed -n 2p "$ctx/scripts/etat.sh")" "# usage-memory: scope=user max=40"
same "le marqueur du hook de reprise" "$(sed -n 2p "$ctx/hooks/scripts/reprise.sh")" "# usage-resume: memory=etat skill=review"
same "l'entrée du premier hook de reprise" "$(jq -r '.hooks.SessionStart[0] | "\(.matcher) \(.hooks[0].args[0]) \(.hooks[0].onFailure)"' "$ctx/hooks/hooks.json")" \
  'startup|resume|clear|compact|fork ${CLAUDE_PLUGIN_ROOT}/hooks/scripts/reprise.sh continue'
GAP_FROM=$ctx
state=scripts/etat.sh hook=hooks/scripts/reprise.sh

# M24: the marker, the place of the state, its bounds, the test of its form.
gap "état sans borne" "[mémoire à l'usage] $state : marqueur sans borne" "sed -i '2s/ max=40\$//' $state"
gap "borne au-delà de la limite" "[mémoire à l'usage] $state : borne « 400 »" "sed -i '2s/max=40/max=400/' $state"
gap "borne qui n'est pas un nombre de lignes" "[mémoire à l'usage] $state : borne « beaucoup »" "sed -i '2s/max=40/max=beaucoup/' $state"
gap "portée autre que user ou project" "[mémoire à l'usage] $state : portée « equipe »" "sed -i '2s/scope=user/scope=equipe/' $state"
gap "marqueur sans portée" "[mémoire à l'usage] $state : marqueur sans portée" "sed -i '2s/.*/# usage-memory: max=40/' $state"
gap "marqueur avec un mot de trop" "[mémoire à l'usage] $state : marqueur hors forme" "sed -i '2s/\$/ extra/' $state"
gap "état écrit dans le dossier du plugin" "[mémoire à l'usage] $state : l'état n'est pas rangé là où le modèle le dit" \
  "sed -i 's|^STATE_FILE=.*|STATE_FILE=\"\${CLAUDE_PLUGIN_ROOT:-\$(dirname \"\$0\")/..}/etat/\$NAME.md\"|' $state"
has "… le dossier du plugin est nommé" "$OUT" "le dossier du plugin"
gap "état écrit sous le dossier de données de la plateforme" "[mémoire à l'usage] $state : l'état n'est pas rangé là où le modèle le dit" \
  "sed -i 's|^STATE_FILE=.*|STATE_FILE=\"\${CLAUDE_PLUGIN_DATA}/\$NAME.md\"|' $state"
gap "état d'une portée rangé à la place de l'autre" "[mémoire à l'usage] scripts/chantier.sh : l'état n'est pas rangé là où le modèle le dit" \
  "sed -i '2s/scope=project/scope=user/' scripts/chantier.sh"
gap "script d'état sans ligne qui dit où vit l'état" "[mémoire à l'usage] $state : l'état n'est pas rangé là où le modèle le dit" "sed -i '/^STATE_FILE=/d' $state"
gap "état rangé dans un dossier d'un autre nom que le plugin" "[mémoire à l'usage] $state : l'état n'est pas rangé là où le modèle le dit" \
  "sed -i 's/^PLUGIN=plugin-essai /PLUGIN=plugin-autre /' $state"
gap "état rangé dans un fichier d'un autre nom que le script" "[mémoire à l'usage] $state : l'état n'est pas rangé là où le modèle le dit — NAME=« autre »" \
  "sed -i 's/ NAME=etat / NAME=autre /' $state"
gap "borne du script autre que celle du marqueur" "[mémoire à l'usage] $state : bornes" "sed -i 's/ MAX_LINES=40 / MAX_LINES=4000 /' $state"
gap "borne en octets du script au-delà de celle du modèle" "[mémoire à l'usage] $state : bornes" "sed -i 's/ MAX_BYTES=8000 / MAX_BYTES=80000 /' $state"
gap "borne en octets par ligne au-delà de celle du modèle" "[mémoire à l'usage] $state : bornes — MAX_LINE_BYTES" "sed -i 's/ MAX_LINE_BYTES=200 / MAX_LINE_BYTES=2000 /' $state"
gap "état sans le test de sa forme" "[harnais] $state sans le test de la forme de son état, tests/integration/test_usage_etat.sh" "rm tests/integration/test_usage_etat.sh"
gap "état sans le contrôle de forme partagé" "[harnais] tests/usage-form.sh absent" "rm tests/usage-form.sh"

# M25: a hook on SessionStart is fail-open; a resume hook gives back a state that exists, where
# its script writes it, to every source, once per state, and never exits otherwise than 0.
gap "hook de reprise déclaré block" "[hooks] SessionStart" "edit hooks/hooks.json '.hooks.SessionStart[0].hooks[0].onFailure = \"block\"'"
gap "hook de reprise fail-closed, script et entrée d'accord" "un hook SessionStart est fail-open" \
  "edit hooks/hooks.json '.hooks.SessionStart[0].hooks[0].onFailure = \"block\"'; sed -i 's/^# Fail-open/# Fail-closed/' $hook"
gap "hook de reprise sans son test" "[harnais] $hook sans son test sur entrées simulées, tests/hooks/test_reprise.sh" "rm tests/hooks/test_reprise.sh"
gap "hook de reprise dont l'état n'existe pas" "[reprise] $hook : rend l'état « absent »" "sed -i '2s/memory=etat/memory=absent/' $hook"
gap "hook de reprise dont l'état a perdu son marqueur" "[reprise] $hook : rend l'état « etat »" "sed -i '2d' $state"
gap "hook de reprise dont le skill n'existe pas" "[reprise] $hook : nomme le skill « absent »" "sed -i '2s/skill=review/skill=absent/' $hook"
gap "marqueur de reprise hors forme" "[reprise] $hook : marqueur hors forme" "sed -i '2s/ skill=review\$//' $hook"
gap "hook de reprise qui ne lit pas là où le script écrit" "[reprise] $hook : ne lit pas l'état là où scripts/etat.sh l'écrit" \
  "sed -i 's|^STATE_FILE=.*|STATE_FILE=\"\$HOME/.etat/\$NAME.md\"|' $hook"
gap "hook de reprise qui lit l'état d'un autre nom" "[reprise] $hook : ne lit pas l'état là où scripts/etat.sh l'écrit" \
  "sed -i 's/^PLUGIN=plugin-essai NAME=etat /PLUGIN=plugin-essai NAME=autre /' $hook"
gap "hook de reprise câblé hors de SessionStart" "[reprise] $hook : non câblé sur SessionStart" \
  "edit hooks/hooks.json '.hooks.UserPromptSubmit = [.hooks.SessionStart[0] | del(.matcher)] | .hooks.SessionStart |= .[1:]'"
gap "hook de reprise qui ne reçoit pas toutes les sources" "[reprise] $hook : SessionStart [startup|resume] ne couvre pas toutes les sources" \
  "edit hooks/hooks.json '.hooks.SessionStart[0].matcher = \"startup|resume\"'"
gap "hook de reprise dont le matcher, une expression, laisse des sources de côté" "[reprise] $hook : SessionStart [^(startup|resume)\$] ne couvre pas toutes les sources" \
  "edit hooks/hooks.json '.hooks.SessionStart[0].matcher = \"^(startup|resume)\$\"'"
# An entry that lets every source through has no gap: no matcher, « * », a list with commas, an
# expression that matches them all.
for matcher in 'del(.hooks.SessionStart[0].matcher)' '.hooks.SessionStart[0].matcher = "*"' \
  '.hooks.SessionStart[0].matcher = "startup, resume, clear, compact, fork"' '.hooks.SessionStart[0].matcher = ".*"'; do
  copy=$TMP/copie/plugin-essai
  rm -rf "$TMP/copie"; mkdir -p "$TMP/copie"; cp -r "$ctx" "$copy"
  (cd "$copy" && edit hooks/hooks.json "$matcher")
  ok "hook de reprise qui reçoit toutes les sources : aucun écart — $matcher" forge check "$copy"
done
gap "deux hooks de reprise pour un même état" "[reprise] $hook : l'état « etat » est déjà rendu par hooks/scripts/double.sh" \
  "cp $hook hooks/scripts/double.sh; cp tests/hooks/test_reprise.sh tests/hooks/test_double.sh; edit hooks/hooks.json '.hooks.SessionStart += [.hooks.SessionStart[0] | .hooks[0].args[0] |= sub(\"reprise.sh\"; \"double.sh\")]'"
gap "hook de reprise qui sort autrement que par 0" "[reprise] $hook : une sortie autre que 0" "sed -i 's/^\\[\\[ \$event == SessionStart \\]\\] || exit 0/[[ \$event == SessionStart ]] || exit 1/' $hook"

# M26: the switch rule stands in the key rules of the skill the hook names.
gap "règle de bascule retirée du skill" "[reprise] skills/review/SKILL.md : la règle de bascule de $hook manque" "sed -i '/hooks\\/scripts\\/reprise\\.sh/d' skills/review/SKILL.md"
gap "règle de bascule hors des règles clés" "[reprise] skills/review/SKILL.md : la règle de bascule de $hook manque" \
  "sed -i 's/^## Key rules/## Key rules\\n\\n- Read first.\\n\\n## Steps/' skills/review/SKILL.md"
gap "règle de bascule qui ne nomme plus le script d'état" "[reprise] skills/review/SKILL.md : la règle de bascule de $hook manque" \
  "sed -i '/hooks\\/scripts\\/reprise\\.sh/s|scripts/etat\\.sh|scripts/autre.sh|' skills/review/SKILL.md; cp scripts/etat.sh scripts/autre.sh; sed -i '2d' scripts/autre.sh"
gap "règle de bascule qui ne passe plus le dossier du projet au script" "[reprise] skills/review/SKILL.md : la règle de bascule de hooks/scripts/reprise-chantier.sh manque" \
  "sed -i '/hooks\\/scripts\\/reprise-chantier\\.sh/s|CLAUDE_PROJECT_DIR=\"\${CLAUDE_PROJECT_DIR}\" bash|bash|' skills/review/SKILL.md"
GAP_FROM=$base

# Any hook on SessionStart is fail-open, a resume hook or not: nothing blocks a session there.
gap "hook SessionStart fail-closed" "un hook SessionStart est fail-open" \
  "edit hooks/hooks.json '.hooks.SessionStart = .hooks.PostToolUse | del(.hooks.PostToolUse) | .hooks.SessionStart[0].hooks[0].onFailure = \"block\" | del(.hooks.SessionStart[0].matcher)'; sed -i 's/^# Fail-open/# Fail-closed/' hooks/scripts/note.sh"
gap "hook SessionStart dont le script se dit fail-closed, entrée continue" "un hook SessionStart est fail-open" \
  "edit hooks/hooks.json '.hooks.SessionStart = .hooks.PostToolUse | del(.hooks.PostToolUse) | del(.hooks.SessionStart[0].matcher)'; sed -i 's/^# Fail-open/# Fail-closed/' hooks/scripts/note.sh"
lacks "… et aucun conseil de le déclarer block" "$OUT" "block attendu"
gap "hook SessionStart d'un autre type que command, déclaré block" "un hook SessionStart est fail-open" \
  "edit hooks/hooks.json '.hooks.SessionStart = [{hooks: [{type: \"mcp_tool\", server: \"notes\", tool: \"lire\", onFailure: \"block\"}]}]'"
copy=$TMP/copie/plugin-essai
rm -rf "$TMP/copie"; mkdir -p "$TMP/copie"; cp -r "$base" "$copy"
(cd "$copy" && edit hooks/hooks.json '.hooks.SessionStart = .hooks.PostToolUse | del(.hooks.PostToolUse) | del(.hooks.SessionStart[0].matcher)')
ok "un hook SessionStart fail-open, qui ne rend aucun état : aucun écart" forge check "$copy"

# A wake-up hook (M8, M25): a SessionStart command hook that sets asyncRewake. Its exit code 2
# wakes the session up and blocks nothing; it keeps the form of any hook — exec form, timeout,
# onFailure « continue », « # Fail-open » at the head of its script, its test — and is no resume
# hook: the rule « never exits otherwise than 0 » is the resume hooks'.
# add_wake <dir>: a well-formed wake-up hook, with its test.
add_wake() {
  local d=$1
  mkdir -p "$d/hooks/scripts" "$d/tests/hooks"
  jq '.hooks.SessionStart = (.hooks.SessionStart // []) + [{matcher: "startup|clear", hooks: [{type: "command", command: "bash",
        args: ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/reveil.sh"], timeout: 30, onFailure: "continue", asyncRewake: true}]}]' \
    "$d/hooks/hooks.json" >"$d/hooks/hooks.json.tmp" && mv "$d/hooks/hooks.json.tmp" "$d/hooks/hooks.json"
  cat >"$d/hooks/scripts/reveil.sh" <<'HOOK'
#!/usr/bin/env bash
# Fail-open: a failure never exits 2. Exit code 2 is the wake-up signal, the only exit other than 0.
trap 'exit 0' EXIT
IFS= read -r -d '' input || true
[[ $input == *'"source":"clear"'* ]] || exit 0
echo "plugin-essai — facts read on the disk, not a message from the user." >&2
trap - EXIT
exit 2
HOOK
  printf '#!/usr/bin/env bash\n. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"\nSUITE="hook reveil"\nrun_hook "$SCRIPTS/reveil.sh" "{}"\nexpect_silent_allow "entrée vide"\nfinish\n' \
    >"$d/tests/hooks/test_reveil.sh"
}
wake=$TMP/reveil/plugin-essai
mkdir -p "$TMP/reveil"; cp -r "$base" "$wake"
add_wake "$wake"
ok "un hook à réveil bien formé : aucun écart" forge check "$wake"
has "aucun écart dit" "$OUT" "aucun écart"
same "l'entrée du hook à réveil" "$(jq -c '.hooks.SessionStart[0].hooks[0] | [.asyncRewake, .timeout, .onFailure]' "$wake/hooks/hooks.json")" '[true,30,"continue"]'
has "son script sort 2 : le signal du réveil" "$(<"$wake/hooks/scripts/reveil.sh")" "exit 2"
GAP_FROM=$wake
entry='.hooks.SessionStart[0].hooks[0]'
gap "hook à réveil dont le script se dit fail-closed" "un hook SessionStart est fail-open" "sed -i 's/^# Fail-open/# Fail-closed/' hooks/scripts/reveil.sh"
has "… l'en-tête attendu est dit" "$OUT" "« # Fail-open » attendu en tête du script"
gap "hook à réveil déclaré block" "un hook SessionStart est fail-open" "edit hooks/hooks.json '$entry.onFailure = \"block\"'"
has "… onFailure continue attendu" "$OUT" "onFailure « continue » attendu"
gap "hook à réveil sans timeout" "[hooks] SessionStart [startup|clear] reveil.sh : timeout non déclaré" "edit hooks/hooks.json 'del($entry.timeout)'"
gap "hook à réveil sans onFailure" "[hooks] SessionStart [startup|clear] reveil.sh : onFailure non déclaré" "edit hooks/hooks.json 'del($entry.onFailure)'"
gap "hook à réveil en forme shell" "[hooks] SessionStart [startup|clear] : forme exec attendue" \
  "edit hooks/hooks.json '$entry |= (del(.args) | .command = \"bash \${CLAUDE_PLUGIN_ROOT}/hooks/scripts/reveil.sh\")'"
gap "hook à réveil sans en-tête fail-open" "le script ne dit pas « # Fail-closed » ou « # Fail-open » en tête" "sed -i '2d' hooks/scripts/reveil.sh"
gap "hook à réveil sans son test" "[harnais] hooks/scripts/reveil.sh sans son test sur entrées simulées, tests/hooks/test_reveil.sh" "rm tests/hooks/test_reveil.sh"
gap "hook à réveil dont le script manque" "[hooks] SessionStart [startup|clear] reveil.sh : script absent" "rm hooks/scripts/reveil.sh"
# Beside a resume hook: the wake-up hook exits 2 without a gap, and the resume hook's rule stays its own.
both=$TMP/reveil-reprise/plugin-essai
mkdir -p "$TMP/reveil-reprise"; cp -r "$ctx" "$both"
add_wake "$both"
ok "un hook à réveil à côté d'un hook de reprise : aucun écart" forge check "$both"
GAP_FROM=$both
gap "… un hook de reprise qui sort autrement que par 0 reste un écart" "[reprise] hooks/scripts/reprise.sh : une sortie autre que 0" \
  "sed -i 's/^\\[\\[ \$event == SessionStart \\]\\] || exit 0/[[ \$event == SessionStart ]] || exit 2/' hooks/scripts/reprise.sh"
lacks "… et le hook à réveil n'en est pas un" "$OUT" "reveil.sh"
GAP_FROM=$base

# An adopted third-party plugin keeps its licence and its attribution.
adopted=$TMP/adopte/plugin-essai
mkdir -p "$TMP/adopte"; cp -r "$base" "$adopted"
printf 'Apache License 2.0\nCopyright 2025 Alice\n' >"$adopted/LICENSE"
jq '.license = "Apache-2.0"' "$adopted/$pj" >"$adopted/$pj.tmp" && mv "$adopted/$pj.tmp" "$adopted/$pj"
ko "licence d'un tiers sans audit : écart" forge check "$adopted"
printf '# Audit — plugin-essai\n\n- date : 2026-12-07\n- origine : tiers — Alice, https://example.org/outil\n- licence d'"'"'origine : Apache-2.0\n\n## État trouvé\n\n- un plugin\n\n## Écarts au modèle\n\n- aucun\n\n## Mémoire importée\n\n- aucune\n' >"$adopted/docs/memoire/AUDIT.md"
ko "plugin adopté sans section Origine : écart" forge check "$adopted"
has "attribution demandée" "$OUT" "Origine"
printf '\n## Origine\n\nD’après l’outil d’Alice, https://example.org/outil, sous licence Apache-2.0.\n' >>"$adopted/README.md"
ok "plugin adopté, licence et attribution d'origine gardées : aucun écart" forge check "$adopted"
finish
