#!/usr/bin/env bash
# The re-audit: every probe of the facts base replayed against the installed claude.
# Falsified copies of the base prove each kind of gap is reported; a fake claude proves that a
# session probe cannot spend.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="ré-audit des faits de plateforme"
FORGE="$PLUGIN_ROOT/scripts/forge.sh"
BASE="$PLUGIN_ROOT/scripts/facts/facts.json"
export FORGE_TODAY=2031-01-02

# reaudit <facts file> [args...]: sets OUT and RC.
reaudit() {
  local file=$1
  shift
  OUT=$(FORGE_FACTS="$file" bash "$FORGE" reaudit "$@" 2>&1)
  RC=$?
}

new_tmp
# One probe of each kind that launches claude outside the validator: claude --init-only, claude -p
# against a closed address, claude --help.
SESSION="cli-init-only cli-print-continue-fork cli-print-flags"
jq '[.[] | select(.id == "cli-init-only" or .id == "cli-print-continue-fork" or .id == "cli-print-flags"
                   or .id == "validator-provides-keys")]' "$BASE" >"$TMP/session.json"
if ! command -v claude >/dev/null 2>&1; then
  skip "ré-audit de la base réelle" "claude introuvable dans le PATH"
  skip "copies faussées" "claude introuvable dans le PATH"
