---
name: check
description: "List, read-only, the gaps between a Claude Code plugin and Soon's model: manifests, root files, hooks, components, memory, triggers, context cost, strict validation. Use on « vérifie le plugin », « ce plugin suit-il le modèle », « quels écarts au modèle ». Not for fixing a plugin (change) nor creating one (new)."
argument-hint: "[dossier du plugin]"
---

## Key rules

1. **Read-only.** Change nothing: no file of the plugin, no memory, no commit, no fix — not even an obvious one. Every command below only reads.
2. **Speak French with Soon.** The report is in French.
3. **Report what the commands print**, with each command and its exit code; do not guess a gap the tool does not show, and do not hide one.
4. **Fixing is another skill**: end by naming `/plugin-forge:change` for the gaps, never start it yourself.

## The tool

`forge.sh <command>` below stands for:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>
```

## Steps

`<dir>` is the folder Soon names, else the current one. Run each command; a failing one does not stop the others.

1. `forge.sh check <dir>` — the gaps to the model, one per line, `[catégorie] détail`; exit 0 without a gap, 1 with gaps, 2 when `<dir>` holds no plugin.
2. `claude plugin validate <dir> --strict` — the platform's own validation; exit 0 when it passes. When `claude` is not found, say the validation could not run.
3. `forge.sh triggers <dir>` — for each skill, the expected phrases are quoted by its description, the near phrases are not, no other skill quotes them. It rules defects out; it does not prove a skill fires.
4. `forge.sh cost <dir> --alert` — the always-on context cost, with an alert above 1,000 tokens.
5. `forge.sh memory-check <dir>` — only when `<dir>/docs/memoire/` exists: the form of each memory file.
6. `bash tests/run-all.sh`, run from `<dir>` — only when the plugin carries that suite: it works in temporary folders.

## Report

In French, short:

- one line: the plugin, its version, how many gaps;
- the gaps grouped by category, each with the rule it breaks — the rules M1 to M27 are in `${CLAUDE_PLUGIN_ROOT}/docs/MODELE.md`, read the ones concerned to give the reason;
- the commands run, each with its exit code and its decisive line;
- what could not be checked, and why;
- the next step: `/plugin-forge:change <dir>` brings the plugin to the model; nothing was changed here.
