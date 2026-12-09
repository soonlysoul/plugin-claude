#!/usr/bin/env bash
# resume.sh on simulated inputs: in a managed repository (docs/memoire/ETAT.md at or above the
# session's folder) every SessionStart source receives the resume point read from the disk,
# bounded, and PreCompact the instructions for the compaction summary; silence outside a managed
# repository and once the work is finished; nothing is written; fail-open on everything.
# Everything is built under a temporary directory: no real repository is read or touched.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="hook de reprise"
HOOK="$SCRIPTS/resume.sh"
HOOKS_JSON="$PLUGIN_ROOT/hooks/hooks.json"
isolate
# Without a cwd in its input the hook falls back on the folder it runs from: the suite never runs
# it from the plugin's own repository, which is a managed one.
other=$TMP/ailleurs
mkdir -p "$other/sub"
cd "$other" || exit 2

# session <source> <cwd>: a SessionStart input. compacting <trigger> <cwd>: a PreCompact input.
session() {
  jq -nc --arg s "$1" --arg d "$2" '{session_id: "test", transcript_path: "/work/test.jsonl", cwd: $d,
    hook_event_name: "SessionStart", source: $s, model: "claude-test"}'
}
compacting() {
  jq -nc --arg t "$1" --arg d "$2" '{session_id: "test", transcript_path: "/work/test.jsonl", cwd: $d,
    hook_event_name: "PreCompact", trigger: $t, custom_instructions: null}'
}
# snapshot <dir>: every file with its checksum, and every path: what a write would change.
snapshot() { (cd "$1" && find . -type f -exec cksum {} + | sort -k 3 && find . | sort); }
# expect_point <label>: exit 0, nothing on stderr, and the resume point of the first run.
expect_point() {
  if [[ $HOOK_STATUS == 0 && -z $HOOK_STDERR && -n $point && $HOOK_STDOUT == "$point" ]]; then pass "$1"
  else fail "$1" "attendu le point de reprise, sortie 0 ; obtenu exit $HOOK_STATUS ; stdout : ${HOOK_STDOUT:0:200} ; stderr : ${HOOK_STDERR:0:200}"; fi
}
# expect_bounded <label>: an output of 4,000 bytes and 60 lines at most, cut between two characters.
expect_bounded() {
  local LC_ALL=C lines
  lines=$(grep -c '' <<<"$HOOK_STDOUT")
  if [[ $HOOK_STATUS == 0 && -n $HOOK_STDOUT ]] && ((${#HOOK_STDOUT} <= 4000 && lines <= 60)) \
    && jq -e -Rs 'contains("\ufffd") | not' <<<"$HOOK_STDOUT" >/dev/null 2>&1; then pass "$1"
  else fail "$1" "attendu 4 000 octets et 60 lignes au plus, sans caractère coupé ; obtenu exit $HOOK_STATUS, ${#HOOK_STDOUT} octets, $lines lignes"; fi
}

# A managed plugin cut during the work: step 1 done, step 2 under way and seen red, a blocker open.
d=$TMP/plugin-essai m=$TMP/plugin-essai/docs/memoire
mkdir -p "$d/skills/review"
forge memory-init "$d" créer plugin-essai >/dev/null
forge cadrage-assume "$d" besoin=b nom=plugin-essai composants=c "critères de succès=k" \
  "phrases déclencheuses=p" "phrases proches à ne pas déclencher=q" >/dev/null
for step in Charpente "Skill review" "Hook garde-sql"; do
  forge plan-add "$d" "$step" but fichiers tests/x.sh "bash tests/run-all.sh" "feat: $step" >/dev/null
done
line=$(forge accord-line "$d"); sed -i "s/^- en attente\$/${line//\//\\/}/" "$m/PLAN.md"
forge run "$d" 1 -- false >/dev/null; forge run "$d" 1 -- true >/dev/null
forge step "$d" done 1 >/dev/null
forge step "$d" start 2 >/dev/null
forge run "$d" 2 -- bash -c 'echo "1 réussi, 2 échoués"; exit 1' >/dev/null
forge state "$d" "block=gh introuvable : la PR attend" >/dev/null
# From here on nothing may change in it: the hook writes nothing, and neither does the tool it reads.
before=$(snapshot "$d")
marker=$TMP/avant; : >"$marker"

echo "-- câblage"
entry='{type: "command", command: "bash", args: ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/resume.sh"], timeout: 10, onFailure: "continue"}'
# SessionStart carries a second entry, the wake-up hook (tests/hooks/test_wake.sh): resume.sh keeps
# its own, the first one, alone in it and wired once, for every source.
ok "hooks.json : resume.sh sur SessionStart, toutes les sources, forme exec, fail-open" jq -e "
  .hooks.SessionStart[0] == {matcher: \"startup|resume|clear|compact|fork\", hooks: [$entry]}
  and [.hooks.SessionStart[] | select(any(.hooks[]; .args == $entry.args))] == [.hooks.SessionStart[0]]" "$HOOKS_JSON"
ok "hooks.json : SessionStart ne porte, après resume.sh, que le hook de réveil" jq -e '
  [.hooks.SessionStart[].hooks[].args[0]] == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/resume.sh", "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/wake.sh"]' "$HOOKS_JSON"
ok "hooks.json : resume.sh sur PreCompact, manuel et automatique, forme exec, fail-open" jq -e "
  .hooks.PreCompact == [{matcher: \"manual|auto\", hooks: [$entry]}]" "$HOOKS_JSON"
# A fifth event, Stop, carries one hook: the one that gives way under the launcher
# (tests/hooks/test_yield.sh). resume.sh is not wired there.
ok "hooks.json : la garde et l'accord gardent leur place" jq -e '
  (.hooks | keys) == ["PostToolUse", "PreCompact", "PreToolUse", "SessionStart", "Stop"]
  and .hooks.PreToolUse[0].hooks[0].args == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/guard.sh"]
  and .hooks.PostToolUse[0].hooks[0].args == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/accord.sh"]
  and [.hooks.Stop[].hooks[].args[0]] == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/yield.sh"]' "$HOOKS_JSON"
same "resume.sh : shebang portable" "$(head -n 1 "$HOOK" 2>/dev/null)" '#!/usr/bin/env bash'
ok "resume.sh : déclaré fail-open" grep -q '^# Fail-open' "$HOOK"
ok "resume.sh : bash -n" bash -n "$HOOK"
if [[ -f $HOOK ]] && ! grep -v '^[[:space:]]*#' "$HOOK" | grep -qE 'exit +[1-9]'; then pass "resume.sh : aucune sortie autre que 0, il ne bloque ni une session ni une compaction"
else fail "resume.sh : aucune sortie autre que 0, il ne bloque ni une session ni une compaction"; fi

echo "-- SessionStart dans un dépôt géré : le point de reprise"
run_hook "$HOOK" "$(session startup "$d")"
expect_status "startup : sortie 0" 0
same "startup : rien sur stderr" "$HOOK_STDERR" ""
point=$HOOK_STDOUT
[[ -n $point && $point != '{'* ]] && pass "startup : du texte simple, que la plateforme ajoute au contexte" \
  || fail "startup : du texte simple, que la plateforme ajoute au contexte" "obtenu : ${point:0:200}"
has "le point de reprise nomme le plugin" "$point" "reprise de plugin-essai"
has "le point de reprise nomme le dossier du plugin" "$point" "$d"
has "le point de reprise donne le mode et la phase" "$point" "mode créer, phase travail"
has "le point de reprise donne l'étape suivante" "$point" "étape suivante : 2. Skill review"
has "le point de reprise donne l'état de l'accord" "$point" "accord : valide"
has "le point de reprise dit ce qui reste à demander" "$point" "à demander : rien"
has "le point de reprise donne les blocages" "$point" "blocages : gh introuvable : la PR attend"
has "le point de reprise compte les hypothèses à confirmer" "$point" "hypothèses à confirmer : 12"
has "le point de reprise donne la dernière vérification verte" "$point" "dernière vérification verte : 2026-12-07, étape 1"
has "le point de reprise donne le dernier fait du journal" "$point" "dernier fait du journal : 2026-12-07 | 2 | "
has "le dernier fait est celui du disque" "$point" "1 réussi, 2 échoués"
tool=$(forge resume "$d" --read-only 2>&1)
[[ -n $tool ]] && has "le point de reprise est celui que donne forge.sh resume, tel quel" "$point" "$tool" \
  || fail "le point de reprise est celui que donne forge.sh resume, tel quel" "forge.sh resume --read-only n'a rien rendu"
has "consigne : le disque fait foi" "$point" "disk is the authority"
has "consigne : rien de consigné n'est redemandé" "$point" "forge.sh cadrage-pending"
has "consigne : le parcours de plugin-forge, à la phase nommée" "$point" "$PLUGIN_ROOT/docs/PARCOURS.md"
has "consigne : l'outil de plugin-forge" "$point" "$PLUGIN_ROOT/scripts/forge.sh"
has "consigne : un contexte ne fait qu'une étape" "$point" "forge.sh handoff"
# The takeover: the last instruction, one line, for the session a /clear or the launcher opened.
takeover=$(grep -F 'forge.sh takeover' <<<"$point")
same "consigne : la relève est nommée, sur une seule ligne" "$(grep -cF 'forge.sh takeover' <<<"$point")" "1"
has "consigne : la relève — la commande et le dossier du plugin" "$takeover" "\`forge.sh takeover $d\`"
has "consigne : la relève — pour une session qu'un /clear de Soon vient d'ouvrir" "$takeover" "a /clear of Soon's"
has "consigne : la relève — ou que le lanceur vient d'ouvrir" "$takeover" "or the launcher has just opened"
has "consigne : la relève — là où le travail autonome est en cours" "$takeover" "where the autonomous work is under way"
has "consigne : la relève — sous un accord valide" "$takeover" "under a valid approval"
has "consigne : la relève — la session prend la relève" "$takeover" "takes over with"
same "consigne : la relève est la dernière ligne du point de reprise" "$(tail -n 1 <<<"$point")" "$takeover"
same "consigne : une seule phrase" "$(grep -o '[.;:!?] ' <<<"$takeover " | grep -c '[.!?]')" "1"
for source in resume clear compact fork; do
  run_hook "$HOOK" "$(session "$source" "$d")"
  expect_point "source $source : le même point de reprise, sortie 0"
done
run_hook "$HOOK" "$(session startup "$d/skills/review")"
expect_point "depuis un sous-dossier du dépôt géré : le même point de reprise"
run_hook "$HOOK" "$(session resume "$d/")"
expect_point "cwd avec une barre finale : le même point de reprise"
run_hook "$HOOK" "$(session startup "$d/dossier/supprimé")"
expect_point "cwd qui n'existe plus, sous le dépôt géré : le même point de reprise"

# Cut during the interview: what is still to ask is listed, what is recorded is not.
i=$TMP/plugin-interview
mkdir -p "$i"
forge memory-init "$i" créer plugin-interview >/dev/null
forge state "$i" phase=interview >/dev/null
forge cadrage-set "$i" besoin dit "relire les migrations SQL" >/dev/null
run_hook "$HOOK" "$(session startup "$i")"
has "pendant l'interview : mode et phase" "$HOOK_STDOUT" "mode créer, phase interview"
has "pendant l'interview : accord en attente" "$HOOK_STDOUT" "accord : attente"
asked=$(grep '^à demander : ' <<<"$HOOK_STDOUT")
has "pendant l'interview : une ligne encore à demander est listée" "$asked" "critères de succès"
[[ -n $asked ]] && lacks "pendant l'interview : une ligne consignée n'est pas redemandée" "$asked" "besoin" \
  || fail "pendant l'interview : une ligne consignée n'est pas redemandée" "aucune ligne « à demander »"

echo "-- critère a : une session neuve reçoit le point de reprise sans question ; ailleurs, rien"
# A fresh session knows nothing but the disk: no variable of this suite reaches the hook.
run_hook "$HOOK" "$(session startup "$d")" -i "PATH=$PATH"
expect_point "dans un dépôt géré, une session neuve reçoit le point de reprise"
[[ -n $HOOK_STDOUT ]] && lacks "le point de reprise arrive sans question" "$HOOK_STDOUT" "?" \
  || fail "le point de reprise arrive sans question" "aucune sortie"
run_hook "$HOOK" "$(session startup "$other")" -i "PATH=$PATH"
expect_silent_allow "hors d'un dépôt géré, une session neuve ne reçoit rien"

echo "-- PreCompact dans un dépôt géré : la consigne du résumé"
summary=""
for trigger in manual auto; do
  run_hook "$HOOK" "$(compacting "$trigger" "$d")"
  expect_status "PreCompact $trigger : sortie 0, la compaction n'est jamais bloquée" 0
  same "PreCompact $trigger : rien sur stderr" "$HOOK_STDERR" ""
  [[ -n $HOOK_STDOUT && $HOOK_STDOUT != '{'* ]] && pass "PreCompact $trigger : du texte simple, consigne du résumé" \
    || fail "PreCompact $trigger : du texte simple, consigne du résumé" "obtenu : ${HOOK_STDOUT:0:200}"
  has "PreCompact $trigger : le résumé garde le dossier du plugin" "$HOOK_STDOUT" "$d"
  has "PreCompact $trigger : le résumé garde le nom du plugin" "$HOOK_STDOUT" "plugin-essai"
  has "PreCompact $trigger : le résumé garde le mode" "$HOOK_STDOUT" "mode créer"
  has "PreCompact $trigger : le résumé garde la phase" "$HOOK_STDOUT" "phase travail"
  has "PreCompact $trigger : le résumé garde l'étape en cours" "$HOOK_STDOUT" "2. Skill review"
  has "PreCompact $trigger : … et ce qu'il en reste" "$HOOK_STDOUT" "what is left of it"
  has "PreCompact $trigger : ce qui n'est pas encore écrit avec forge.sh" "$HOOK_STDOUT" "forge.sh (run, journal, decide, plan-note)"
  has "PreCompact $trigger : les passages rouges et verts non écrits" "$HOOK_STDOUT" "red or green run"
  has "PreCompact $trigger : après la compaction, le disque fait foi" "$HOOK_STDOUT" "forge.sh resume"
  expect_bounded "PreCompact $trigger : consigne bornée"
  [[ $trigger == manual ]] && summary=$HOOK_STDOUT
done
[[ -n $summary ]] && same "PreCompact : la même consigne, manuel ou automatique" "$HOOK_STDOUT" "$summary" \
  || fail "PreCompact : la même consigne, manuel ou automatique" "aucune sortie"

echo "-- hors d'un dépôt géré : silence"
run_hook "$HOOK" "$(session startup "$other")"
expect_silent_allow "SessionStart startup hors d'un dépôt géré"
run_hook "$HOOK" "$(session compact "$other/sub")"
expect_silent_allow "SessionStart compact hors d'un dépôt géré, depuis un sous-dossier"
run_hook "$HOOK" "$(compacting auto "$other")"
expect_silent_allow "PreCompact hors d'un dépôt géré"
mkdir -p "$TMP/sans-etat/docs/memoire"
run_hook "$HOOK" "$(session startup "$TMP/sans-etat")"
expect_silent_allow "docs/memoire/ sans ETAT.md : rien à reprendre"
run_hook "$HOOK" "$(session startup "$TMP/absent/sous-dossier")"
expect_silent_allow "cwd qui n'existe pas"

echo "-- phase terminé : silence"
over=$TMP/plugin-fini
cp -R "$d" "$over"
forge state "$over" phase=terminé >/dev/null
has "le plugin d'essai est en phase terminé" "$(cat "$over/docs/memoire/ETAT.md")" "- phase : terminé"
run_hook "$HOOK" "$(session startup "$over")"
expect_silent_allow "SessionStart en phase terminé"
run_hook "$HOOK" "$(session compact "$over/skills/review")"
expect_silent_allow "SessionStart en phase terminé, depuis un sous-dossier"
run_hook "$HOOK" "$(compacting manual "$over")"
expect_silent_allow "PreCompact en phase terminé"

echo "-- chemin rapide : les seuls builtins de bash"
# PATH is empty, and every command bash would look up there lands in the trap.
command_not_found_handle() { printf '%s\n' "$1" >>"$RESUME_TEST_LOOKUPS"; return 127; }
export -f command_not_found_handle
export RESUME_TEST_LOOKUPS=$TMP/commandes-cherchees
empty=$TMP/bin-vide
mkdir -p "$empty"
: >"$RESUME_TEST_LOOKUPS"
run_hook "$HOOK" "$(session startup "$other")" "PATH=$empty"
expect_silent_allow "PATH vide, SessionStart hors d'un dépôt géré"
run_hook "$HOOK" "$(compacting manual "$other")" "PATH=$empty"
expect_silent_allow "PATH vide, PreCompact hors d'un dépôt géré"
run_hook "$HOOK" "$(session startup "$over")" "PATH=$empty"
expect_silent_allow "PATH vide, phase terminé"
same "hors d'un dépôt géré et en phase terminé : aucune commande cherchée" "$(<"$RESUME_TEST_LOOKUPS")" ""
# The trace of the same run: no command substitution (++), no command run by its path (+ /…).
trace=$(printf '%s' "$(session startup "$other")" | PATH=$empty PS4='+ ' "$BASH" -x "$HOOK" 2>&1 >/dev/null)
if [[ $trace == '+ '* ]] && ! grep -qE '^\+\+|^\+ /' <<<"$trace"; then pass "hors d'un dépôt géré : ni sous-shell ni sous-processus"
else fail "hors d'un dépôt géré : ni sous-shell ni sous-processus" "trace : ${trace:0:400}"; fi
# In a managed repository the same trap sees the tool look for its commands: it proves the trap
# bites. The tool cannot run there: the hook falls back on ETAT.md, read with builtins.
run_hook "$HOOK" "$(session startup "$d")" "PATH=$empty"
expect_status "PATH vide dans un dépôt géré : sortie 0" 0
same "PATH vide dans un dépôt géré : rien sur stderr" "$HOOK_STDERR" ""
[[ -s $RESUME_TEST_LOOKUPS ]] && pass "le piège mord : dans un dépôt géré, l'outil cherche ses commandes" \
  || fail "le piège mord : dans un dépôt géré, l'outil cherche ses commandes"
has "repli sans l'outil : le dossier du plugin" "$HOOK_STDOUT" "$d"
has "repli sans l'outil : la phase, lue dans ETAT.md" "$HOOK_STDOUT" "- phase : travail"
has "repli sans l'outil : l'étape suivante, lue dans ETAT.md" "$HOOK_STDOUT" "- étape suivante : 2. Skill review"
has "repli sans l'outil : les blocages, lus dans ETAT.md" "$HOOK_STDOUT" "- gh introuvable : la PR attend"
has "repli sans l'outil : les consignes restent" "$HOOK_STDOUT" "forge.sh cadrage-pending"
has "repli sans l'outil : la relève reste nommée" "$HOOK_STDOUT" "\`forge.sh takeover $d\`"
lacks "repli sans l'outil : aucune ligne à valeur vide" "$HOOK_STDOUT" "mode , phase"
: >"$RESUME_TEST_LOOKUPS"
run_hook "$HOOK" "$(compacting auto "$d")" "PATH=$empty"
[[ -n $summary ]] && same "PATH vide : la consigne du résumé sort quand même" "$HOOK_STDOUT" "$summary" \
  || fail "PATH vide : la consigne du résumé sort quand même" "aucune sortie"
same "PreCompact dans un dépôt géré : aucune commande cherchée, les seuls builtins" "$(<"$RESUME_TEST_LOOKUPS")" ""
unset -f command_not_found_handle
unset RESUME_TEST_LOOKUPS

echo "-- sans jq"
# Everything `forge.sh resume` runs, and no jq: neither the hook nor the resume point needs it.
nojq=$TMP/bin-sans-jq
mkdir -p "$nojq"
for tool in git sed awk grep head tail tr cut cat sort uniq seq wc date dirname; do ln -s "$(command -v "$tool")" "$nojq/$tool"; done
run_hook "$HOOK" "$(session startup "$d")" "PATH=$nojq"
expect_point "jq absent : le même point de reprise"
run_hook "$HOOK" "$(session startup "$other")" "PATH=$nojq"
expect_silent_allow "jq absent, hors d'un dépôt géré"

echo "-- entrées illisibles : fail-open"
run_hook "$HOOK" ''
expect_silent_allow "entrée vide, hors d'un dépôt géré"
run_hook "$HOOK" 'ceci n est pas du JSON'
expect_silent_allow "entrée qui n'est pas du JSON"
run_hook "$HOOK" '{"hook_event_name": "SessionStart", "source": "startup", "cwd": "'"$d"
expect_silent_allow "JSON tronqué au milieu du cwd"
run_hook "$HOOK" '{"hook_event_name": ["SessionStart"], "cwd": 42}'
expect_silent_allow "cwd et événement qui ne sont pas des textes"
run_hook "$HOOK" '{"hook_event_name": "SessionStart", "source": "startup", "cwd": "plugin-essai/skills"}'
expect_silent_allow "cwd relatif"
run_hook "$HOOK" "$(jq -nc --arg d "$d" '{hook_event_name: "Stop", cwd: $d}')"
expect_silent_allow "un autre événement, dans un dépôt géré"
# Without a cwd: the project's folder, then the folder the hook runs from.
run_hook "$HOOK" '{"hook_event_name": "SessionStart", "source": "startup"}' "CLAUDE_PROJECT_DIR=$d/skills"
expect_point "sans cwd : le dossier du projet"
cd "$d/skills/review" || exit 2
run_hook "$HOOK" '{"hook_event_name": "SessionStart", "source": "startup"}'
expect_point "sans cwd ni dossier de projet : le dossier courant"
run_hook "$HOOK" ''
expect_point "entrée vide, depuis un dépôt géré : le point de reprise"
cd "$other" || exit 2
broken=$TMP/plugin-casse
cp -R "$d" "$broken"
: >"$broken/docs/memoire/ETAT.md"
run_hook "$HOOK" "$(session startup "$broken")"
expect_status "ETAT.md vide : sortie 0" 0
same "ETAT.md vide : rien sur stderr" "$HOOK_STDERR" ""
run_hook "$HOOK" "$(compacting auto "$broken")"
expect_status "ETAT.md vide, PreCompact : sortie 0" 0
cp "$m/ETAT.md" "$broken/docs/memoire/ETAT.md"
chmod 000 "$broken/docs/memoire/ETAT.md"
if [[ -r $broken/docs/memoire/ETAT.md ]]; then skip "ETAT.md illisible" "ce compte lit tout, les droits n'y font rien"
else
  run_hook "$HOOK" "$(session startup "$broken")"
  expect_silent_allow "ETAT.md illisible, SessionStart"
  run_hook "$HOOK" "$(compacting manual "$broken")"
  expect_silent_allow "ETAT.md illisible, PreCompact"
fi
chmod 644 "$broken/docs/memoire/ETAT.md"

echo "-- sortie bornée"
# The last journal fact, oversized: 20,000 bytes of two-byte characters, from an even then an odd
# offset, so that a cut counted in bytes would fall inside a character at least once.
big=$TMP/plugin-gros
for shift in "" x; do
  label="dernier fait démesuré"
  [[ -z $shift ]] || label+=", décalé d'un octet"
  rm -rf "$big"; cp -R "$d" "$big"
  printf '2026-12-07 | 2 | bash tests/x.sh | 1 | %s%s\n' "$shift" "$(printf 'é%.0s' {1..10000})" >>"$big/docs/memoire/JOURNAL.md"
  run_hook "$HOOK" "$(session startup "$big")"
  expect_bounded "$label : sortie bornée"
  has "$label : son début est là" "$HOOK_STDOUT" "dernier fait du journal : 2026-12-07 | 2 | bash tests/x.sh | 1 | ${shift}ééé"
  has "$label : la coupe est dite" "$HOOK_STDOUT" "é…"
  has "$label : les autres lignes restent" "$HOOK_STDOUT" "accord : valide"
  has "$label : les consignes restent" "$HOOK_STDOUT" "forge.sh handoff"
  has "$label : la relève reste nommée, en dernière ligne" "$(tail -n 1 <<<"$HOOK_STDOUT")" "\`forge.sh takeover $big\`"
done
# An ETAT.md far beyond its form, read without the tool: lines and bytes are capped all the same.
rm -rf "$big"; cp -R "$d" "$big"
euros=$(printf '€%.0s' {1..40})
for n in {1..400}; do printf -- '- blocage %d : %s\n' "$n" "$euros"; done >>"$big/docs/memoire/ETAT.md"
run_hook "$HOOK" "$(session startup "$big")" "PATH=$empty"
expect_bounded "ETAT.md démesuré, lu sans l'outil : sortie bornée"
has "ETAT.md démesuré : le début de l'état est là" "$HOOK_STDOUT" "- étape suivante : 2. Skill review"
has "ETAT.md démesuré : la coupe renvoie au disque" "$HOOK_STDOUT" "docs/memoire/ETAT.md"
has "ETAT.md démesuré : les consignes restent" "$HOOK_STDOUT" "forge.sh handoff"
has "ETAT.md démesuré : la relève reste nommée, en dernière ligne" "$(tail -n 1 <<<"$HOOK_STDOUT")" "\`forge.sh takeover $big\`"
# A plugin in a deep folder, its path over 200 bytes, and an oversized last fact: the instructions
# name that folder five times and still come whole — the resume point takes what they leave.
deep=$TMP/$(printf 'dossier-profond-%.0s' {1..12})/plugin-essai
mkdir -p "$(dirname "$deep")"; cp -R "$d" "$deep"
printf '2026-12-07 | 2 | bash tests/x.sh | 1 | %s\n' "$(printf 'é%.0s' {1..10000})" >>"$deep/docs/memoire/JOURNAL.md"
run_hook "$HOOK" "$(session clear "$deep")"
expect_bounded "dossier profond, dernier fait démesuré : sortie bornée"
has "dossier profond : le point de reprise est là" "$HOOK_STDOUT" "étape suivante : 2. Skill review"
has "dossier profond : les consignes restent" "$HOOK_STDOUT" "\`forge.sh handoff $deep\`"
has "dossier profond : la relève reste nommée, en dernière ligne" "$(tail -n 1 <<<"$HOOK_STDOUT")" "\`forge.sh takeover $deep\`"
# An oversized next step: the instructions for the summary stay bounded too.
rm -rf "$big"; cp -R "$d" "$big"
sed -i "s/^- étape suivante : .*/- étape suivante : 2. $(printf 'é%.0s' {1..9000})/" "$big/docs/memoire/ETAT.md"
run_hook "$HOOK" "$(compacting auto "$big")"
expect_bounded "étape démesurée : consigne du résumé bornée"
has "étape démesurée : la consigne reste entière" "$HOOK_STDOUT" "forge.sh resume"

echo "-- rien n'est écrit"
same "le dépôt géré est le même, octet pour octet, après tous ces passages" "$(snapshot "$d")" "$before"
same "aucun fichier du dépôt géré n'a été réécrit" "$(find "$d" -newer "$marker")" ""
# A cut between two writes: PLAN.md says step 2 is done, ETAT.md was not rewritten, and the day has
# changed. `forge.sh resume` would put ETAT.md right; the hook says what the plan says and writes nothing.
late=$TMP/plugin-retard
cp -R "$d" "$late"
sed -i '/^### 2\. /,/^### 3\. /s/^- statut : en cours$/- statut : fait/' "$late/docs/memoire/PLAN.md"
has "ETAT.md en retard sur le plan" "$(cat "$late/docs/memoire/ETAT.md")" "- étape suivante : 2. Skill review"
before_late=$(snapshot "$late")
mkdir -p "$TMP/tmp-du-hook"
run_hook "$HOOK" "$(session startup "$late")" FORGE_TODAY=2026-12-08 "TMPDIR=$TMP/tmp-du-hook" "HOME=$TMP/user-home"
has "le hook dit l'étape du plan, pas celle d'un ETAT.md en retard" "$HOOK_STDOUT" "étape suivante : 3. Hook garde-sql"
same "… sans remettre ETAT.md d'accord avec le plan : il n'écrit rien" "$(snapshot "$late")" "$before_late"
run_hook "$HOOK" "$(compacting auto "$late")" FORGE_TODAY=2026-12-08 "TMPDIR=$TMP/tmp-du-hook" "HOME=$TMP/user-home"
same "PreCompact n'écrit rien non plus" "$(snapshot "$late")" "$before_late"
same "rien ne reste dans le dossier temporaire" "$(ls -A "$TMP/tmp-du-hook")" ""
[[ ! -e $TMP/user-home ]] && pass "rien n'est créé dans le dossier personnel" || fail "rien n'est créé dans le dossier personnel"
OUT=$(FORGE_TODAY=2026-12-08 forge resume "$late" --read-only 2>&1)
has "forge.sh resume --read-only dit l'étape du plan" "$OUT" "étape suivante : 3. Hook garde-sql"
same "forge.sh resume --read-only n'écrit rien" "$(snapshot "$late")" "$before_late"
ko "forge.sh resume refuse une option inconnue" forge resume "$late" --ecrit
same "… sans rien écrire" "$(snapshot "$late")" "$before_late"
ok "forge.sh resume, sans option, remet ETAT.md d'accord avec le plan" forge resume "$late"
has "… l'étape suivante y est celle du plan" "$(cat "$late/docs/memoire/ETAT.md")" "- étape suivante : 3. Hook garde-sql"

echo "-- latence hors d'un dépôt géré"
once() { printf '%s' "$1" | "$BASH" "$HOOK"; }
latency() {
  local ms
  ms=$(median_ms 15 once "$2")
  if [[ -f $HOOK ]] && ((ms < 10)); then pass "médiane ${ms} ms < 10 ms : $1"; else fail "médiane sous 10 ms : $1" "mesuré ${ms} ms"; fi
}
latency "SessionStart startup" "$(session startup "$other")"
latency "SessionStart compact, depuis un sous-dossier" "$(session compact "$other/sub")"
latency "PreCompact" "$(compacting auto "$other")"
latency "SessionStart en phase terminé" "$(session startup "$over")"
finish