else
  installed=$(claude --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)

  reaudit "$BASE"
  same "la base réelle : sortie 0" "$RC" 0
  has "la base réelle : une ligne ok par sonde" "$OUT" "ok validator-provides-keys"
  lacks "la base réelle : aucun écart" "$OUT" "ÉCART"
  has "la base réelle : le bilan nomme la version installée" "$OUT" "Claude Code $installed"
  has "un fait to-verify est listé à revérifier" "$OUT" "à revérifier "
  for id in $SESSION; do has "la base réelle : la sonde de session $id passe" "$OUT" "ok $id"; done
  # The probes behind the rules of the context: the project folder a hook receives, and a
  # SessionStart hook that cannot block a session.
  for id in hook-env-project-dir hook-sessionstart-exit-2-proceeds; do has "la base réelle : la sonde $id passe" "$OUT" "ok $id"; done

  # A small base keeps the falsified runs short: the kinds probe, one failing probe, one doc fact.
  bad=$(jq -r 'first(.[] | select(.probe.expect.exit == 1 and .id != "validator-provides-keys")) | .id' "$BASE")
  doc=$(jq -r 'first(.[] | select((has("probe") | not) and .status == "verified")) | .id' "$BASE")
  jq --arg bad "$bad" --arg doc "$doc" \
    '[.[] | select(.id == $bad or .id == $doc or .id == "validator-provides-keys")]' "$BASE" >"$TMP/small.json"

  reaudit "$TMP/small.json"
  same "la base réduite : sortie 0" "$RC" 0

  jq --arg bad "$bad" '(.[] | select(.id == $bad) | .probe.expect.exit) = 0' "$TMP/small.json" >"$TMP/wrong.json"
  reaudit "$TMP/wrong.json"
  same "une sonde qui attend un succès sur un plugin invalide : sortie 1" "$RC" 1
  has "l'écart nomme le fait" "$OUT" "ÉCART $bad"
  has "les autres sondes restent ok" "$OUT" "ok validator-provides-keys"

  jq --arg bad "$bad" '(.[] | select(.id == $bad) | .probe.expect.match) = "phrase que le validateur ne dit pas"' \
    "$TMP/small.json" >"$TMP/match.json"
  reaudit "$TMP/match.json"
  same "une sonde dont le texte attendu manque : sortie 1" "$RC" 1
  has "l'écart de texte nomme le fait" "$OUT" "ÉCART $bad"

  jq --arg doc "$doc" '(.[] | select(.id == $doc) | .claude_version) = "2.0.0"' "$TMP/small.json" >"$TMP/old.json"
  reaudit "$TMP/old.json"
  same "un fait sans sonde plus ancien que la version installée : sortie 0" "$RC" 0
  has "il est listé à revérifier, avec sa source" "$OUT" "à revérifier $doc : https://code.claude.com/docs/en/"

  jq '(.[] | select(.id == "validator-provides-keys") | .values) -= ["skills"]' "$TMP/small.json" >"$TMP/kinds.json"
  reaudit "$TMP/kinds.json"
  same "une sorte de composant que le modèle ignore : sortie 1" "$RC" 1
  has "la sorte nouvelle est nommée" "$OUT" "nouvelle sorte de composant « skills »"

  jq --arg doc "$doc" 'map(.claude_version = "2.0.0" | .date = "2020-01-01")' "$TMP/small.json" >"$TMP/stamp.json"
  reaudit "$TMP/stamp.json" --stamp
  same "--stamp : sortie 0" "$RC" 0
  same "--stamp date le fait dont la sonde a passé" \
    "$(jq -r --arg id "$bad" '.[] | select(.id == $id) | "\(.claude_version) \(.date)"' "$TMP/stamp.json")" "$installed 2031-01-02"
  same "--stamp laisse le fait sans sonde, à relire dans la documentation" \
    "$(jq -r --arg id "$doc" '.[] | select(.id == $id) | "\(.claude_version) \(.date)"' "$TMP/stamp.json")" "2.0.0 2020-01-01"
  OUT=$(FORGE_FACTS="$TMP/stamp.json" bash "$FORGE" facts confirm "$doc" 2>&1)
  same "facts confirm date un fait relu dans la documentation" \
    "$(jq -r --arg id "$doc" '.[] | select(.id == $id) | "\(.claude_version) \(.date)"' "$TMP/stamp.json")" "$installed 2031-01-02"

  jq --arg bad "$bad" '(.[] | select(.id == $bad) | .probe.expect.exit) = 0' "$TMP/small.json" >"$TMP/nostamp.json"
  before=$(<"$TMP/nostamp.json")
  reaudit "$TMP/nostamp.json" --stamp
  same "--stamp ne date pas un fait en écart" \
    "$(jq -r --arg id "$bad" '.[] | select(.id == $id) | .date' "$TMP/nostamp.json")" \
    "$(jq -r --arg id "$bad" '.[] | select(.id == $id) | .date' <<<"$before")"

  # The session probes pass from a HOME that is not theirs, and leave no session in it.
  mkdir "$TMP/poste"
  jq 'map(.claude_version = "2.0.0" | .date = "2020-01-01")' "$TMP/session.json" >"$TMP/session-stamp.json"
  HOME="$TMP/poste" reaudit "$TMP/session-stamp.json" --stamp
  same "les sondes de session : sortie 0" "$RC" 0
  for id in $SESSION; do
    has "la sonde de session $id passe" "$OUT" "ok $id"
    same "--stamp date la sonde de session $id" \
      "$(jq -r --arg id "$id" '.[] | select(.id == $id) | "\(.claude_version) \(.date)"' "$TMP/session-stamp.json")" "$installed 2031-01-02"
  done
  if [[ -e $TMP/poste/.claude/projects ]]; then fail "aucune session écrite dans le HOME de l'appelant" "$(ls "$TMP/poste/.claude/projects")"
  else pass "aucune session écrite dans le HOME de l'appelant"; fi

  # A falsified session probe is reported: its plugin has lost its hooks, so nothing is dumped.
  jq '(.[] | select(.id == "cli-init-only") | .probe.files) |= with_entries(select(.key | startswith("hooks/") | not))' \
    "$TMP/session.json" >"$TMP/nohook.json"
  reaudit "$TMP/nohook.json"
  same "une sonde de session dont le hook ne tourne plus : sortie 1" "$RC" 1
  has "l'écart nomme la sonde de session" "$OUT" "ÉCART cli-init-only"
  has "l'écart dit le filtre que le rapport dément" "$OUT" "filtre jq"
  has "les autres sondes de session restent ok" "$OUT" "ok cli-print-continue-fork"

  jq '(.[] | select(.id == "cli-print-continue-fork") | .probe.expect.exit) = 0' "$TMP/session.json" >"$TMP/print.json"
  reaudit "$TMP/print.json"
  same "une sonde print-offline qui attend un succès sans API : sortie 1" "$RC" 1
  has "l'écart nomme la sonde print-offline et la sortie attendue" "$OUT" "ÉCART cli-print-continue-fork : attendu sortie 0"

  jq '(.[] | select(.id == "cli-print-flags") | .probe.expect.jq) = ".runs[0].stdout | contains(\"--option-que-claude-n-a-pas\")"' \
    "$TMP/session.json" >"$TMP/help.json"
  reaudit "$TMP/help.json"
  same "une sonde help qui attend une option absente : sortie 1" "$RC" 1
  has "l'écart nomme la sonde help" "$OUT" "ÉCART cli-print-flags"
fi

