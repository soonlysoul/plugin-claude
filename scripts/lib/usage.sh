# shellcheck shell=bash
# forge.sh add usage-memory: the state a GENERATED plugin keeps for its users from one session to
# the next — not docs/memoire/, which is the memory of the plugin's making. The kind lays a state
# script (scripts/<nom>.sh), bash alone, and the test of the state's form; the state itself lives
# on the user's machine, never in the plugin's folder (${CLAUDE_PLUGIN_ROOT} changes at every
# update: fact data-plugin-root-changes) nor in ${CLAUDE_PLUGIN_DATA} (deleted at uninstall and
# different under --plugin-dir: fact data-dir-lifecycle).
# Three things are said here once, for whatever reads a state back — the hook of the kind
# « resume » first: the marker of a state script (tests/usage-form.sh: usage_marker), the rule of
# where a state lives (usage_state_file), and the bounds of a state (tests/usage-form.sh).
# forge.sh add resume, in the second half of this file, lays that hook: what gives the state back
# to a fresh session, and the switch rule of the skill that works from it.

# The marker, the bounds and the form of a state: the checker a plugin with a state carries.
# shellcheck source=/dev/null
. "$FORGE_ROOT/tests/usage-form.sh"

USAGE_DEFAULT_MAX=40

# usage_state_file <scope>: the bash line that sets STATE_FILE from PLUGIN and NAME — the one
# rule of where a usage state lives. A state script carries this line as it is; what reads the
# state back must carry it too.
usage_state_file() {
  case $1 in
    user) printf '%s\n' 'STATE_FILE="${XDG_DATA_HOME:-${HOME:-}/.local/share}/$PLUGIN/$NAME.md"' ;;
    project) printf '%s\n' 'STATE_FILE="${CLAUDE_PROJECT_DIR:-$PWD}/.claude/$PLUGIN/$NAME.md"' ;;
  esac
}
# usage_where <plugin> <name> <scope>: the same place, as a README or a message names it.
usage_where() {
  if [[ $3 == project ]]; then printf '.claude/%s/%s.md' "$1" "$2"
  else printf '${XDG_DATA_HOME:-~/.local/share}/%s/%s.md' "$1" "$2"; fi
}
# usage_bound <max> <lang>: the bounds of a state, as a README or a message says them.
usage_bound() {
  if [[ $2 == anglais ]]; then
    printf '%s %s at most, %s bytes a line, %s bytes in all' "$1" "$( (($1 > 1)) && echo lines || echo line)" "$USAGE_LINE_BYTES" "$USAGE_BYTES"
  else
    printf '%s %s au plus, %s octets par ligne, %s octets en tout' "$1" "$( (($1 > 1)) && echo lignes || echo ligne)" "$USAGE_LINE_BYTES" "$USAGE_BYTES"
  fi
}
# usage_scripts <dir>: the state scripts of a plugin, one relative path per line — every
# scripts/*.sh that carries the marker.
usage_scripts() {
  local file
  for file in "$1"/scripts/*.sh; do
    [[ -f $file ]] && usage_marker "$file" >/dev/null && printf '%s\n' "${file#"$1"/}"
  done
  return 0
}

# usage_messages <lang>: what a state script says to the user, as the assignments it carries —
# printf formats, in the plugin's language. No single quote in them.
usage_messages() {
  if [[ $1 == anglais ]]; then
    cat <<'EOF'
M_USAGE='usage: @NAME@.sh path | show | set <key> <value> | forget <key> | check'
M_KEY='key out of form: one line without a colon, %d bytes at most'
M_VALUE='empty value: "forget <key>" removes a key'
M_DROPPED='bound reached (lines: %d, bytes: %d), the oldest line is dropped — %s'
M_FORM='state out of form, nothing written: %s'
M_WRITE='cannot write: %s'
M_READ='cannot read: %s'
G_TITLE='line 1: title "%s" expected'
G_BLANK='line 2: an empty line expected under the title'
G_LINE='line %d: out of form — "- key : value — YYYY-MM-DD" expected'
G_LONG='line %d: %d bytes, %d at most'
G_DOUBLE='line %d: duplicate key — %s'
G_MANY='lines of state: %d, %d at most'
G_HEAVY='%d bytes, %d at most'
EOF
  else
    cat <<'EOF'
M_USAGE='usage : @NAME@.sh path | show | set <clé> <valeur> | forget <clé> | check'
M_KEY='clé hors forme : une ligne sans deux-points, de %d octets au plus'
M_VALUE='valeur vide : « forget <clé> » retire une clé'
M_DROPPED='borne atteinte (lignes : %d, octets : %d), la ligne la plus ancienne est retirée — %s'
M_FORM='état hors forme, rien n’est écrit : %s'
M_WRITE='écriture impossible : %s'
M_READ='lecture impossible : %s'
G_TITLE='ligne 1 : titre « %s » attendu'
G_BLANK='ligne 2 : ligne vide attendue sous le titre'
G_LINE='ligne %d : hors forme — « - clé : valeur — AAAA-MM-JJ » attendu'
G_LONG='ligne %d : %d octets, %d au plus'
G_DOUBLE='ligne %d : clé en double — %s'
G_MANY='lignes d’état : %d, %d au plus'
G_HEAVY='%d octets, %d au plus'
EOF
  fi
}

# usage_script_text <plugin> <name> <scope> <max> <lang>: the state script.
usage_script_text() {
  local template where
  if [[ $3 == project ]]; then
    where='Scope project — the state lives in the project of the user:
#   ${CLAUDE_PROJECT_DIR:-$PWD}/.claude/@PLUGIN@/@NAME@.md
# A command Claude runs with the Bash tool does not receive CLAUDE_PROJECT_DIR: the skill that
# calls this script passes it, or runs it from the root of the project.'
  else
    where='Scope user — the state lives in the data folder of the user:
#   ${XDG_DATA_HOME:-$HOME/.local/share}/@PLUGIN@/@NAME@.md'
  fi
  template=$(cat <<'EOF'
#!/usr/bin/env bash
# usage-memory: scope=@SCOPE@ max=@MAX@
# @NAME@.sh — the state that @PLUGIN@ keeps for its users from one session to the next.
# One Markdown file: a title, then one line per key, « - <key> : <value> — <YYYY-MM-DD> », the
# oldest write first.
# @WHERE@
# Never the plugin's own folder, which changes at every update, nor ${CLAUDE_PLUGIN_DATA}, deleted
# when the plugin is uninstalled.
# Usage: @NAME@.sh path | show | set <key> <value> | forget <key> | check | --help
#   path    where the state file is
#   show    the state as it is; nothing while there is none
#   set     one dated line for the key; a key already there is replaced and becomes the newest
#   forget  the line of the key goes
#   check   the gaps of the state file to its form, one per line
# Bounded: lines of state, @MAX@ at most; bytes of a line, @LINE@ at most — a longer value is cut,
# between two characters; bytes of the file, @BYTES@ at most — so the whole state fits in what a
# hook may add to a session. Beyond a bound the oldest lines go, and stderr names each.
# Exit codes: 0 done, 1 the state is out of form or could not be read or written, 2 usage.
# Bash alone: no jq, and no other program than mkdir and mv, when the state is written.
# The second line is the marker that plugin-forge and the tests read back: the scope and the
# bound it gives are those of the assignments below, and change with them.
set -u
LC_ALL=C

PLUGIN=@PLUGIN@ NAME=@NAME@ MAX_LINES=@MAX@ MAX_LINE_BYTES=@LINE@ MAX_BYTES=@BYTES@ MAX_KEY_BYTES=60
@STATE_FILE@
TITLE="# $PLUGIN — $NAME"
LINE_FORM='^- ([^:]+) : (.+) — ([0-9]{4}-[0-9]{2}-[0-9]{2})$'

# What the user reads, in the plugin's language: printf formats.
@MESSAGES@

STATE=() GAPS=0

usage() { printf '%s\n' "$M_USAGE"; }
# stop <exit code> <format> [value...]: a message on stderr, then the exit.
stop() {
  local code=$1 format=$2
  shift 2
  # shellcheck disable=SC2059
  printf "$format\n" "$@" >&2
  exit "$code"
}
# gap <format> [value...]: one gap of the state file to its form, on stdout.
gap() {
  local format=$1
  shift
  GAPS=$((GAPS + 1))
  # shellcheck disable=SC2059
  printf "$format\n" "$@"
}
# one_line <name>: the variable on one line — a control character becomes a space, the ends are
# trimmed.
one_line() {
  local text=${!1}
  text=${text//[[:cntrl:]]/ }
  while [[ $text == ' '* ]]; do text=${text# }; done
  while [[ $text == *' ' ]]; do text=${text% }; done
  printf -v "$1" '%s' "$text"
}

# read_state: STATE set to the state lines of the file, GAPS to the number of its gaps to the
# form, each said on stdout. No file yet is a state in form, without a line.
read_state() {
  local all=() line key keys=$'\n' n=0 size=0
  STATE=() GAPS=0
  [[ -e $STATE_FILE ]] || return 0
  if ! { mapfile -t all <"$STATE_FILE"; } 2>/dev/null; then
    gap "$M_READ" "$STATE_FILE"
    return 0
  fi
  for line in ${all[@]+"${all[@]}"}; do
    n=$((n + 1)) size=$((size + ${#line} + 1))
    if ((n == 1)); then
      [[ $line == "$TITLE" ]] || gap "$G_TITLE" "$TITLE"
    elif ((n == 2)); then
      [[ -z $line ]] || gap "$G_BLANK"
    else
      ((${#line} <= MAX_LINE_BYTES)) || gap "$G_LONG" "$n" "${#line}" "$MAX_LINE_BYTES"
      if [[ $line =~ $LINE_FORM ]]; then
        key=${BASH_REMATCH[1]}
        [[ $keys != *$'\n'"$key"$'\n'* ]] || gap "$G_DOUBLE" "$n" "$key"
        keys+=$key$'\n'
        STATE+=("$line")
      else
        gap "$G_LINE" "$n"
      fi
    fi
  done
  ((n > 0)) || gap "$G_TITLE" "$TITLE"
  ((${#STATE[@]} <= MAX_LINES)) || gap "$G_MANY" "${#STATE[@]}" "$MAX_LINES"
  ((size <= MAX_BYTES)) || gap "$G_HEAVY" "$size" "$MAX_BYTES"
}
# in_form: the state as read_state gives it, or the exit: nothing is written into a state that is
# out of form, its gaps go to stderr.
in_form() {
  read_state >&2
  ((GAPS == 0)) || stop 1 "$M_FORM" "$STATE_FILE"
}
# write_state: the title and the lines of STATE, written beside the state file then moved onto it.
write_state() {
  local dir=${STATE_FILE%/*} tmp=$STATE_FILE.$$.tmp
  [[ -d $dir ]] || mkdir -p "$dir" 2>/dev/null || stop 1 "$M_WRITE" "$dir"
  {
    printf '%s\n\n' "$TITLE"
    if ((${#STATE[@]})); then printf '%s\n' "${STATE[@]}"; fi
  } 2>/dev/null >"$tmp" || stop 1 "$M_WRITE" "$STATE_FILE"
  mv -f "$tmp" "$STATE_FILE" 2>/dev/null || stop 1 "$M_WRITE" "$STATE_FILE"
}

# state_set <key> <value>: the line of the key, written last — the newest. Beyond a bound the
# oldest lines go, the first of the file.
state_set() {
  local key=$1 value=$2 date line room old size kept=() dropped=()
  one_line key
  one_line value
  [[ -n $key && $key != *:* ]] && ((${#key} <= MAX_KEY_BYTES)) || stop 2 "$M_KEY" "$MAX_KEY_BYTES"
  [[ -n $value ]] || stop 2 "$M_VALUE"
  # USAGE_TODAY sets the date, so a test gets a stable state; anything but a date is ignored.
  date=${USAGE_TODAY:-}
  [[ $date =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || printf -v date '%(%Y-%m-%d)T' -1
  line="- $key : $value — $date"
  if ((${#line} > MAX_LINE_BYTES)); then
    # The value takes what the line leaves it, never cut inside a UTF-8 character; an ellipsis
    # says it was cut.
    room=$((MAX_LINE_BYTES - (${#line} - ${#value}) - 3))
    while ((room > 0)) && [[ ${value:room:1} == [$'\x80'-$'\xbf'] ]]; do room=$((room - 1)); done
    line="- $key : ${value:0:room}… — $date"
  fi
  in_form
  for old in ${STATE[@]+"${STATE[@]}"}; do
    [[ $old == "- $key : "* ]] || kept+=("$old")
  done
  kept+=("$line")
  size=$((${#TITLE} + 2))
  for old in "${kept[@]}"; do size=$((size + ${#old} + 1)); done
  while ((${#kept[@]} > 1 && (${#kept[@]} > MAX_LINES || size > MAX_BYTES))); do
    dropped+=("${kept[0]}")
    size=$((size - ${#kept[0]} - 1))
    kept=("${kept[@]:1}")
  done
  STATE=("${kept[@]}")
  write_state
  for old in ${dropped[@]+"${dropped[@]}"}; do
    # shellcheck disable=SC2059
    printf "$M_DROPPED\n" "$MAX_LINES" "$MAX_BYTES" "$old" >&2
  done
}
# state_forget <key>: the line of the key goes; a key that is not there leaves the file as it is.
state_forget() {
  local key=$1 old kept=()
  one_line key
  [[ -n $key && $key != *:* ]] || stop 2 "$M_KEY" "$MAX_KEY_BYTES"
  in_form
  for old in ${STATE[@]+"${STATE[@]}"}; do
    [[ $old == "- $key : "* ]] || kept+=("$old")
  done
  ((${#kept[@]} != ${#STATE[@]})) || return 0
  STATE=(${kept[@]+"${kept[@]}"})
  write_state
}

case ${1:-} in
  path) printf '%s\n' "$STATE_FILE" ;;
  show)
    [[ -e $STATE_FILE ]] || exit 0
    { mapfile -t STATE <"$STATE_FILE"; } 2>/dev/null || stop 1 "$M_READ" "$STATE_FILE"
    if ((${#STATE[@]})); then printf '%s\n' "${STATE[@]}"; fi ;;
  set)
    (($# >= 3)) || { usage >&2; exit 2; }
    state_set "$2" "${*:3}" ;;
  forget)
    (($# == 2)) || { usage >&2; exit 2; }
    state_forget "$2" ;;
  check)
    read_state
    ((GAPS == 0)) || exit 1 ;;
  --help | -h) usage ;;
  *) usage >&2; exit 2 ;;
esac
exit 0
EOF
  )
  template=${template//@WHERE@/"$where"}
  template=${template//@STATE_FILE@/"$(usage_state_file "$3")"}
  template=${template//@MESSAGES@/"$(usage_messages "$5")"}
  template=${template//@PLUGIN@/"$1"}
  template=${template//@NAME@/"$2"}
  template=${template//@SCOPE@/"$3"}
  template=${template//@MAX@/"$4"}
  template=${template//@LINE@/"$USAGE_LINE_BYTES"}
  printf '%s\n' "${template//@BYTES@/"$USAGE_BYTES"}"
}

# usage_test_text <plugin> <name> <scope> <max>: the test of the state script and of the form of
# its state, in a temporary home and project. Its labels are in French, as every generated test.
usage_test_text() {
  local template paths newest=''
  if [[ $3 == project ]]; then
    paths='same "path : sous .claude/@PLUGIN@/ du projet" "$(state path)" "$CLAUDE_PROJECT_DIR/.claude/@PLUGIN@/@NAME@.md"
same "path sans CLAUDE_PROJECT_DIR : sous le dossier courant" "$(cd "$TMP" && env -u CLAUDE_PROJECT_DIR bash "$tool" path)" "$TMP/.claude/@PLUGIN@/@NAME@.md"'
  else
    paths='same "path : dans le dossier de données de l'"'"'utilisateur" "$(state path)" "$XDG_DATA_HOME/@PLUGIN@/@NAME@.md"
same "path sans XDG_DATA_HOME : sous ~/.local/share" "$(env -u XDG_DATA_HOME bash "$tool" path)" "$HOME/.local/share/@PLUGIN@/@NAME@.md"'
  fi
  template=$(cat <<'EOF'
#!/usr/bin/env bash
# Usage memory @NAME@ (scope @SCOPE@, bound in lines @MAX@): the state the plugin keeps for its
# users — where it lives, set, show and forget, its bounds in lines and in bytes, and its form,
# which the script's own check and the shared checker both refuse once falsified. Everything
# happens in a temporary home and project: nothing of the machine is read or written.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/usage-form.sh"
SUITE="mémoire à l'usage @NAME@"
tool="$PLUGIN_ROOT/scripts/@NAME@.sh"
new_tmp
export HOME="$TMP/user-home" XDG_DATA_HOME="$TMP/donnees" CLAUDE_PROJECT_DIR="$TMP/projet" USAGE_TODAY=2026-01-15
mkdir -p "$HOME" "$CLAUDE_PROJECT_DIR"
state() { bash "$tool" "$@"; }
code() { "$@" >/dev/null 2>&1; echo $?; }

same "marqueur du script : portée @SCOPE@, borne en lignes @MAX@" "$(usage_marker "$tool")" "@SCOPE@ @MAX@"
@PATHS@
file=$(state path)
[[ -n $file && $file != "$PLUGIN_ROOT"/* ]] && pass "l'état vit hors du dossier du plugin" || fail "l'état vit hors du dossier du plugin" "$file"
ok "show sans état : sortie 0" state show
same "show sans état : rien" "$OUT" ""
ok "check sans état : rien à redire" state check
[[ ! -e $file ]] && pass "lire n'écrit rien" || fail "lire n'écrit rien"

ok "set écrit une clé" state set étape "relire le premier fichier"
same "l'état : un titre, une ligne vide, puis une ligne datée par clé" "$(cat "$file")" \
  $'# @PLUGIN@ — @NAME@\n\n- étape : relire le premier fichier — 2026-01-15'
ok "set remplace une clé déjà là" state set étape "écrire le test"
same "une seule ligne par clé" "$(grep '^- ' "$file")" "- étape : écrire le test — 2026-01-15"
ok "show imprime l'état" state show
same "show : le fichier tel quel" "$OUT" "$(cat "$file")"
ok "forget d'une clé absente : rien à faire" state forget absente
same "… l'état n'a pas bougé" "$(grep '^- ' "$file")" "- étape : écrire le test — 2026-01-15"
ok "forget retire une clé" state forget étape
same "forget : la ligne de la clé est partie, le titre reste" "$(cat "$file")" "# @PLUGIN@ — @NAME@"
ok "--help donne l'usage" state --help
has "l'usage nomme les commandes" "$OUT" "usage"
same "commande inconnue : sortie 2" "$(code state efface)" "2"
same "set sans valeur : sortie 2" "$(code state set étape)" "2"
same "clé avec deux-points : sortie 2" "$(code state set "a:b" valeur)" "2"

# The bound in lines: more keys than the bound, never more lines; the oldest write goes first.
rm -f "$file"
for ((i = 1; i <= @MAX@ + 3; i++)); do state set "clé-$i" "valeur $i" 2>>"$TMP/retirees"; done
same "borne en lignes tenue après trois clés de trop : @MAX@" "$(grep -c '^- ' "$file")" "@MAX@"
lacks "la ligne la plus ancienne est partie" "$(cat "$file")" "- clé-3 : "
has "la plus récente est là" "$(cat "$file")" "- clé-$((@MAX@ + 3)) : "
same "chaque ligne retirée est dite sur stderr" "$(grep -c 'clé-' "$TMP/retirees")" "3"
@NEWEST@

# The bound in bytes: a long value is cut between two characters; the whole file stays bounded.
long=$(printf 'é%.0s' {1..300})
ok "set d'une valeur trop longue" state set longue "$long"
line=$(grep '^- longue : ' "$file")
(($(printf '%s' "$line" | wc -c) <= USAGE_LINE_BYTES)) && pass "borne en octets : la ligne tient en $USAGE_LINE_BYTES octets" \
  || fail "borne en octets : la ligne tient en $USAGE_LINE_BYTES octets" "$(printf '%s' "$line" | wc -c) octets"
same "la valeur est coupée entre deux caractères" "$(jq -Rr . <"$file")" "$(cat "$file")"
for ((i = 1; i <= @MAX@; i++)); do state set "longue-$i" "$long" 2>/dev/null; done
(($(wc -c <"$file") <= USAGE_BYTES)) && pass "borne du tout : l'état tient en $USAGE_BYTES octets" \
  || fail "borne du tout : l'état tient en $USAGE_BYTES octets" "$(wc -c <"$file") octets"
(($(grep -c '^- ' "$file") <= @MAX@)) && pass "et toujours dans sa borne en lignes" || fail "et toujours dans sa borne en lignes"
ok "check : l'état écrit par le script est en forme" state check
same "contrôle de forme partagé : rien à redire" "$(usage_form_errors "$file" @MAX@)" ""

# A falsified state is refused: by the script's check, by the shared checker, and by set, which
# writes nothing into it.
good=$TMP/bon-etat.md
rm -f "$file"
state set étape "écrire le test"
cp "$file" "$good"
falsified() { # <label> <shell snippet that falsifies $file>
  cp "$good" "$file"
  eval "$2"
  cp "$file" "$TMP/faux.md"
  if state check >/dev/null 2>&1; then fail "check refuse : $1"; else pass "check refuse : $1"; fi
  if [[ -n $(usage_form_errors "$file" @MAX@) ]]; then pass "contrôle de forme partagé : $1"; else fail "contrôle de forme partagé : $1"; fi
  state set autre valeur >/dev/null 2>&1
  if cmp -s "$file" "$TMP/faux.md"; then pass "set n'écrit rien dans un état hors forme : $1"; else fail "set n'écrit rien dans un état hors forme : $1"; fi
}
falsified "titre absent" 'tail -n +2 "$good" >"$file"'
falsified "ligne hors forme" 'echo "note libre" >>"$file"'
falsified "ligne sans date" 'echo "- clé : valeur" >>"$file"'
falsified "clé en double" 'echo "- étape : autre — 2026-01-15" >>"$file"'
falsified "ligne trop longue" 'printf -- "- longue : %s — 2026-01-15\n" "$(printf "x%.0s" {1..250})" >>"$file"'
falsified "plus de lignes que la borne" 'for ((i = 1; i <= @MAX@; i++)); do echo "- k$i : v — 2026-01-15"; done >>"$file"'
finish
EOF
  )
  # A key written again becomes the newest; with a bound of one line there is no other to go first.
  if (($4 > 1)); then
    newest='state set clé-4 "réécrite" 2>/dev/null
state set clé-de-plus "valeur" 2>/dev/null
has "une clé réécrite devient la plus récente : elle reste" "$(cat "$file")" "- clé-4 : réécrite"
lacks "c'"'"'est la suivante qui part" "$(cat "$file")" "- clé-5 : "'
  fi
  template=${template//@NEWEST@$'\n'/"${newest:+$newest$'\n'}"}
  template=${template//@PATHS@/"$paths"}
  template=${template//@PLUGIN@/"$1"}
  template=${template//@NAME@/"$2"}
  template=${template//@SCOPE@/"$3"}
  printf '%s\n' "${template//@MAX@/"$4"}"
}

usage_memory_check() {
  local scope=${OPT[scope]-} max=${OPT[max]:-$USAGE_DEFAULT_MAX}
  required scope "une mémoire à l'usage a une portée — user : le poste de l'utilisateur ; project : son projet"
  [[ $scope == user || $scope == project ]] || die "portée « $scope » inconnue — user ou project"
  [[ $max =~ ^[1-9][0-9]{0,2}$ ]] && ((max <= USAGE_MAX_LINES)) \
    || die "--max « $max » : la borne de l'état est un nombre de lignes, de 1 à $USAGE_MAX_LINES"
  [[ $ADD_PLUGIN =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] \
    || die "nom du plugin illisible ou hors forme dans plugin.json : l'état se range dans un dossier à ce nom"
  absent "scripts/$ADD_NAME.sh"
  OPT[max]=$max
  ADD_TEST=tests/integration/test_usage_$ADD_SLUG.sh
  if [[ $scope == project ]]; then
    ADD_COST="aucun token ; un fichier dans le projet de l'utilisateur, hors du dossier du plugin : $(usage_where "$ADD_PLUGIN" "$ADD_NAME" project) — l'ignorer ou le versionner est le choix du projet, le README le dit ; une commande que Claude lance par l'outil Bash ne reçoit pas CLAUDE_PROJECT_DIR : le skill la passe au script, ou le lance depuis la racine du projet"
  else
    ADD_COST="aucun token ; un fichier sur le poste de l'utilisateur, hors du dossier du plugin : $(usage_where "$ADD_PLUGIN" "$ADD_NAME" user)"
  fi
  ADD_COST+=" ; borné : $(usage_bound "$max" français)"
}
# The checker of the form comes with the test, before the red run: the test is then red for the
# one reason that the state script does not exist yet.
usage_memory_test() {
  ! copy_usage_form "$ADD_DIR" || ADD_FIXTURE=$USAGE_FORM
  usage_test_text "$ADD_PLUGIN" "$ADD_NAME" "${OPT[scope]}" "${OPT[max]}"
}
usage_memory_write() {
  local lang
  lang=$(plugin_lang "$ADD_DIR")
  mkdir -p "$ADD_DIR/scripts"
  usage_script_text "$ADD_PLUGIN" "$ADD_NAME" "${OPT[scope]}" "${OPT[max]}" "$lang" >"$ADD_DIR/scripts/$ADD_NAME.sh"
  [[ ! -f $ADD_DIR/README.md ]] \
    || readme_note_add "$ADD_DIR/README.md" "$(readme_usage_note "$ADD_PLUGIN" "$ADD_NAME" "${OPT[scope]}" "${OPT[max]}" "$lang")" "$lang"
}

# --- resume: the hook that gives a usage state back ------------------------------------------
# forge.sh add resume: in a plugin that keeps a usage memory, a SessionStart hook
# (hooks/scripts/<nom>.sh) gives the state back to a session that starts, starts again or comes
# out of a compaction — plain stdout, which the platform adds to the context (facts
# hook-sessionstart-context, hook-sessionstart-sources) — with its test on simulated inputs, its
# entry in hooks/hooks.json and the switch rule in the key rules of a skill. The hook finds the
# state by the rule of the state script (usage_state_file) and caps what it prints by the bounds
# of a state. A plugin for a single gesture carries none of this: nothing is laid unless
# `forge.sh add <dir> resume` is called.

# The marker is the second line of a resume hook: the state script it gives back, and the skill
# that carries the switch rule.
USAGE_RESUME_MARKER='^# usage-resume: memory=([A-Za-z0-9][A-Za-z0-9._-]*) skill=([A-Za-z0-9][A-Za-z0-9._-]*)$'
# Every source of SessionStart: a hook that gives a state back treats them all the same way.
USAGE_RESUME_SOURCES='startup|resume|clear|compact|fork'
# What a resume hook prints at most. The state: the lines of a state file (its title, an empty
# line, USAGE_MAX_LINES lines), USAGE_LINE_BYTES a line, USAGE_BYTES in all. Around it: a header
# line, the note of a cut. The whole stays under the 10,000 characters the platform adds to a
# session (fact hook-additional-context-cap). The hook reads no more of the file than
# USAGE_READ_CHARS characters: a state in form is read whole, a file far beyond its form is not.
USAGE_HEAD_BYTES=1200
USAGE_CUT_BYTES=400
USAGE_OUTPUT_BYTES=9700
USAGE_READ_CHARS=32000

# usage_resume_marker <hook script>: prints « <memory> <skill> »; fails when the second line is
# not the marker of a resume hook.
usage_resume_marker() {
  local found
  found=$(sed -n -E "2s/$USAGE_RESUME_MARKER/\1 \2/p" "$1" 2>/dev/null)
  [[ -n $found ]] && printf '%s\n' "$found"
}
# usage_resume_hook <dir> <memory>: the resume hook that already gives this state back, as a
# relative path; nothing when there is none.
usage_resume_hook() {
  local file found
  for file in "$1"/hooks/scripts/*.sh; do
    [[ -f $file ]] && found=$(usage_resume_marker "$file") && [[ ${found% *} == "$2" ]] || continue
    printf '%s\n' "${file#"$1"/}"
    return 0
  done
  return 0
}
# usage_has_rules <SKILL.md>: the body of the skill has its section of key rules — a heading of
# the body, outside the frontmatter and outside a code block: where usage_rule_add writes.
usage_has_rules() {
  awk 'NR == 1 && $0 == "---" { fm = 1; next } fm == 1 { if ($0 == "---") fm = 2; next }
       /^(```|~~~)/ { fence = !fence } fence { next }
       /^##? (Key rules|Règles clés)/ { found = 1; exit } END { exit !found }' "$1" 2>/dev/null
}

# usage_call <memory> <scope>: how a skill calls the state script — the command its body carries.
# The platform substitutes ${CLAUDE_PLUGIN_ROOT} and ${CLAUDE_PROJECT_DIR} in the body of a
# plugin skill; neither is in the environment of a command run through the Bash tool. With scope
# project the skill therefore gives the project's folder to the script, which then writes where
# the hook reads: the hook receives the same folder from the platform.
usage_call() {
  local call="bash \"\${CLAUDE_PLUGIN_ROOT}/scripts/$1.sh\""
  [[ $2 != project ]] || call="CLAUDE_PROJECT_DIR=\"\${CLAUDE_PROJECT_DIR}\" $call"
  printf '%s' "$call"
}
# usage_rule_text <plugin> <hook> <memory> <scope> <lang>: the switch rule a skill receives, on
# one line, without its list mark, in the plugin's language.
usage_rule_text() {
  local call extra=''
  call=$(usage_call "$3" "$4")
  if [[ $5 == anglais ]]; then
    [[ $4 != project ]] || extra=" Keep the \`CLAUDE_PROJECT_DIR=\` prefix: a command run through the Bash tool does not receive the project folder, and the state must be written where the hook reads it, under \`.claude/$1/\` at the project's root."
    printf '%s\n' "**The state is on the disk; one context does one unit of work.** \`$call\` keeps the state of this work and is the authority: run it with \`show\` before anything else, record each fact as it falls with \`set <key> <value>\`, and never ask again what it holds.$extra A long job goes one unit per context: write the state at the end of each unit, then give the next unit to a fresh subagent — with this command in full — which starts with \`show\`. After a compaction or in a new session, the hook \`hooks/scripts/$2.sh\` gives the state back: go on from it."
  else
    [[ $4 != project ]] || extra=" Garde le préfixe \`CLAUDE_PROJECT_DIR=\` : une commande lancée par l'outil Bash ne reçoit pas le dossier du projet, et l'état doit s'écrire là où le hook le lit, sous \`.claude/$1/\` à la racine du projet."
    printf '%s\n' "**L'état est sur le disque ; un contexte ne fait qu'une unité de travail.** \`$call\` tient l'état de ce travail et fait foi : lance-le avec \`show\` avant toute chose, consigne chaque fait dès qu'il tombe avec \`set <clé> <valeur>\`, et ne redemande jamais ce qu'il consigne.$extra Un travail long avance une unité par contexte : écris l'état à la fin de chaque unité, puis confie l'unité suivante à un sous-agent neuf — avec cette commande entière — qui commence par \`show\`. Après une compaction ou dans une session neuve, le hook \`hooks/scripts/$2.sh\` rend l'état : reprends de là."
  fi
}
# usage_rule_add <SKILL.md> <rule>: the rule becomes the last of the key rules, with the list
# mark of the rules already there — the next number of a numbered list, a dash in a list of
# dashes, « 1. » under a section without a list. Nothing else of the skill changes.
usage_rule_add() {
  R=$2 rewrite "$1" '
    { line[NR] = $0 }
    END {
      body = 1
      if (line[1] == "---") { body = 2; while (body <= NR && line[body] != "---") body++ }
      for (i = body; i <= NR; i++) {
        if (line[i] ~ /^(```|~~~)/) fence = !fence
        if (fence || line[i] !~ /^#+ /) continue
        if (start) { end = i; break }
        if (line[i] ~ /^##? (Key rules|Règles clés)/) start = i
      }
      if (!end) end = NR + 1
      last = start
      for (i = start + 1; i < end; i++) {
        if (line[i] ~ /[^ \t\r]/) last = i
        if (line[i] ~ /^[0-9]+\. /) { numbered = 1; if (line[i] + 0 > highest) highest = line[i] + 0 }
        else if (line[i] ~ /^[-*] /) dashes = 1
      }
      mark = numbered ? (highest + 1) ". " : (dashes ? "- " : "1. ")
      for (i = 1; i <= NR; i++) {
        print line[i]
        if (!start || i != last) continue
        if (line[i] !~ /^([0-9]+\.|[-*]) / && line[i] !~ /^[ \t]+[^ \t]/) print ""
        print mark ENVIRON["R"]
        if (i + 1 == end && end <= NR) print ""
      }
    }'
}
# readme_resume_note <hook> <memory> <lang>: what the README says of a resume hook, under its
# security section: what it reads, when, and that it writes nothing.
readme_resume_note() {
  if [[ $3 == anglais ]]; then
    echo "\`hooks/scripts/$1.sh\` reads the state of \`scripts/$2.sh\` back at every session start — startup, resume, \`/clear\`, compaction — and gives it to Claude, bounded; it reads nothing else and writes nothing."
  else
    echo "\`hooks/scripts/$1.sh\` relit l'état de \`scripts/$2.sh\` au démarrage de chaque session — démarrage, reprise, \`/clear\`, compaction — et le rend à Claude, borné ; il ne lit rien d'autre et n'écrit rien."
  fi
}

# usage_hook_text <plugin> <hook> <memory> <scope> <skill> <lang>: the resume hook. What it says
# to Claude — the header line, the note of a cut — is in the plugin's language. No single quote
# in those two lines.
usage_hook_text() {
  local template where='' tool='bash \"$root/scripts/$NAME.sh\"' messages
  if [[ $4 == project ]]; then
    where='
# The project: the folder the platform gives a hook; else the folder of the session, read in the
# input; else the folder the hook runs from — where the state script falls back too.
if [[ ${CLAUDE_PROJECT_DIR:-} != /* ]]; then
  json_string CLAUDE_PROJECT_DIR cwd && [[ $CLAUDE_PROJECT_DIR == /* ]] || CLAUDE_PROJECT_DIR=$PWD
fi
while [[ $CLAUDE_PROJECT_DIR == ?*/ ]]; do CLAUDE_PROJECT_DIR=${CLAUDE_PROJECT_DIR%/}; done'
    tool='CLAUDE_PROJECT_DIR=\"$CLAUDE_PROJECT_DIR\" '$tool
  fi
  if [[ $6 == anglais ]]; then
    messages='head="$PLUGIN — state kept by this plugin ($NAME), read from the disk: $STATE_FILE. It is the authority: go on from it, and never ask again what it holds. Record each new fact as it falls: $tool set <key> <value>. The skill $PLUGIN:$SKILL gives the rules."
