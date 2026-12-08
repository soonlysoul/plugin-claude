# shellcheck shell=bash
# A third-party plugin that works on the platform and breaks the model, and a memory in the
# format plugin-plugin kept. Built by hand, never copied from a real plugin.

# make_foreign <dir>: « sql-tools » by Alice, Apache-2.0, in a git repository with one commit.
make_foreign() {
  local d=$1
  mkdir -p "$d/.claude-plugin" "$d/skills/review" "$d/commands" "$d/agents" "$d/hooks" "$d/scripts" "$d/build"
  jq -n '{name: "sql-tools", version: "1.2.0", description: "Review SQL migrations.",
    author: {name: "Alice", email: "alice@example.org"}, license: "Apache-2.0",
    repository: "https://github.com/alice/sql-tools"}' >"$d/.claude-plugin/plugin.json"
  printf 'Apache License\nVersion 2.0, January 2004\n\nCopyright 2025 Alice\n' >"$d/LICENSE"
  printf '# sql-tools\n\nReview SQL migrations before they run.\n' >"$d/README.md"
  cat >"$d/skills/review/SKILL.md" <<'SKILL'
---
name: sql-review
description: Review a SQL migration when asked "review this migration".
---

# Review

Read the migration, then list what it drops.
SKILL
  printf -- '---\ndescription: Lint the SQL files of the project.\n---\n\nRun the linter.\n' >"$d/commands/lint.md"
  printf -- '---\nname: reader\ndescription: Reads a migration and reports risks.\npermissionMode: acceptEdits\n---\n\nRead one migration and report.\n' >"$d/agents/reader.md"
  cat >"$d/hooks/hooks.json" <<'HOOKS'
{"hooks": {"PostToolUse": [{"matcher": "Write", "hooks": [{"type": "command", "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/check.sh\""}]}]}}
HOOKS
  printf '#!/bin/bash\n# Warns about a DROP TABLE in a written migration.\nexit 0\n' >"$d/hooks/check.sh"
  printf '#!/bin/bash\necho ok\n' >"$d/scripts/lint.sh"
  printf 'copie de travail\n' >"$d/build/notes.txt"
  git_init "$d"
  git -C "$d" add -A
  git -C "$d" commit -q -m "initial import"
}

# add_pp_memory <dir>: the memory of plugin-plugin's format — a fiche, a progress log, approvals
# and delegated decisions.
add_pp_memory() {
  local d=$1 i
  mkdir -p "$d/docs" "$d/.plugin-plugin"
  cat >"$d/docs/FICHE.md" <<'FICHE'
# Fiche

**Statut : APPROUVÉ**

## Plugin

- besoin : [dit] relire les migrations SQL avant qu'elles tournent
- pour qui : [dit] Soon
- hors périmètre : [ajouté] écrire les migrations
- critères de succès : [dit] un DROP TABLE est signalé
- nom : [dit] plugin-sql
- langue des identifiants : [hypothèse] anglais
- évaluations payantes : …

## Composants

### 1. skill review

- phrases : [dit] « relis cette migration »

## Commits prévus

- 0. charpente : `feat: charpente du plugin`

## Suivi

- blocages : aucun
FICHE
  {
    printf '# PROGRESS — plugin-sql\n\n## État courant\n\nPhase 2 en cours.\n\n'
    for i in 1 2; do printf '## Phase %s — Étape %s — terminée\n\n- commande : bash tests/run-all.sh → 0\n\n' "$i" "$i"; done
  } >"$d/PROGRESS.md"
  printf '2026-10-20\tdocs/FICHE.md\t74e35dbb808864460248ccbbcf9f48a55ebb54a55de58e6f73665644e434e122\tJe valide\n' >"$d/.plugin-plugin/approvals.log"
  printf '# Décisions déléguées\n\n- 2026-10-23 — Quel moteur SQL viser ? → PostgreSQL seul. Raison : le seul que Soon utilise. Décision déléguée, révisable.\n- 2026-10-24 — Faut-il un agent ? → Non.. Raison : un skill suffit.. Décision déléguée, révisable.\n' >"$d/.plugin-plugin/decisions.md"
  printf 'reprendre à la phase 2\n' >"$d/.plugin-plugin/checkpoint.md"
}
