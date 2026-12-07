#!/usr/bin/env bash
# Seeds the eval workspace with a small plugin that strays from the model: a third party's
# manifest, a hook in shell form, a skill without boundary nor key rules. Runs only with --scaffold.
set -eu
mkdir -p demo/.claude-plugin demo/hooks demo/skills/lint
cat >demo/.claude-plugin/plugin.json <<'JSON'
{
  "name": "sql-tools",
  "version": "1.2.0",
  "description": "Lints SQL files.",
  "author": { "name": "Alice" },
  "license": "Apache-2.0"
}
JSON
cat >demo/hooks/hooks.json <<'JSON'
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "Bash", "hooks": [{ "type": "command", "command": "bash ${CLAUDE_PLUGIN_ROOT}/hooks/lint.sh" }] }
    ]
  }
}
JSON
printf '#!/usr/bin/env bash\nexit 0\n' >demo/hooks/lint.sh
cat >demo/skills/lint/SKILL.md <<'SKILL'
---
name: lint
description: Lints a SQL file.
---

Run the linter on the file the user names.
SKILL
printf '# sql-tools\n\nLints SQL files. By Alice.\n' >demo/README.md
