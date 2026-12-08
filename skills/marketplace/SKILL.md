---
name: marketplace
description: "Manage the marketplace soon in one pull request: state read on GitHub, add, align, remove or rename plugins, README; then Soon's exact commands for merges, archivings, uninstalls. On explicit request only: /plugin-forge:marketplace. Not for publishing a version (release) nor changing a plugin (change)."
argument-hint: "[ce qu'il faut changer au catalogue]"
disable-model-invocation: true
---

## Key rules

1. **On explicit request only**: this skill runs because Soon typed `/plugin-forge:marketplace`. Never propose it at the end of another work, never start it yourself.
2. **You never merge, never tag, never push to `main`**, never delete or archive a repository, never close or edit a pull request — Soon's or anyone's — unless the plan lists it. Soon's gestures come from `forge.sh market-commands`, in the report.
3. **The catalogue changes only in a full clone** of `soonlysoul/claude-plugins`, opened with `forge.sh market-open <copie>` after Soon's approval and closed again with `forge.sh market-close <copie>` — never in Claude Code's own copy under `~/.claude/plugins/`.
4. **State first**: `forge.sh market-status <copie>` before proposing anything.
5. **One approval**: « Approuver le plan ? » with `AskUserQuestion`, options « Non » then « Oui », none recommended; the « Oui » description names the absolute path of `<market-home>/docs/memoire/PLAN.md`, so the hook finds the plan. Only a « Oui » without a note counts; you never fill in the answer and never write the `accord` line.
6. **The disk is the authority**: `forge.sh resume <market-home>` first when a catalogue plan is under way.
7. **One branch and one pull request** group every change of the plan: parallel catalogue PRs touch neighbouring lines and conflict. An open PR that conflicts is updated after Soon merges the other, by merging `origin/main` into its branch — never by a forced push.
8. **A description comes from the plugin's `plugin.json`**: never write one by hand in `marketplace.json` — change the plugin (`/plugin-forge:change`), then `forge.sh market-sync`.
9. **Speak French with Soon.** No secret in memory. Without `AskUserQuestion`: run `forge.sh market-status`, report, change nothing.

## The tool

`forge.sh <command>` below stands for:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>
```

`<market-home>` is the folder `forge.sh market-home` prints: the catalogue's memory lives in its `docs/memoire/`, worked as a plugin's (cadrage, plan, approval, journal). `<copie>` is the full clone of the catalogue. The form of the approval is in `${CLAUDE_PLUGIN_ROOT}/docs/QUESTIONS.md`; the rules of the marketplace and of the gestures in `${CLAUDE_PLUGIN_ROOT}/docs/MODELE.md`.

## Steps

0. **The copy** — a full clone of `soonlysoul/claude-plugins`, by default `"$(forge.sh market-home)/claude-plugins"`: `gh repo clone soonlysoul/claude-plugins <copie>` when it is missing, else `git -C <copie> fetch origin`. A shallow copy is not enough: `market-status` says « non vérifié ».
1. **State** — `forge.sh market-status <copie>`: read only, exit 1 on a gap. Summarize it to Soon in French: the gaps, the PRs that conflict, the public plugins not listed, the merged branches still there.
2. **Memory** — the first time `forge.sh memory-init "$(forge.sh market-home)" catalogue soon`; once the previous plan is finished `forge.sh plan-new <market-home> catalogue`; a plan under way: `forge.sh resume <market-home>` and go where it says.
3. **Questions**, one per call, only what is open: which plugins to add, remove or redirect, and to which successor; whether to set `forceRemoveDeletedPlugins`; which open PRs Soon merges first or closes; which repositories he will archive. Record each answer: `forge.sh cadrage-set <market-home> <clé> dit "<valeur>"`.
4. **Plan** — `forge.sh plan-add <market-home> …` for each verifiable result — its test `forge.sh market-status <copie>`, red on the gap, or « aucun » for a gesture; its check `claude plugin validate <copie> --strict`: the branch from `origin/main`; the `market-*` commands; the README's prose re-read where `market-remove` printed « à relire »; the commit, the push, the pull request, `market-close`. `forge.sh plan-note <market-home> geste "<texte>"` for the push, the pull request and each PR to close.
5. **Approval** — a French summary: the state, what changes in `marketplace.json` and the README, the branch and the pull request, what stays Soon's (merges, archivings, uninstalls); then the question. `forge.sh accord <market-home>` exits 0 when it holds.
6. **Work** — each step opened with `forge.sh step <market-home> start <n>`, journaled with `forge.sh run <market-home> <n> -- …`, closed with `forge.sh step <market-home> done <n>`:

   ```
   git -C <copie> switch -c <branche> origin/main
   forge.sh market-open <copie>
   forge.sh market-add <copie> <propriétaire/dépôt>      # before a market-remove --to that names it
   forge.sh market-sync <copie>
   forge.sh market-remove <copie> <nom> [--to <successeur>] [--force-remove]
   claude plugin validate <copie> --strict
   git -C <copie> add -A && git -C <copie> commit -m "feat: …"
   git -C <copie> push -u origin <branche>
   gh pr create --repo soonlysoul/claude-plugins --base main --head <branche> --title "<titre>" --body-file <fichier>
   forge.sh market-close <copie>
   ```

   Hand edits touch only the README's prose. Commits follow Conventional Commits with a French subject, like the catalogue's history (« feat: … », « docs: … »). The pull request's body carries the plan and the report. Blocked twice the same way: `forge.sh step <market-home> block <n> "<raison>"`, then the report.
7. **Report**, in French, from the disk: the pull request; the checks with their exit codes; then the output of `forge.sh market-commands <copie> --pr <n>… [--delete-branch <branche>…] [--archive <propriétaire/dépôt>…]` — merges, branches, archivings, a machine's update, in the order Soon runs them. Nothing is merged.