more="… cut here: the state file is beyond its bounds — $tool check says how."'
  else
    messages='head="$PLUGIN — état tenu par ce plugin ($NAME), relu sur le disque : $STATE_FILE. Il fait foi : reprends de là, sans redemander ce qu’il consigne. Consigne chaque fait nouveau dès qu’il tombe : $tool set <clé> <valeur>. Le skill $PLUGIN:$SKILL donne les règles."
more="… coupé ici : le fichier d’état dépasse ses bornes — $tool check dit en quoi."'
  fi
  template=$(cat <<'EOF'
#!/usr/bin/env bash
# usage-resume: memory=@NAME@ skill=@SKILL@
# @HOOK@.sh — SessionStart hook, every source.
# A session that starts, starts again (resume, clear, fork) or comes out of a compaction
# receives the state that @PLUGIN@ keeps for its users with scripts/@NAME@.sh (scope @SCOPE@):
# one header line, then the state file as it is on the disk — plain text on stdout, which the
# platform adds to the context.
# Inert without a state: while the state file is absent, unreadable or without a state line,
# nothing is printed. Bash builtins alone, with or without a state: no jq, no subprocess.
# Bounded: the state script bounds the state it writes; whatever the file holds, this hook prints
# at most @LINES@ of its lines, @LINE@ bytes a line and @BYTES@ bytes in all, cut between two
# characters — @OUTPUT@ bytes with the header and the note of a cut, under the 10,000 characters
# the platform keeps.
# It writes nothing, anywhere.
# Fail-open: it never blocks a session. An unreadable input, a state file that is gone: at worst
# nothing is printed, and the exit code is 0; hooks.json sets "onFailure": "continue".
# The second line is the marker that plugin-forge and the tests read back: the state script this
# hook gives back, and the skill that carries the switch rule.
PLUGIN=@PLUGIN@ NAME=@NAME@ SKILL=@SKILL@
MAX_LINES=@LINES@ MAX_LINE_BYTES=@LINE@ MAX_BYTES=@BYTES@ MAX_READ=@READ@
IFS= read -r -d '' input || true

# json_string <name> <key>: <name> set to the string value of the first "<key>" of the input, by
# bash alone. A quote inside a JSON string is escaped: "<key>" followed by a colon is a key.
json_string() {
  local re="\"$2\"[[:space:]]*:[[:space:]]*\"((\\\\.|[^\"\\\\])*)\"" value
  [[ $input =~ $re ]] || return 1
  value=${BASH_REMATCH[1]//\\\"/\"}
  printf -v "$1" '%b' "${value//\\\//\/}"
}

# 1. Fast path: another event, no state. An input without an event is read as a session that
# starts.
json_string event hook_event_name || event=SessionStart
[[ $event == SessionStart ]] || exit 0@WHERE@
# Where the state lives: the rule of the state script, as it is there.
@STATE_FILE@
[[ -f $STATE_FILE && -r $STATE_FILE ]] || exit 0
state="" capped=0
{ IFS= read -r -d '' -n "$MAX_READ" state <"$STATE_FILE" || true; } 2>/dev/null
# A file that runs past what is read of it: the last line read may be half a line, it is
# dropped; the cut is said below.
if ((${#state} >= MAX_READ)); then
  capped=1
  [[ $state != *$'\n'* ]] || state=${state%$'\n'*}
fi
[[ $'\n'$state == *$'\n- '* ]] || exit 0

# 2. A state: one header line, then the state within its bounds.
# clip <name> <max>: the variable cut to <max> bytes at most, never inside a UTF-8 character, an
# ellipsis in place of what is cut.
clip() {
  local LC_ALL=C text=${!1} max=$(($2 - 3))
  ((${#text} > $2)) || return 0
  while ((max > 0)) && [[ ${text:max:1} == [$'\x80'-$'\xbf'] ]]; do max=$((max - 1)); done
  printf -v "$1" '%s…' "${text:0:max}"
}
# bounded <text>: OUT set to the lines of the text that fit — MAX_LINES of them, MAX_LINE_BYTES
# each, MAX_BYTES in all; CUT says whether some did not.
bounded() {
  local LC_ALL=C text=$1 line count=0
  OUT="" CUT=0
  while [[ -n $text ]]; do
    line=${text%%$'\n'*}
    if [[ $text == *$'\n'* ]]; then text=${text#*$'\n'}; else text=""; fi
    clip line "$MAX_LINE_BYTES"
    if ((count >= MAX_LINES || ${#OUT} + ${#line} + 1 > MAX_BYTES)); then CUT=1; break; fi
    OUT+=$line$'\n'
    count=$((count + 1))
  done
}
# The state script, by its whole path: a command run through the Bash tool does not receive the
# folder of the plugin.
self=${BASH_SOURCE[0]}
[[ $self == /* ]] || self=$PWD/$self
if [[ $self == */hooks/scripts/* ]]; then root=${self%/hooks/scripts/*}; else root=${self%/*}/../..; fi
tool="@TOOL@"
@MESSAGES@
clip head @HEAD@
clip more @CUT@
bounded "$state"
((capped == 0)) || CUT=1
printf '%s\n%s' "$head" "$OUT"
((CUT == 0)) || printf '%s\n' "$more"
exit 0
EOF
  )
  template=${template//@WHERE@/"$where"}
  template=${template//@STATE_FILE@/"$(usage_state_file "$4")"}
  template=${template//@TOOL@/"$tool"}
  template=${template//@MESSAGES@/"$messages"}
  template=${template//@PLUGIN@/"$1"}
  template=${template//@HOOK@/"$2"}
  template=${template//@NAME@/"$3"}
  template=${template//@SCOPE@/"$4"}
  template=${template//@SKILL@/"$5"}
  template=${template//@LINES@/"$((USAGE_MAX_LINES + 2))"}
  template=${template//@LINE@/"$USAGE_LINE_BYTES"}
  template=${template//@BYTES@/"$USAGE_BYTES"}
  template=${template//@READ@/"$USAGE_READ_CHARS"}
  template=${template//@HEAD@/"$USAGE_HEAD_BYTES"}
  template=${template//@CUT@/"$USAGE_CUT_BYTES"}
  printf '%s\n' "${template//@OUTPUT@/"$USAGE_OUTPUT_BYTES"}"
}

# usage_hook_test_text <plugin> <hook> <memory> <scope> <max> <skill>: the test of the resume
# hook on simulated inputs, in a temporary home and project. Its labels are in French, as every
# generated test.
usage_hook_test_text() {
  local template state fire quiet cases call
  call=$(usage_call "$3" "$4")
  if [[ $4 == project ]]; then
    state='state() { CLAUDE_PROJECT_DIR="$project" bash "$tool" "$@"; }'
    fire='fire() { run_hook "$HOOK" "$1" "${@:2}" "CLAUDE_PROJECT_DIR=$project"; }'
    quiet='no_state() { CLAUDE_PROJECT_DIR="$project" bash "$HOOK" <"$TMP/sans-etat.json"; }'
    cases='has "en-tête : la commande passe le dossier du projet au script" "$header" "CLAUDE_PROJECT_DIR=\"$project\" bash \"$tool\" set "
same "le hook lit le fichier que le script écrit, sous .claude/@PLUGIN@/ du projet" "$file" "$project/.claude/@PLUGIN@/@NAME@.md"
fire "$(session startup "$project/src")"
same "depuis un sous-dossier : le dossier de projet de la plateforme, le même état" "$HOOK_STDOUT" "$point"
run_hook "$HOOK" "$(session startup "$project")"
same "sans CLAUDE_PROJECT_DIR : le dossier de la session, lu dans l'"'"'entrée" "$HOOK_STDOUT" "$point"
run_hook "$HOOK" "$(session startup "$other")"
expect_silent_allow "une session d'"'"'un autre projet ne reçoit rien"
run_hook "$HOOK" "$(session startup "$project")" "CLAUDE_PROJECT_DIR=$other"
expect_silent_allow "le dossier de projet de la plateforme l'"'"'emporte sur celui de l'"'"'entrée, comme pour le script"'
  else
    state='state() { bash "$tool" "$@"; }'
    fire='fire() { run_hook "$HOOK" "$1" "${@:2}"; }'
    quiet='no_state() { bash "$HOOK" <"$TMP/sans-etat.json"; }'
    cases='same "le hook lit le fichier que le script écrit, dans le dossier de données de l'"'"'utilisateur" "$file" "$XDG_DATA_HOME/@PLUGIN@/@NAME@.md"
fire "$(session startup "$other")"
same "le même état, quel que soit le dossier de la session" "$HOOK_STDOUT" "$point"
env -u XDG_DATA_HOME bash "$tool" set étape "sous le dossier personnel" >/dev/null 2>&1
run_hook "$HOOK" "$(session startup "$project")" -u XDG_DATA_HOME
expect_state "sans XDG_DATA_HOME : l'"'"'état sous ~/.local/share" "$HOME/.local/share/@PLUGIN@/@NAME@.md"
has "… celui-là, pas l'"'"'autre" "$HOOK_STDOUT" "- étape : sous le dossier personnel"'
  fi
  template=$(cat <<'EOF'
#!/usr/bin/env bash
# Resume hook @HOOK@ (SessionStart, every source) on simulated inputs, without a session: it gives
# back the state that scripts/@NAME@.sh keeps (scope @SCOPE@). Silent while there is no state, on
# bash builtins alone; once the state script wrote one, a header line then the state as it is on
# the disk, for every source; bounded whatever the file holds; fail-open on every input; nothing
# written. Then its entry in hooks/hooks.json and the switch rule of the skill @SKILL@.
# Everything happens in a temporary home and project: nothing of the machine is read or written.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="hook de reprise @HOOK@"
HOOK="$SCRIPTS/@HOOK@.sh"
tool="$PLUGIN_ROOT/scripts/@NAME@.sh"
new_tmp
export HOME="$TMP/user-home" XDG_DATA_HOME="$TMP/donnees" USAGE_TODAY=2026-01-15
project=$TMP/projet other=$TMP/ailleurs empty=$TMP/bin-vide
mkdir -p "$HOME" "$project/src" "$other" "$empty"
# Without a cwd in its input the hook falls back on the folder it runs from: never a real project.
cd "$other" || exit 2
# state: the state script, called as the skill calls it. fire <input> [env]: the hook, as the
# platform runs it.
@STATE@
@FIRE@
# session <source> <cwd>: a SessionStart input.
session() {
  jq -nc --arg s "$1" --arg d "$2" '{session_id: "test", transcript_path: "/work/test.jsonl", cwd: $d,
    hook_event_name: "SessionStart", source: $s, model: "claude-test"}'
}
# snapshot <dir>: every file with its checksum, and every path: what a write would change.
snapshot() { (cd "$1" && find . -path ./.git -prune -o -type f -exec cksum {} + | sort -k 3 && find . -path ./.git -prune -o -print | sort); }
# expect_state <label> [state file]: exit 0, nothing on stderr, one header line, then the state as
# it is on the disk.
expect_state() {
  local from=${2:-$file}
  if [[ $HOOK_STATUS == 0 && -z $HOOK_STDERR && -s $from && $(tail -n +2 <<<"$HOOK_STDOUT") == "$(cat "$from")" ]]; then pass "$1"
  else fail "$1" "attendu une ligne d'en-tête puis l'état, sortie 0 ; obtenu exit $HOOK_STATUS ; stdout : ${HOOK_STDOUT:0:200} ; stderr : ${HOOK_STDERR:0:200}"; fi
}
# expect_bounded <label>: @OUTPUT@ bytes and @OUT_LINES@ lines at most, cut between two characters.
expect_bounded() {
  local LC_ALL=C lines
  lines=$(grep -c '' <<<"$HOOK_STDOUT")
  if [[ $HOOK_STATUS == 0 && -n $HOOK_STDOUT ]] && ((${#HOOK_STDOUT} <= @OUTPUT@ && lines <= @OUT_LINES@)) \
    && jq -e -Rs 'contains("\ufffd") | not' <<<"$HOOK_STDOUT" >/dev/null 2>&1; then pass "$1"
  else fail "$1" "attendu @OUTPUT@ octets et @OUT_LINES@ lignes au plus, sans caractère coupé ; obtenu exit $HOOK_STATUS, ${#HOOK_STDOUT} octets, $lines lignes"; fi
}

echo "-- câblage"
wired='.args == ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/@HOOK@.sh"]'
ok "hooks.json : le hook sur SessionStart, toutes les sources, forme exec, fail-open" jq -e "
  [.hooks.SessionStart[]? | select(any(.hooks[]?; $wired))]
  == [{matcher: \"@SOURCES@\", hooks: [{type: \"command\", command: \"bash\",
       args: [\"\${CLAUDE_PLUGIN_ROOT}/hooks/scripts/@HOOK@.sh\"], timeout: 10, onFailure: \"continue\"}]}]" "$PLUGIN_ROOT/hooks/hooks.json"
ok "hooks.json : sur aucun autre événement" jq -e "
  [.hooks | to_entries[] | select(.key != \"SessionStart\") | .value[]?.hooks[]? | select($wired)] == []" "$PLUGIN_ROOT/hooks/hooks.json"
same "shebang portable" "$(head -n 1 "$HOOK" 2>/dev/null)" '#!/usr/bin/env bash'
same "marqueur en deuxième ligne : l'état rendu, le skill qui porte la règle" "$(sed -n 2p "$HOOK" 2>/dev/null)" "# usage-resume: memory=@NAME@ skill=@SKILL@"
ok "déclaré fail-open" grep -q '^# Fail-open' "$HOOK"
ok "bash -n" bash -n "$HOOK"
if [[ -f $HOOK ]] && ! grep -v '^[[:space:]]*#' "$HOOK" | grep -qE 'exit +[1-9]'; then pass "aucune sortie autre que 0 : il ne bloque jamais une session"
else fail "aucune sortie autre que 0 : il ne bloque jamais une session"; fi

echo "-- sans état : silence, sur les seuls builtins de bash"
file=$(state path)
before=$(snapshot "$TMP")
before_plugin=$(snapshot "$PLUGIN_ROOT")
for source in startup resume clear compact fork; do
  fire "$(session "$source" "$project")"
  expect_silent_allow "sans état, source $source : silence, sortie 0"
done
# PATH is empty, and every command bash would look up there lands in the trap.
command_not_found_handle() { printf '%s\n' "$1" >>"$RESUME_TEST_LOOKUPS"; return 127; }
export -f command_not_found_handle
export RESUME_TEST_LOOKUPS=$TMP/commandes-cherchees
: >"$RESUME_TEST_LOOKUPS"
PATH=$empty "$BASH" -c 'programme-absent' >/dev/null 2>&1
same "le piège mord : une commande cherchée y tombe" "$(<"$RESUME_TEST_LOOKUPS")" "programme-absent"
: >"$RESUME_TEST_LOOKUPS"
fire "$(session startup "$project")" "PATH=$empty"
expect_silent_allow "sans état, PATH vide : silence"
same "sans état : aucune commande cherchée" "$(<"$RESUME_TEST_LOOKUPS")" ""
# The trace of the same run: no command substitution (++), no command run by its path (+ /…).
trace=$(session startup "$project" | PATH=$empty PS4='+ ' "$BASH" -x "$HOOK" 2>&1 >/dev/null)
if [[ $trace == '+ '* ]] && ! grep -qE '^\+\+|^\+ /' <<<"$trace"; then pass "sans état : ni sous-shell ni sous-processus"
else fail "sans état : ni sous-shell ni sous-processus" "trace : ${trace:0:400}"; fi
rm -f "$RESUME_TEST_LOOKUPS"
same "sans état : rien n'est écrit" "$(snapshot "$TMP")" "$before"
# A plugin hook fires in every session: where it has nothing to say it must cost next to nothing.
session startup "$project" >"$TMP/sans-etat.json"
@QUIET@
ms=$(median_ms 9 no_state)
if ((ms <= 10)); then pass "sans état : médiane de $ms ms"; else skip "sans état : médiane de $ms ms" "au-delà de 10 ms, à alléger"; fi
rm -f "$TMP/sans-etat.json"

echo "-- avec un état : une ligne d'en-tête, puis l'état tel qu'il est sur le disque"
state set étape "relire le premier fichier" 2>/dev/null
state set suite "écrire le test" 2>/dev/null
fire "$(session startup "$project")"
expect_status "startup : sortie 0" 0
same "startup : rien sur stderr" "$HOOK_STDERR" ""
point=$HOOK_STDOUT
[[ -n $point && $point != '{'* ]] && pass "startup : du texte simple, que la plateforme ajoute au contexte" \
  || fail "startup : du texte simple, que la plateforme ajoute au contexte" "obtenu : ${point:0:200}"
expect_state "startup : l'en-tête, puis l'état"
has "l'état est celui que donne le script, tel quel" "$point" "$(state show)"
has "… avec la dernière clé écrite" "$point" "- suite : écrire le test — 2026-01-15"
header=$(head -n 1 <<<"$point")
has "en-tête : le plugin" "$header" "@PLUGIN@ — "
has "en-tête : le fichier d'état" "$header" "$file"
has "en-tête : la commande du script d'état, par son chemin entier" "$header" "bash \"$tool\" set "
has "en-tête : le skill qui porte les règles" "$header" "@PLUGIN@:@SKILL@"
for source in resume clear compact fork; do
  fire "$(session "$source" "$project")"
  [[ $HOOK_STATUS == 0 && -z $HOOK_STDERR && -n $point && $HOOK_STDOUT == "$point" ]] && pass "source $source : le même état, sortie 0" \
    || fail "source $source : le même état, sortie 0" "exit $HOOK_STATUS ; stdout : ${HOOK_STDOUT:0:200}"
done
export RESUME_TEST_LOOKUPS=$TMP/commandes-cherchees
: >"$RESUME_TEST_LOOKUPS"
fire "$(session compact "$project")" "PATH=$empty"
same "avec un état, PATH vide : le même état" "$HOOK_STDOUT" "$point"
same "avec un état : aucune commande cherchée non plus" "$(<"$RESUME_TEST_LOOKUPS")" ""
rm -f "$RESUME_TEST_LOOKUPS"
unset -f command_not_found_handle
unset RESUME_TEST_LOOKUPS
@CASES@

echo "-- entrées illisibles : fail-open"
fire ''
same "entrée vide : lue comme une session qui démarre, l'état est rendu" "$HOOK_STDOUT" "$point"
fire 'ceci n est pas du JSON'
expect_status "entrée qui n'est pas du JSON : sortie 0" 0
same "… rien sur stderr" "$HOOK_STDERR" ""
fire '{"hook_event_name": "SessionStart", "source": "startup", "cwd": "'"$project"
expect_status "JSON tronqué : sortie 0" 0
fire '{"hook_event_name": ["SessionStart"], "cwd": 42}'
expect_status "événement et cwd qui ne sont pas des textes : sortie 0" 0
fire "$(jq -nc --arg d "$project" '{hook_event_name: "Stop", cwd: $d}')"
expect_silent_allow "un autre événement : silence"
cp "$file" "$TMP/etat-garde.md"
state forget étape 2>/dev/null
state forget suite 2>/dev/null
same "il ne reste que le titre de l'état" "$(cat "$file")" "# @PLUGIN@ — @NAME@"
fire "$(session startup "$project")"
expect_silent_allow "un état sans aucune ligne : silence"
: >"$file"
fire "$(session startup "$project")"
expect_silent_allow "un fichier d'état vide : silence"
cp "$TMP/etat-garde.md" "$file"

echo "-- sortie bornée"
# A state at its bounds, written by the state script, goes through whole.
long=$(printf 'é%.0s' {1..300})
for ((i = 1; i <= @MAX@ + 3; i++)); do state set "longue-$i" "$long" 2>/dev/null; done
fire "$(session startup "$project")"
expect_state "un état à ses bornes est rendu en entier"
expect_bounded "… dans la borne de la sortie"
# A state file far beyond its form: lines and bytes are capped all the same, and the cut is said.
euros=$(printf '€%.0s' {1..40})
{ printf '# @PLUGIN@ — @NAME@\n\n'; for n in {1..400}; do printf -- '- clé %d : %s — 2026-01-15\n' "$n" "$euros"; done; } >"$file"
fire "$(session startup "$project")"
expect_bounded "fichier d'état démesuré : sortie bornée"
has "fichier démesuré : le début de l'état est là" "$HOOK_STDOUT" "- clé 1 : $euros — 2026-01-15"
has "fichier démesuré : la coupe est dite, et renvoie au script d'état" "$(tail -n 1 <<<"$HOOK_STDOUT")" "bash \"$tool\" check"
# One oversized line, from an even then an odd offset: a cut counted in bytes would fall inside a
# two-byte character at least once.
for shift in "" x; do
  printf '# @PLUGIN@ — @NAME@\n\n- longue : %s%s — 2026-01-15\n- suivante : là — 2026-01-15\n' "$shift" "$(printf 'é%.0s' {1..10000})" >"$file"
  fire "$(session startup "$project")"
  expect_bounded "ligne démesurée${shift:+, décalée d'un octet} : sortie bornée"
  has "ligne démesurée${shift:+, décalée d'un octet} : son début est là" "$HOOK_STDOUT" "- longue : ${shift}ééé"
  has "ligne démesurée${shift:+, décalée d'un octet} : coupée entre deux caractères, la coupe est dite" "$HOOK_STDOUT" "é…"
  has "ligne démesurée${shift:+, décalée d'un octet} : la ligne suivante reste" "$HOOK_STDOUT" "- suivante : là — 2026-01-15"
done
# Lines that run past what the hook reads of the file: what it did not read is not printed, and
# the cut is said all the same.
{ printf '# @PLUGIN@ — @NAME@\n\n'; for n in 1 2 3 4; do printf -- '- longue-%d : %s — 2026-01-15\n' "$n" "$(printf 'é%.0s' {1..10000})"; done
  printf -- '- dernière : là — 2026-01-15\n'; } >"$file"
fire "$(session startup "$project")"
expect_bounded "fichier au-delà de ce que le hook en lit : sortie bornée"
has "… son début est là" "$HOOK_STDOUT" "- longue-1 : ééé"
lacks "… la ligne qu'il n'a pas lue n'y est pas" "$HOOK_STDOUT" "- dernière"
has "… et la coupe est dite" "$(tail -n 1 <<<"$HOOK_STDOUT")" "bash \"$tool\" check"
cp "$TMP/etat-garde.md" "$file"

echo "-- rien n'est écrit"
rm -f "$TMP/etat-garde.md"
before=$(snapshot "$TMP")
mkdir "$TMP/tmp-du-hook"
for source in startup resume clear compact fork; do
  fire "$(session "$source" "$project")" "TMPDIR=$TMP/tmp-du-hook"
done
same "rien ne reste dans le dossier temporaire" "$(ls -A "$TMP/tmp-du-hook")" ""
rmdir "$TMP/tmp-du-hook"
same "l'état, le projet et le dossier personnel sont les mêmes, octet pour octet" "$(snapshot "$TMP")" "$before"
same "rien n'est écrit dans le dossier du plugin" "$(snapshot "$PLUGIN_ROOT")" "$before_plugin"

echo "-- la règle de bascule du skill @SKILL@"
rules=$(awk '/^#+ / { inside = ($0 ~ /^##? (Key rules|Règles clés)/) } inside' "$PLUGIN_ROOT/skills/@SKILL@/SKILL.md" 2>/dev/null)
rule=$(grep -F 'hooks/scripts/@HOOK@.sh' <<<"$rules")
same "une règle clé du skill, une seule, nomme ce hook" "$(grep -c . <<<"$rule")" "1"
has "règle : le script d'état, appelé là où le hook lit" "$rule" '`@CALL@`'
has "règle : lire l'état d'abord" "$rule" '`show`'
has "règle : consigner chaque fait dès qu'il tombe" "$rule" '`set <'
finish
EOF
  )
  template=${template//@STATE@/"$state"}
  template=${template//@FIRE@/"$fire"}
  template=${template//@QUIET@/"$quiet"}
  template=${template//@CASES@/"$cases"}
  template=${template//@CALL@/"$call"}
  template=${template//@PLUGIN@/"$1"}
  template=${template//@HOOK@/"$2"}
  template=${template//@NAME@/"$3"}
  template=${template//@SCOPE@/"$4"}
  template=${template//@MAX@/"$5"}
  template=${template//@SKILL@/"$6"}
  template=${template//@SOURCES@/"$USAGE_RESUME_SOURCES"}
  template=${template//@OUT_LINES@/"$((USAGE_MAX_LINES + 4))"}
  printf '%s\n' "${template//@OUTPUT@/"$USAGE_OUTPUT_BYTES"}"
}

resume_check() {
  local memory=${OPT[memory]-} skill=${OPT[skill]-} states scope max other
  required skill "un hook de reprise pose la règle de bascule dans un skill du plugin"
  [[ $ADD_PLUGIN =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] \
    || die "nom du plugin illisible ou hors forme dans plugin.json : l'état se lit dans un dossier à ce nom"
  [[ $skill =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ && -f $ADD_DIR/skills/$skill/SKILL.md ]] || die "le skill « $skill » n'existe pas dans le plugin"
  usage_has_rules "$ADD_DIR/skills/$skill/SKILL.md" \
    || die "skills/$skill/SKILL.md n'a pas de section « ## Key rules » : la règle de bascule s'y ajoute"
  states=$(usage_scripts "$ADD_DIR" | sed -E 's#^scripts/(.*)\.sh$#\1#' | tr '\n' ' ')
  states=${states% }
  [[ -n $states ]] \
    || die "le plugin ne tient pas de mémoire à l'usage : un hook de reprise rend un état — forge.sh add $ADD_DIR usage-memory <nom> --scope <user|project> d'abord"
  if [[ -z $memory ]]; then
    [[ $states != *' '* ]] || die "le plugin tient plusieurs mémoires à l'usage ($states) : --memory <nom> dit laquelle le hook rend"
    memory=$states
  fi
  [[ " $states " == *" $memory "* ]] \
    || die "« $memory » n'est pas une mémoire à l'usage du plugin : scripts/$memory.sh ne porte pas le marqueur d'un script d'état — mémoires à l'usage du plugin : $states"
  hooks_readable
  absent "hooks/scripts/$ADD_NAME.sh"
  other=$(usage_resume_hook "$ADD_DIR" "$memory")
  [[ -z $other ]] || die "la mémoire « $memory » est déjà rendue par $other : un seul hook de reprise par état"
  read -r scope max < <(usage_marker "$ADD_DIR/scripts/$memory.sh")
  OPT[memory]=$memory OPT[scope]=$scope OPT[max]=$max
  ADD_TEST=tests/hooks/test_$ADD_SLUG.sh
  ADD_COST="aucun token permanent ; hooks/scripts/$ADD_NAME.sh s'exécute à chaque démarrage de session (${USAGE_RESUME_SOURCES//|/, }) : sans état il n'imprime rien, sur les seuls builtins de bash, et son test le mesure ; avec un état il l'ajoute au contexte de la session, $USAGE_OUTPUT_BYTES octets au plus ; la règle de bascule s'ajoute au corps du skill $skill, chargé à l'appel"
  [[ $scope != project ]] \
    || ADD_COST+=" ; portée project : une commande que Claude lance par l'outil Bash ne reçoit pas CLAUDE_PROJECT_DIR — la règle fait passer le dossier du projet au script, qui écrit là où le hook lit"
}
resume_test() {
  usage_hook_test_text "$ADD_PLUGIN" "$ADD_NAME" "${OPT[memory]}" "${OPT[scope]}" "${OPT[max]}" "${OPT[skill]}"
}
# The hook, its entry in hooks/hooks.json — merged with what the file already holds — the switch
# rule in the skill, once, and the note of the README.
resume_write() {
  local lang memory=${OPT[memory]} skill=${OPT[skill]} scope=${OPT[scope]}
  lang=$(plugin_lang "$ADD_DIR")
  mkdir -p "$ADD_DIR/hooks/scripts"
  usage_hook_text "$ADD_PLUGIN" "$ADD_NAME" "$memory" "$scope" "$skill" "$lang" >"$ADD_DIR/hooks/scripts/$ADD_NAME.sh"
  hooks_merge SessionStart "$USAGE_RESUME_SOURCES" "$(jq -nc --arg s "\${CLAUDE_PLUGIN_ROOT}/hooks/scripts/$ADD_NAME.sh" \
    '{type: "command", command: "bash", args: [$s], timeout: 10, onFailure: "continue"}')"
  grep -qF "hooks/scripts/$ADD_NAME.sh" "$ADD_DIR/skills/$skill/SKILL.md" \
    || usage_rule_add "$ADD_DIR/skills/$skill/SKILL.md" "$(usage_rule_text "$ADD_PLUGIN" "$ADD_NAME" "$memory" "$scope" "$lang")"
  [[ ! -f $ADD_DIR/README.md ]] \
    || readme_note_add "$ADD_DIR/README.md" "$(readme_resume_note "$ADD_NAME" "$memory" "$lang")" "$lang"
}
