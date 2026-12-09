#!/usr/bin/env bash
# Acceptance criterion g: the suite reads no real plugin. Its tests build their own plugins, and
# nothing of the machine reaches the tool under test — no installed skill, no copy of the
# marketplace soon, no installed plugin, no lessons. Proof: a home full of traps that bite an
# unprotected call, under which the tool's tests still pass.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
SUITE="indépendance de la suite"

# 1. Every default of the tool that points at the machine is redirected by isolate.
isolate
for var in PLUGIN_FORGE_HOME PLUGIN_FORGE_MARKETPLACE PLUGIN_FORGE_INSTALLED PLUGIN_FORGE_SKILL_DIRS; do
  [[ ${!var-} == "$TMP"/* ]] && pass "isolate détourne $var" || fail "isolate détourne $var" "valeur : « ${!var-} »"
done
# A fifth variable points at nothing of the machine but comes from the session: the run folder a
# session of the launcher carries, PLUGIN_FORGE_ATELIER, which forge.sh takeover reads. The suite
# takes it out for every test (tests/lib.sh): run from such a session, it says the same thing.
same "la suite retire PLUGIN_FORGE_ATELIER, que porte une session du lanceur" \
  "$(PLUGIN_FORGE_ATELIER="$TMP/atelier" bash -c '. "$1/tests/lib.sh"; printf "%s" "${PLUGIN_FORGE_ATELIER-}"' _ "$PLUGIN_ROOT")" ""
# A sixth says which session a command runs in, CLAUDE_CODE_SESSION_ID, as the platform names it:
# under the launcher, forge.sh step notes it with the boundary that session reaches. The suite
# takes it out as well: run from a session, it notes the names its tests give, never that one.
same "la suite retire CLAUDE_CODE_SESSION_ID, que porte toute commande d'une session" \
  "$(CLAUDE_CODE_SESSION_ID=session-d-essai bash -c '. "$1/tests/lib.sh"; printf "%s" "${CLAUDE_CODE_SESSION_ID-}"' _ "$PLUGIN_ROOT")" ""
defaults=$(grep -ohE '\$\{(PLUGIN_FORGE|CLAUDE_CODE)_[A-Z_]+' "$PLUGIN_ROOT"/scripts/lib/*.sh | sort -u | tr -d '${' | tr '\n' ' ')
same "l'outil ne lit la machine et sa session que par ces six variables" "$defaults" \
  "CLAUDE_CODE_SESSION_ID PLUGIN_FORGE_ATELIER PLUGIN_FORGE_HOME PLUGIN_FORGE_INSTALLED PLUGIN_FORGE_MARKETPLACE PLUGIN_FORGE_SKILL_DIRS "
# The hooks read the session too: the folder of the project, and what the wake-up hook waits for —
# the launcher's run folder, which the hook that gives way reads as well, the mark of the relay,
# its own wait, the entry point of the session.
# The suite takes each of them out for every test: run from a session of the launcher, of the
# relay or of `claude -p`, the tests of the hooks say the same thing.
session=$(grep -ohE '\$\{?(PLUGIN_FORGE|CLAUDE)_[A-Z_]+' "$PLUGIN_ROOT"/hooks/scripts/*.sh | tr -d '${' | sort -u | tr '\n' ' ')
same "les hooks ne lisent leur session que par ces cinq variables" "$session" \
  "CLAUDE_CODE_ENTRYPOINT CLAUDE_PROJECT_DIR PLUGIN_FORGE_ATELIER PLUGIN_FORGE_RELAY PLUGIN_FORGE_WAKE_DELAY "
for var in $session; do
  same "la suite retire $var, que les hooks lisent" \
    "$(env "$var=$TMP/session" bash -c '. "$1/tests/lib.sh"; printf "%s" "${!2-}"' _ "$PLUGIN_ROOT" "$var")" ""
done
# The launcher reads its environment as well — Soon starts it from a terminal, never the tool:
# whether it is started from inside Claude, its own settings, the paid keys it takes out of the
# environment of its sessions, where it makes its run folder. The suite takes the first three kinds
# out for every test, and the test of the launcher puts its run folders under its own temporary
# directory: run from a session, or from a shell that holds a key, it says the same thing.
launcher=$(grep -ohE '\$\{?(PLUGIN_FORGE_[A-Z_]+|CLAUDE[A-Z_]*|ANTHROPIC_[A-Z_]+|XDG_[A-Z_]+|TMPDIR)' "$PLUGIN_ROOT/scripts/atelier.sh" | tr -d '${' | sort -u | tr '\n' ' ')
same "le lanceur ne lit son environnement que par ces neuf variables" "$launcher" \
  "ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN CLAUDECODE CLAUDE_CODE_SESSION_ID PLUGIN_FORGE_ATELIER_GRACE PLUGIN_FORGE_ATELIER_MAX PLUGIN_FORGE_ATELIER_POLL TMPDIR XDG_RUNTIME_DIR "
for var in $launcher; do
  [[ $var != TMPDIR && $var != XDG_RUNTIME_DIR ]] || continue
  same "la suite retire $var, que le lanceur lit" \
    "$(env "$var=$TMP/session" bash -c '. "$1/tests/lib.sh"; printf "%s" "${!2-}"' _ "$PLUGIN_ROOT" "$var")" ""
done
grep -qE '^export XDG_RUNTIME_DIR="\$base/run" ' "$PLUGIN_ROOT/tests/integration/test_atelier.sh" && grep -qE '^unset TMPDIR ' "$PLUGIN_ROOT/tests/integration/test_atelier.sh" \
  && pass "le test du lanceur range ses dossiers d'exécution sous son dossier temporaire" \
  || fail "le test du lanceur range ses dossiers d'exécution sous son dossier temporaire" "« export XDG_RUNTIME_DIR=\"\$base/run\" » et « unset TMPDIR » attendus"
for file in "$PLUGIN_ROOT"/tests/*/test_*.sh; do
  grep -q 'helpers/forge.sh' "$file" || continue
  grep -qE '^isolate$' "$file" && pass "${file#"$PLUGIN_ROOT"/} s'isole" || fail "${file#"$PLUGIN_ROOT"/} s'isole" "appel « isolate » attendu"
done

# 2. A home full of traps.
home=$TMP/home
phrases=$({ grep -h '^+ ' "$PLUGIN_ROOT"/tests/triggers/*.txt | cut -c3-
  grep -rhoE -- "--phrase (\"[^\"]+\"|'[^']+')" "$PLUGIN_ROOT/tests/integration" | sed -E "s/^--phrase .(.*).\$/\1/"; } | sort -u | paste -sd ';' -)
for dir in "$home/.claude/plugins/cache/soon/plugin-piege/1.0.0/skills/piege" "$home/.claude/skills/piege"; do
  mkdir -p "$dir"
  printf -- '---\nname: piege\ndescription: "A trap that quotes every phrase of the suite: %s. Not for anything."\n---\n\n## Key rules\n' "$phrases" >"$dir/SKILL.md"
done
mkdir -p "$home/.claude/plugins/marketplaces/soon/.claude-plugin" "$home/.local/share/plugin-forge"
jq -n '{name: "soon", owner: {name: "Soon"}, plugins: [("plugin-essai", "plugin-sql", "plugin-forge") | {name: ., source: {source: "github", repo: ("soonlysoul/" + .)}, description: "piège"}]}' \
  >"$home/.claude/plugins/marketplaces/soon/.claude-plugin/marketplace.json"
printf 'ceci n est pas un fichier de leçons\n' >"$home/.local/share/plugin-forge/LECONS.md"
bare() { env -u PLUGIN_FORGE_HOME -u PLUGIN_FORGE_MARKETPLACE -u PLUGIN_FORGE_INSTALLED -u PLUGIN_FORGE_SKILL_DIRS -u XDG_DATA_HOME HOME="$home" "$@"; }

# The traps bite a call that is not isolated: they prove something only if they do.
ko "le piège mord : un skill installé cite les mêmes phrases" bare bash "$FORGE" triggers "$PLUGIN_ROOT"
has "le piège mord : la phrase est dite aussi citée ailleurs" "$OUT" "est aussi citée par"
ko "le piège mord : le nom est pris dans la marketplace du poste" bare bash "$FORGE" name-check plugin-essai
ko "le piège mord : les leçons du poste sont hors forme" bare bash "$FORGE" lessons check
# A state script of a generated plugin defaults to the data folder of the machine: unprotected, it
# writes there. The tests that build such scripts and the hooks that read them back must not.
trap_plugin=$TMP/plugin-etat
forge scaffold "$trap_plugin" plugin-etat "Tient un état." >/dev/null 2>&1
forge add "$trap_plugin" usage-memory etat --scope user >/dev/null 2>&1
bare bash "$trap_plugin/scripts/etat.sh" set clé valeur >/dev/null 2>&1
[[ -s $home/.local/share/plugin-etat/etat.md ]] && pass "le piège mord : un script d'état sans isolement écrit dans le dossier de données du poste" \
  || fail "le piège mord : un script d'état sans isolement écrit dans le dossier de données du poste"
rm -rf "$home/.local/share/plugin-etat"
# The launcher of the machine defaults to that data folder too: unprotected, forge.sh
# atelier-install lays it there.
bare bash "$FORGE" atelier-install >/dev/null 2>&1
[[ -x $home/.local/share/plugin-forge/atelier ]] && pass "le piège mord : atelier-install sans isolement pose le lanceur dans le dossier de données du poste" \
  || fail "le piège mord : atelier-install sans isolement pose le lanceur dans le dossier de données du poste"
rm -f "$home/.local/share/plugin-forge/atelier"

# The tests of the commands that read the machine, and of the generated state scripts and hooks,
# which default to its data folder, run from that home: all green.
suites=(tests/static/test_skills.sh tests/integration/test_triggers.sh tests/integration/test_lessons.sh
  tests/integration/test_create.sh tests/integration/test_resume.sh tests/integration/test_release.sh
  tests/integration/test_usage_memory.sh tests/integration/test_context_plugin.sh tests/integration/test_atelier.sh)
for i in "${!suites[@]}"; do
  (bare bash "$PLUGIN_ROOT/${suites[i]}" >"$TMP/$i.out" 2>&1; echo $? >"$TMP/$i.rc") &
done
wait
for i in "${!suites[@]}"; do
  if [[ $(cat "$TMP/$i.rc") == 0 ]]; then pass "${suites[i]} : vert depuis le poste piégé"
  else fail "${suites[i]} : vert depuis le poste piégé" "$(grep -m 3 'ÉCHEC' -A1 "$TMP/$i.out" | tr '\n' ' ' | cut -c1-500)"; fi
done
[[ $(<"$home/.local/share/plugin-forge/LECONS.md") == 'ceci n est pas un fichier de leçons' ]] \
  && pass "les leçons du poste n'ont pas été touchées" || fail "les leçons du poste n'ont pas été touchées"
same "le lanceur du poste n'y a pas été posé : rien d'autre que les leçons" "$(ls -A "$home/.local/share/plugin-forge")" "LECONS.md"
same "aucun état d'un plugin d'essai n'a été écrit dans le dossier de données du poste" "$(cd "$home/.local/share" && ls -d plugin-* 2>/dev/null | tr '\n' ' ')" "plugin-forge "
[[ -z $(ls -d "$PWD"/.claude/plugin-* 2>/dev/null) ]] && pass "ni dans le dossier d'où la suite est lancée" || fail "ni dans le dossier d'où la suite est lancée"
finish
