#!/usr/bin/env bash
# plugin-forge's deterministic tool: everything the skills must not leave to judgment.
# Usage: forge.sh <command> [arguments] — `forge.sh help` lists the commands.
# Exit codes: 0 done, 1 a check found gaps or a step failed, 2 refused (usage, prerequisite).
set -u
FORGE_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
for lib in "$FORGE_ROOT"/scripts/lib/*.sh; do
  # shellcheck source=/dev/null
  . "$lib"
done

# Each library declares its commands as `cmd_<name>` and documents them with `# @cmd` lines.
cmd_help() {
  say "forge.sh <commande> [arguments]"
  grep -h '^# @cmd ' "$FORGE_ROOT"/scripts/lib/*.sh | sed 's/^# @cmd /  /' | sort
}

cmd=${1:-help}
[[ $# -gt 0 ]] && shift
fn="cmd_${cmd//-/_}"
declare -F "$fn" >/dev/null || die "commande inconnue : $cmd — forge.sh help"
"$fn" "$@"
