---
name: reaudit
description: "Re-check the platform facts behind Soon's plugin model after a Claude Code update: rerun each probe, compare the component kinds, list the facts to verify again. On explicit request only: /plugin-forge:reaudit. Not for checking a plugin (check)."
argument-hint: "(aucun argument)"
disable-model-invocation: true
---

## Key rules

1. **On explicit request only**: this skill runs because Soon typed `/plugin-forge:reaudit`.
2. **A fact holds only if today's documentation and `claude plugin validate --strict` both confirm it.** Never confirm a fact from memory.
3. **You never edit the model on your own**: `docs/MODELE.md` and the statement of a fact change only through a change of plugin-forge that Soon approves (`/plugin-forge:change`). Here you probe, date what was verified, and report.
4. **Speak French with Soon.** No paid eval, nothing installed, no commit, no push.

## The tool

`forge.sh <command>` below stands for:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>
```

The facts are in `${CLAUDE_PLUGIN_ROOT}/scripts/facts/facts.json`; the rules they back in `${CLAUDE_PLUGIN_ROOT}/docs/MODELE.md`, each naming its facts under « Source ».

## Steps

1. `forge.sh reaudit` — reruns each probe with the installed `claude`, compares the component kinds the platform accepts with the ones the tool knows, lists the facts to verify again: stale, never probed, or contradicted. Note the Claude Code version it prints.
2. For each fact listed, `forge.sh facts show <id>`, then read today's official documentation for it. A fact the documentation still states and no probe contradicts is confirmed.
3. `forge.sh facts confirm <id>...` dates the facts read again in the documentation; `forge.sh reaudit --stamp` dates the ones whose probe passed. `forge.sh facts check` keeps the base in form. These write only when the plugin runs from a clone: an installed copy is replaced at the next update, so say which it was.
4. A fact that no longer holds, or a new component kind: do not rewrite it. Record it as a lesson — `forge.sh lessons add fait "<texte>" --version <version de Claude Code> --source "<page ou sonde>"`, or `contre-modèle` with `--règle <M…>` when a rule of the model falls with it.

## Report

In French: the Claude Code version; the facts confirmed, by probe or by documentation; the facts that changed, each with the rule of the model it backs and what the rule should become; the new component kinds; the lessons added. End with the next step: the changes to the model go through `/plugin-forge:change` on plugin-forge, approved by Soon.
