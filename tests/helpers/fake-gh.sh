# shellcheck shell=bash
# A fake `gh`, for the tests of the commands that read GitHub. It never reaches the network nor
# the real gh: `fake_gh <fixtures>` writes an executable `gh` under TMP, first in PATH, that serves
# the files of <fixtures> — read-only calls, raw JSON, no --jq nor --template:
#   gh api [--paginate] <path>          <fixtures>/api/<path>.json ; <path>.err instead: its text on
#                                       stderr, exit 1 ; neither: « Not Found (HTTP 404) », exit 1
#   gh pr list … --state <s> …          <fixtures>/pr-<s>.json, exit 1 when it is missing
#   gh repo list <owner> …              <fixtures>/repos.json, exit 1 when it is missing
# Every call is appended to <fixtures>/calls.log; a write — a method other than GET, a field, an
# input, pr create/merge/close/edit, repo archive/delete/edit — is logged « ÉCRITURE » and exits 3.

# fake_gh <fixtures dir>: installs the fake, or points it at other fixtures.
fake_gh() {
  local bin=$TMP/bin-gh
  mkdir -p "$bin" "$1"
  {
    printf '#!/usr/bin/env bash\nset -u\nF=%q\n' "$(cd "$1" && pwd -P)"
    cat <<'FAKE'
log() { printf '%s\n' "$*" >>"$F/calls.log"; }
write() { log "ÉCRITURE gh $*"; echo "fake gh: write refused: gh $*" >&2; exit 3; }
serve() { [[ -f $1 ]] || { echo "fake gh: no fixture ${1#"$F"/}" >&2; exit 1; }; cat "$1"; }
args=("$@") state='' path=''
for ((i = 0; i < $#; i++)); do
  a=${args[i]} next=${args[i + 1]:-}
  case $a in
    -X | --method) [[ ${next^^} == GET ]] || write "$@" ;;
    -X?* | --method=*) v=${a#-X} v=${v#--method=}; [[ ${v^^} == GET ]] || write "$@" ;;
    -f | -F | --field | --raw-field | --input | -f?* | -F?* | --field=* | --raw-field=* | --input=*) write "$@" ;;
    -q | --jq | -t | --template | --jq=* | --template=*) log "gh $*"; echo "fake gh: $a is not played: raw JSON only" >&2; exit 64 ;;
    --state | -s) state=$next ;;
    --state=*) state=${a#--state=} ;;
  esac
done
case "${1:-} ${2:-}" in "pr create" | "pr merge" | "pr close" | "pr edit" | "repo archive" | "repo delete" | "repo edit") write "$@" ;; esac
log "gh $*"
case "${1:-} ${2:-}" in
  "pr list") serve "$F/pr-${state:-open}.json" ;;
  "repo list") serve "$F/repos.json" ;;
  api\ *)
    for a in "${@:2}"; do [[ $a == -* ]] || path=$a; done
    if [[ -f $F/api/$path.json ]]; then cat "$F/api/$path.json"
    elif [[ -f $F/api/$path.err ]]; then cat "$F/api/$path.err" >&2; exit 1
    else printf '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; fi ;;
  *) echo "fake gh: not played: gh $*" >&2; exit 64 ;;
esac
FAKE
  } >"$bin/gh"
  chmod +x "$bin/gh"
  [[ :$PATH: == *":$bin:"* ]] || export PATH="$bin:$PATH"
}

# fake_gh_plugin <fixtures> <owner/repo> <name> <version> <description> [tag...]: the readers of
# one plugin repository — its plugin.json on the default branch, public and not archived, its tags.
fake_gh_plugin() {
  local f=$1 repo=$2 name=$3 version=$4 description=$5
  shift 5
  mkdir -p "$f/api/repos/$repo/contents/.claude-plugin"
  jq -n --arg c "$(jq -n --arg n "$name" --arg v "$version" --arg d "$description" '{name: $n, version: $v, description: $d}' | base64)" \
    '{name: "plugin.json", path: ".claude-plugin/plugin.json", encoding: "base64", content: $c}' >"$f/api/repos/$repo/contents/.claude-plugin/plugin.json.json"
  jq -n --arg r "$repo" '{full_name: $r, private: false, archived: false, default_branch: "main"}' >"$f/api/repos/$repo.json"
  jq -n '[$ARGS.positional[] | {name: .}]' --args -- "$@" >"$f/api/repos/$repo/tags.json"
}

# path_without_gh: a PATH where every command of the current one is found, except gh.
path_without_gh() {
  local bin=$TMP/bin-sans-gh dir
  if [[ ! -d $bin ]]; then
    mkdir -p "$bin"
    local IFS=:
    for dir in $PATH; do [[ -d $dir ]] && ln -s "$dir"/* "$bin"/ 2>/dev/null; done
    rm -f "$bin/gh"
  fi
  printf '%s' "$bin"
}