# No probe can spend: whatever the caller's environment says, a session probe reaches claude with
# the closed local address, the dummy key and a HOME of its own. A fake claude keeps what it gets.
mkdir "$TMP/fake" "$TMP/calls" "$TMP/poste-faux"
cat >"$TMP/fake/claude" <<EOF
#!/usr/bin/env bash
[[ \${1:-} == --version ]] && { echo "9.9.9 (Claude Code)"; exit 0; }
call=\$(mktemp "$TMP/calls/XXXXXX")
{ printf 'args=%s\n' "\$*"; env; } >"\$call"
EOF
chmod +x "$TMP/fake/claude"
# spend <facts file>: a re-audit from an environment that points at the real API.
spend() {
  HOME="$TMP/poste-faux" ANTHROPIC_BASE_URL=https://api.anthropic.com ANTHROPIC_API_KEY=cle-du-poste \
    ANTHROPIC_AUTH_TOKEN=jeton-du-poste CLAUDE_CODE_USE_BEDROCK=1 PATH="$TMP/fake:$PATH" FORGE_FACTS="$1" \
    bash "$FORGE" reaudit >/dev/null 2>&1
}
spend "$TMP/session.json"
launches=$(grep -lE '^args=(-p|--init-only|--help)( |$)' "$TMP"/calls/* 2>/dev/null)
same "un lancement de claude par sonde de session, et par lancement d'une sonde print-offline" "$(grep -c . <<<"$launches")" \
  "$(jq '[.[].probe | if .command == "print-offline" then .runs | length elif .command == "init-only" or .command == "help" then 1 else 0 end] | add' "$TMP/session.json")"
wrong=''
[[ -n $launches ]] || wrong='aucun lancement'
while IFS= read -r call; do
  [[ -n $call ]] || continue
  grep -qx 'ANTHROPIC_BASE_URL=http://127.0.0.1:9' "$call" || wrong+="adresse ($(head -n 1 "$call")) ; "
  grep -qx 'ANTHROPIC_API_KEY=sk-ant-none' "$call" || wrong+="clé ($(head -n 1 "$call")) ; "
  ! grep -qE '^(ANTHROPIC_AUTH_TOKEN|CLAUDE_CODE_USE_BEDROCK)=' "$call" || wrong+="variable du poste ($(head -n 1 "$call")) ; "
  home=$(sed -n 's/^HOME=//p' "$call")
  [[ -n $home && $home != "$TMP/poste-faux" && $home != "$HOME" ]] || wrong+="HOME « $home » ($(head -n 1 "$call")) ; "
done <<<"$launches"
same "chaque lancement reçoit l'adresse fermée, la clé factice et un HOME à lui, rien du poste" "$wrong" ""
same "claude -p ne reçoit que le plugin de la sonde" \
  "$(grep -hE '^args=-p( |$)' "$TMP"/calls/* 2>/dev/null | grep -cvE ' --plugin-dir [^ ]+/cli-print-continue-fork$')" 0

# A fact cannot pass claude a flag that loads settings: the base is refused before any launch.
before=$(find "$TMP/calls" -type f | wc -l)
jq '(.[] | select(.id == "cli-print-continue-fork") | .probe.runs[0]) += ["--settings", "reglages"]' "$TMP/session.json" >"$TMP/settings.json"
spend "$TMP/settings.json"
same "un lancement qui charge des réglages : base refusée, sortie 2" "$?" 2
same "un lancement qui charge des réglages : claude n'est pas lancé" "$(find "$TMP/calls" -type f | wc -l)" "$before"

# Without claude the re-audit is blocked, never green.
bin="$TMP/bin"
mkdir "$bin"
IFS=: read -ra dirs <<<"$PATH"
for entry in "${dirs[@]}"; do
  [[ -d $entry ]] || continue
  for tool in "$entry"/*; do
    [[ -x $tool && ! -d $tool && ${tool##*/} != claude && ! -e $bin/${tool##*/} ]] && ln -s "$tool" "$bin/${tool##*/}"
  done
done
OUT=$(PATH="$bin" FORGE_FACTS="$BASE" bash "$FORGE" reaudit 2>&1)
same "sans claude : sortie 2" "$?" 2
has "sans claude : le blocage est dit" "$OUT" "bloqué"

printf '[]' >"$TMP/empty.json"
ko "une base mal formée est refusée avant toute sonde" env FORGE_FACTS="$TMP/empty.json" bash "$FORGE" reaudit
finish
