# shellcheck shell=bash
# Shared helpers of forge.sh. What Soon reads is in French; code and comments are in English.

OWNER=soonlysoul
MARKET_NAME=soon
MARKET_REPO=soonlysoul/claude-plugins
MEMORY=docs/memoire

say() { printf '%s\n' "$*"; }
warn() { printf '%s\n' "$*" >&2; }
# die <message>: a refusal — nothing was done.
die() { printf 'refusé : %s\n' "$*" >&2; exit 2; }
# need <tool...>: a missing dependency is reported, never installed.
need() {
  local tool
  for tool in "$@"; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool est requis et introuvable dans le PATH ; plugin-forge n'installe rien"
  done
}
# The clock, overridable so a test gets stable output.
today() { printf '%s' "${FORGE_TODAY:-$(date +%F)}"; }
now_iso() { printf '%s' "${FORGE_NOW:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"; }
# abs_dir <dir>: the absolute path of an existing directory.
abs_dir() {
  [[ -d ${1:-} ]] || die "dossier introuvable : ${1:-(aucun)}"
  (cd "$1" && pwd -P)
}
# plugin_name <dir>: the name the manifest declares, empty when unreadable.
plugin_name() { jq -r '.name // empty | tostring' "$1/.claude-plugin/plugin.json" 2>/dev/null; }
# claude_version: the installed Claude Code version, empty when claude is missing.
claude_version() { claude --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1; }
# one_line <text>: a value that fits on one memory line.
one_line() { tr '\n\t' '  ' <<<"$1" | sed 's/  */ /g; s/^ //; s/ $//'; }
