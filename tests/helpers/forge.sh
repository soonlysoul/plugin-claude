# shellcheck shell=bash disable=SC2034
# Helpers of plugin-forge's own tests: the tool under test, a fixed clock, an isolated lessons home.
FORGE="$PLUGIN_ROOT/scripts/forge.sh"
export FORGE_TODAY=2026-12-07 FORGE_NOW=2026-12-07T10:00:00Z
forge() { bash "$FORGE" "$@"; }
# isolate: a fresh TMP, with the lessons, the marketplace and the installed plugins under it.
isolate() {
  new_tmp
  export PLUGIN_FORGE_HOME="$TMP/lecons" PLUGIN_FORGE_MARKETPLACE="$TMP/soon" PLUGIN_FORGE_INSTALLED="$TMP/installed.json"
}
