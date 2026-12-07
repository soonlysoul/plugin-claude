# shellcheck shell=bash
# Form of a usage memory: the state a plugin keeps for its users, written by its state script.
# Standalone (bash, sed, awk): a plugin that keeps such a state carries this file — forge.sh add
# lays it with the state — so its suite checks the state without plugin-forge. A plugin without
# usage memory does not carry it.
# usage_marker <script>: « <scope> <max> », read from the marker of a state script.
# usage_form_errors <state file> <max lines>: one line per error, nothing when the state is
# well-formed.

# The marker is the second line of a state script: its kind, its scope and its bound in lines.
USAGE_MARKER='^# usage-memory: scope=(user|project) max=([1-9][0-9]{0,2})$'
# The bounds every usage memory shares: bytes per line, bytes of the whole file — so a state
# always fits in the 10,000 characters a hook may add to a session — and the largest bound in
# lines a state may declare.
USAGE_LINE_BYTES=200
USAGE_BYTES=8000
USAGE_MAX_LINES=100

# usage_marker <script>: prints « <scope> <max> »; fails when the second line is not a marker.
usage_marker() {
  local found
  found=$(sed -n -E "2s/$USAGE_MARKER/\1 \2/p" "$1" 2>/dev/null)
  [[ -n $found && ${found#* } -le $USAGE_MAX_LINES ]] || return 1
  printf '%s\n' "$found"
}

# usage_form_errors <state file> <max lines>: the first line is a title, the second is empty,
# every other line is « - <key> : <value> — <YYYY-MM-DD> », one per key; at most <max lines> of
# them, USAGE_LINE_BYTES bytes each, USAGE_BYTES bytes in all.
usage_form_errors() {
  local name=${1##*/}
  [[ -f $1 ]] || { echo "$name absent"; return; }
  LC_ALL=C awk -v name="$name" -v max="$2" -v bytes="$USAGE_LINE_BYTES" -v total="$USAGE_BYTES" '
    { size += length($0) + 1 }
    NR == 1 { if ($0 !~ /^# [^ ]/) printf "%s:1 : titre « # <plugin> — <nom> » attendu en première ligne\n", name; next }
    NR == 2 { if ($0 != "") printf "%s:2 : ligne vide attendue sous le titre\n", name; next }
    {
      if (length($0) > bytes) printf "%s:%d : ligne de %d octets, %d au plus\n", name, NR, length($0), bytes
      if ($0 !~ /^- [^:]+ : .+ — [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) {
        printf "%s:%d : ligne hors forme — « - clé : valeur — AAAA-MM-JJ » attendu\n", name, NR
        next
      }
      lines++
      key = substr($0, 3, index($0, " : ") - 3)
      if (key in seen) printf "%s:%d : clé en double : %s\n", name, NR, key
      seen[key] = 1
    }
    END {
      if (NR == 0) printf "%s : fichier vide — un titre attendu en première ligne\n", name
      if (lines > max) printf "%s : %d lignes d’état, %d au plus\n", name, lines, max
      if (size > total) printf "%s : état de %d octets, %d au plus\n", name, size, total
    }' "$1"
}
