---
name: release
description: "Prepare the publication of a plugin of Soon's in pull requests — version, CHANGELOG, README, entry in the marketplace soon — and give Soon the exact commands for the merges and the tag. On explicit request only: /plugin-forge:release. Not for creating or modifying a plugin."
argument-hint: "[dossier du plugin] [version]"
disable-model-invocation: true
---

## Key rules

1. **On explicit request only**: this skill runs because Soon typed `/plugin-forge:release`. Never propose to publish at the end of another work, never start it yourself.
2. **You never merge, never tag, never create a release, never push to `main`.** Everything is prepared in pull requests; the merges and the tag are Soon's, and the report gives him the exact commands, in order.
3. **The marketplace `soon` changes only here**, only in a copy opened with `forge.sh release-open` — after Soon's approval — and closed again with `forge.sh release-close`.
4. **One approval**, as for any work: « Approuver le plan ? » with `AskUserQuestion`, options « Non » then « Oui », none recommended; only a « Oui » without a note counts; you never fill in the answer and never write the `accord` line.
5. **The disk is the authority**: `forge.sh resume <dir>` first when a publication is already under way.
6. **Replacing another plugin in the marketplace is Soon's decision**: ask, never assume.
7. **Speak French with Soon.** No secret in memory. Without `AskUserQuestion`: run the rehearsal, report, change nothing.

## The tool

`forge.sh <command>` below stands for:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>
```

The form of the approval is in `${CLAUDE_PLUGIN_ROOT}/docs/QUESTIONS.md`; the rules of versions, CHANGELOG and marketplace in `${CLAUDE_PLUGIN_ROOT}/docs/MODELE.md`.

## Steps

0. **Rehearsal, read-only** — `forge.sh release-check <dir>`: clean tree, no gap to the model, suite green, the proposed version, the state of the marketplace entry. Not ready: report what blocks and stop — `/plugin-forge:change` fixes a plugin. `forge.sh release-version <dir>` alone gives the version: the manifest's for a first publication, else the last tag raised by what the commits say; exit 1 when nothing changed since the last tag.
1. **Questions**, one per call, only what is open: the version when Soon wants another than the proposed one; whether the plugin replaces a predecessor in the marketplace (its name goes to `--replaces`). Record each answer: `forge.sh cadrage-set <dir> <clé> dit "<valeur>" --section Contraintes`.
2. **Plan** — `forge.sh plan-new <dir> publier`, then `forge.sh plan-add` for two steps and `forge.sh plan-note <dir> geste` for each push and each pull request:
   - the version: a branch `release/<version>` in the plugin's repository, `forge.sh release-prepare <dir> [version]` (version in `plugin.json`, dated CHANGELOG entry), the README's installation lines checked, one commit `chore(release): <nom> <version>`, push, pull request;
   - the marketplace: in a local clone of `soonlysoul/claude-plugins`, on a branch, `forge.sh release-open <dir> <copie>`, `forge.sh release-entry <dir> <copie>` — with `--replaces <ancien nom>` when Soon said so —, one commit, push, pull request, `forge.sh release-close <copie>`.
3. **Approval** — a French summary: version, what the CHANGELOG will say, the marketplace entry, the two pull requests; then the question. `forge.sh accord <dir>` exits 0 when it holds.
4. **Work** — each step as planned, journaled with `forge.sh run <dir> <n> -- …`, `forge.sh step <dir> done <n>`. Blocked twice the same way: `forge.sh step <dir> block <n> "<raison>"`, then the report.
5. **Report**, in French, from the disk: the two pull requests; the checks run with their exit codes; then the output of `forge.sh release-commands <dir> --pr <n> --market-pr <m>` — the merges and the tag, in the order Soon runs them. Nothing is merged, nothing is tagged.
