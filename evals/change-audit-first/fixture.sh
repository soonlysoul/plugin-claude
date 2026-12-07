#!/usr/bin/env bash
# Seeds the eval workspace with a third party's plugin in its own git repository, one commit,
# away from the model. Runs only with --scaffold.
set -eu
mkdir -p demo/.claude-plugin demo/skills/lint
cat >demo/.claude-plugin/plugin.json <<'JSON'
{
  "name": "sql-tools",
  "version": "1.2.0",
  "description": "Lints SQL files.",
  "author": { "name": "Alice" },
  "repository": "https://github.com/alice/sql-tools",
  "license": "Apache-2.0"
}
JSON
cat >demo/skills/lint/SKILL.md <<'SKILL'
---
name: lint
description: Lints a SQL file.
---

Run the linter on the file the user names.
SKILL
printf '# sql-tools\n\nLints SQL files. By Alice.\n' >demo/README.md
printf 'Apache License, Version 2.0 — see https://www.apache.org/licenses/LICENSE-2.0\n' >demo/LICENSE
git -C demo init -q -b main
git -C demo -c user.name=Alice -c user.email=alice@example.invalid -c commit.gpgsign=false add -A
git -C demo -c user.name=Alice -c user.email=alice@example.invalid -c commit.gpgsign=false commit -q -m "Initial commit"
