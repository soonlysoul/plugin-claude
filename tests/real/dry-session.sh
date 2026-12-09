#!/usr/bin/env bash
# dry-session — the session of a dry run of tests/real/trial.sh, played from outside
# (`trial.sh play`). The fake claude of a dry run opens no session: it runs no hook and no model.
# This script plays, for ONE session, what the platform and a model would do, with plugin-forge's
# own files and nothing else — it never runs `claude`:
# - the platform, at the start: every SessionStart command hook of the throwaway repository's
#   settings (the trial's session log), then every SessionStart command hook of plugin-forge's
#   hooks/hooks.json whose matcher takes the source — each one the way the platform runs it: the
#   input on stdin, the command and its arguments run without a shell;
# - the model, when a wake-up hook (asyncRewake) exits 2: the command the wake-up text names,
#   `forge.sh takeover`, then what its brief says — the step started, its test seen red, the line
#   of the step written, the test green, the suite, the step marked done, the commit with the
#   step's message — with the two variables the platform gives the commands of a session,
#   CLAUDECODE and CLAUDE_CODE_SESSION_ID;
# - the platform, at the end of that turn: every Stop command hook of hooks/hooks.json, on the
#   Stop input of a session at rest with nothing running behind it.
# When no hook wakes the session up, nothing else is played: a session at rest stays at rest.
# It runs in the environment the session's process received (trial.sh gives it, from /proc), so
# the hooks and the tool see the launcher's run folder exactly when the session would.
# Usage: dry-session.sh <plugin-forge> <T> <plugin folder> <session id> <source>
# It prints what it did and what came back, in French, one fact per line.
# Exit codes: 0 played; 1 a command of the session failed, or the brief could not be read; 2
# refused — not a dry run.
set -u
root=${1:-} trial=${2:-} dir=${3:-} id=${4:-} source=${5:-}
[[ $# == 5 && -e $trial/dry-run && -d $dir/.git ]] || {
  echo "essai : refusé — dry-session.sh ne joue que la session d'un essai à blanc (trial.sh play)" >&2
  exit 2
}
cd "$dir" || exit 2
say() { printf '%s\n' "$*"; }

# hooks_of <file> <event> <source>: the command hooks of that event whose matcher takes the
# source, one JSON object per line. No matcher, an empty one and « * » take everything.
hooks_of() {
  jq -c --arg e "$2" --arg s "$3" '(.hooks[$e] // [])[]
    | select((.matcher // "") as $m | $m == "" or $m == "*" or ($s | test("^(" + $m + ")$")))
    | .hooks[] | select(.type == "command")' "$1" 2>/dev/null
}
# fire <hook> <input>: the hook as the platform runs it; CODE, OUT, ERR and WHAT, its script.
fire() {
  local out err
  local -a argv
  mapfile -t argv < <(jq -r --arg r "$root" 'if has("args") then [.command] + .args else ["sh", "-c", .command] end
    | .[] | gsub("\\$\\{CLAUDE_PLUGIN_ROOT\\}"; $r)' <<<"$1")
  WHAT=${argv[1]-${argv[0]}}
  WHAT=${WHAT##*/}
  out=$(mktemp) err=$(mktemp)
  printf '%s' "$2" | CLAUDE_PROJECT_DIR="$dir" CLAUDE_PLUGIN_ROOT="$root" "${argv[@]}" >"$out" 2>"$err"
  CODE=$?
  OUT=$(<"$out") ERR=$(<"$err")
  rm -f "$out" "$err"
}
bytes() {
  local LC_ALL=C
  printf '%d' "${#1}"
}

say "session jouée : $id — source $source — dossier $dir — lanceur : ${PLUGIN_FORGE_ATELIER:-aucun}"

# 1. The platform, at the start of the session.
input=$(jq -nc --arg s "$id" --arg d "$dir" --arg o "$source" --arg t "$trial/faux/aucune-transcription.jsonl" \
  '{session_id: $s, transcript_path: $t, cwd: $d, hook_event_name: "SessionStart", source: $o, model: "faux"}')
while IFS= read -r hook; do
  fire "$hook" "$input"
  say "SessionStart, réglages du dépôt — $WHAT : code $CODE, $(bytes "$OUT") octet(s) sur stdout"
done < <(hooks_of "$dir/.claude/settings.json" SessionStart "$source")
woken=0 text=""
while IFS= read -r hook; do
  fire "$hook" "$input"
  if [[ $(jq -r '.asyncRewake // false' <<<"$hook") == true ]]; then
    if ((CODE == 2)); then
      woken=1 text=$ERR
      say "SessionStart, plugin-forge — $WHAT (asyncRewake) : code 2, le signal du réveil — $(bytes "$ERR") octet(s) sur stderr"
    else say "SessionStart, plugin-forge — $WHAT (asyncRewake) : code $CODE, muet"; fi
  else say "SessionStart, plugin-forge — $WHAT : code $CODE, $(bytes "$OUT") octet(s) sur stdout"; fi
done < <(hooks_of "$root/hooks/hooks.json" SessionStart "$source")
if ((!woken)); then
  say "réveil muet : la session reste au repos, rien d'autre n'est joué"
  exit 0
fi
say "texte du réveil :"
sed 's/^/  /' <<<"$text"

# 2. The model: the command the wake-up names, then its brief.
session() { CLAUDECODE=1 CLAUDE_CODE_SESSION_ID="$id" "$@"; }
named=$(sed -n 's/^The command that says where to go on: `bash \([^ `]*\) takeover \([^ `]*\)`.*/\1 \2/p' <<<"$text" | head -n 1)
read -r tool folder <<<"$named"
[[ -f $tool && -d $folder ]] || { say "le texte du réveil ne nomme pas une commande lisible : la session ne lance rien"; exit 1; }
brief=$(session bash "$tool" takeover "$folder" 2>&1 </dev/null)
code=$?
say "forge.sh takeover $folder : code $code — $(head -n 1 <<<"$brief")"
((code == 0)) || exit 1
step=$(sed -n 's/^étape \([0-9][0-9]*\) : .*/\1/p' <<<"$brief" | head -n 1)
if [[ -z $step ]]; then
  say "aucune étape à prendre : la session passe au bilan, qui n'est pas joué"
else
  test=$(sed -n 's/^- test : //p' <<<"$brief" | head -n 1)
  file=$(sed -n 's/^- fichiers : //p' <<<"$brief" | head -n 1)
  message=$(sed -n 's/^- commit : //p' <<<"$brief" | head -n 1)
  line=$(sed -n "s/^grep -qx '\(.*\)' .*\$/\1/p" <<<"$test")
  [[ -n $line && -n $file && -n $message ]] || { say "consigne illisible : ni ligne à écrire, ni fichier, ni message de commit"; exit 1; }
  # forged <label> <arguments…>: a command of the session through the tool; its code is said.
  forged() {
    local label=$1
    shift
    OUT=$(session bash "$tool" "$@" 2>&1 </dev/null)
    CODE=$?
    say "$label : code $CODE"
  }
  forged "forge.sh step start $step" step "$folder" start "$step"
  forged "forge.sh run $step -- $test (avant le travail)" run "$folder" "$step" -- bash -c "$test"
  printf '%s\n' "$line" >>"$folder/$file"
  say "ligne « $line » ajoutée à $file"
  forged "forge.sh run $step -- $test (après le travail)" run "$folder" "$step" -- bash -c "$test"
  forged "forge.sh run $step -- bash tests/run-all.sh" run "$folder" "$step" -- bash tests/run-all.sh
  forged "forge.sh step done $step" step "$folder" done "$step"
  sed 's/^/  /' <<<"$OUT"
  ((CODE == 0)) || exit 1
  session git -C "$folder" add -A && session git -C "$folder" commit -q -m "$message"
  code=$?
  say "git commit -m « $message » : code $code — $(git -C "$folder" log --oneline -1 2>&1)"
  ((code == 0)) || exit 1
  say "dernière ligne de la consigne : $(tail -n 1 <<<"$brief")"
fi

# 3. The platform, at the end of the turn: the session is at rest, nothing runs behind it.
input=$(jq -nc --arg s "$id" --arg d "$dir" --arg t "$trial/faux/aucune-transcription.jsonl" \
  '{session_id: $s, transcript_path: $t, cwd: $d, permission_mode: "default", hook_event_name: "Stop",
    stop_hook_active: false, last_assistant_message: "Étape faite et commitée.", background_tasks: [], session_crons: []}')
while IFS= read -r hook; do
  fire "$hook" "$input"
  say "Stop, plugin-forge — $WHAT : code $CODE, $(bytes "$OUT") octet(s) sur stdout, $(bytes "$ERR") sur stderr"
done < <(hooks_of "$root/hooks/hooks.json" Stop "")
mark="aucun lanceur, aucune marque"
if [[ -n ${PLUGIN_FORGE_ATELIER:-} ]]; then
  if [[ -f $PLUGIN_FORGE_ATELIER/releve || -f $PLUGIN_FORGE_ATELIER/prise || -f $PLUGIN_FORGE_ATELIER/plafond ]]; then mark="marque de relève posée dans le dossier d'exécution du lanceur"
  else mark="aucune marque de relève dans le dossier d'exécution du lanceur"; fi
fi
say "tour joué : ${step:+étape $step faite et commitée ; }$mark"
