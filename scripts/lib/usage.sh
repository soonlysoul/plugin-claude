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
