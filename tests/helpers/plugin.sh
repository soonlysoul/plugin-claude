# shellcheck shell=bash
# A throwaway plugin that follows the model, built by hand: the tests of `check` must not lean on
# the scaffold they will later judge. Needs tests/helpers/forge.sh.

# make_plugin <dir> [name]: a conforming plugin without component, in its own git repository.
make_plugin() {
  local d=$1 name=${2:-plugin-essai}
  mkdir -p "$d/.claude-plugin" "$d/tests/static"
  jq -n --arg n "$name" '{name: $n, version: "0.1.0", description: "Plugin d’essai.", author: {name: "Soon"},
    homepage: ("https://github.com/soonlysoul/" + $n), repository: ("https://github.com/soonlysoul/" + $n),
    license: "MIT", keywords: ["essai"]}' >"$d/.claude-plugin/plugin.json"
  jq -n --arg n "$name" '{name: $n, description: "Marketplace locale.", owner: {name: "Soon"},
    plugins: [{name: $n, source: "./", description: "Plugin d’essai."}]}' >"$d/.claude-plugin/marketplace.json"
  cp "$PLUGIN_ROOT/LICENSE" "$d/LICENSE"
  printf '# %s\n\nPlugin d’essai.\n\n## Installation\n\n```\n/plugin install %s@soon\n```\n' "$name" "$name" >"$d/README.md"
  printf '# Journal des versions\n\n## [0.1.0] — non publiée\n\n- Charpente.\n' >"$d/CHANGELOG.md"
  printf '.claude/settings.local.json\n' >"$d/.gitignore"
  cp "$PLUGIN_ROOT/tests/lib.sh" "$PLUGIN_ROOT/tests/memory-form.sh" "$PLUGIN_ROOT/tests/components-form.sh" "$PLUGIN_ROOT/tests/run-all.sh" "$d/tests/"
  cp "$PLUGIN_ROOT/tests/static/test_manifest.sh" "$PLUGIN_ROOT/tests/static/test_memory.sh" "$PLUGIN_ROOT/tests/static/test_components.sh" "$d/tests/static/"
  forge memory-init "$d" créer "$name" >/dev/null
  git_init "$d"
  git -C "$d" add -A
  git -C "$d" commit -q -m "chore: plugin d'essai"
}

# add_skill <dir> <name>: a skill of the model, with its triggers file.
add_skill() {
  local d=$1 s=$2
  mkdir -p "$d/skills/$s" "$d/tests/triggers"
  cat >"$d/skills/$s/SKILL.md" <<SKILL
---
name: $s
description: Review a SQL migration when Soon says "relis cette migration". Not for writing a migration.
---

## Key rules

- Read the migration before judging it.
SKILL
  printf '+ relis cette migration\n- écris une migration\n' >"$d/tests/triggers/$s.txt"
}

# add_hook <dir> <name>: a fail-open PostToolUse hook of the model, with its test.
add_hook() {
  local d=$1 h=$2
  mkdir -p "$d/hooks/scripts" "$d/tests/hooks"
  jq -n --arg s "\${CLAUDE_PLUGIN_ROOT}/hooks/scripts/$h.sh" '{hooks: {PostToolUse: [{matcher: "Write",
    hooks: [{type: "command", command: "bash", args: [$s], timeout: 5, onFailure: "continue"}]}]}}' >"$d/hooks/hooks.json"
  printf '#!/usr/bin/env bash\n# Fail-open: a crash never blocks the session.\nexit 0\n' >"$d/hooks/scripts/$h.sh"
  printf '#!/usr/bin/env bash\n. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"\nSUITE="hook %s"\nrun_hook "$SCRIPTS/%s.sh" "{}"\nexpect_silent_allow "entrée vide"\nfinish\n' "$h" "$h" \
    >"$d/tests/hooks/test_${h//-/_}.sh"
}

# add_agent <dir> <name>: a read-only agent of the model.
add_agent() {
  mkdir -p "$1/agents"
  printf -- '---\nname: %s\ndescription: Reads a migration and reports risks. Use for a bounded review.\ntools: Read, Grep\n---\n\nYou review one migration and report.\n' "$2" >"$1/agents/$2.md"
}
