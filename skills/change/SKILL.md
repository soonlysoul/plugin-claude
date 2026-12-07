---
name: change
description: "Modify an existing Claude Code plugin — Soon's, a third party's or an old-format one: audit, bring it to the model, then the change, up to the pull request; or resume that work. Use on « modifie le plugin », « ajoute un skill au plugin », « mets ce plugin au modèle », « reprends la modification du plugin ». Not for a new plugin (new), a read-only check (check) nor publishing (release)."
argument-hint: "[dossier du plugin] [ce qui doit changer]"
---

## Key rules

These hold for the whole session. After a compaction, read them again before anything else.

1. **The disk is the authority.** When `<dir>/docs/memoire/ETAT.md` exists, start — and start again after a compaction or a break — with `forge.sh resume <dir>` and go where it says. Never ask again what `CADRAGE.md` records. Write memory as each fact falls, through `forge.sh`.
2. **Speak French with Soon**: questions, summaries, report. Identifiers and internal instructions are English.
3. **Audit first.** Before any question and any change, `forge.sh audit <dir>` writes `docs/memoire/AUDIT.md`: origin, found state, gaps to the model. A memory of another format (`docs/FICHE.md`, `PROGRESS.md`, `.plugin-plugin/`) is taken in with `forge.sh import-memory <dir>`, losing nothing. Both happen before the approval.
4. **Every change includes bringing the plugin to the model.** Those commits come first and stay apart: `chore(modele): …`, one per kind of fix, never mixed with a functional commit.
5. **The order never changes**: inventory and audit without a question → interview → cadrage, then plan → one approval → autonomous work → report.
6. **Interview**: one question per call, 5 to 10 in all, only what the audit and the memory leave open; each answer recorded at once. « ça suffit, génère » stops it.
7. **One approval**: « Approuver le plan ? » with `AskUserQuestion`, options « Non » then « Oui », none recommended. Only a « Oui » without a note counts. You never fill in the answer and never write the `accord` line yourself.
8. **Before the approval** only `docs/memoire/` changes; nothing leaves the machine.
9. **Autonomous work**: no question until the report; each step red, then green, then one commit. Never weaken, skip or disable a test — the plugin's own tests included.
10. **Blocked** — the same command fails twice the same way, a prerequisite is missing, a need falls outside the cadrage, an irreversible gesture is not in the plan, a spend was not planned: `forge.sh step <dir> block <n> "<raison>"`, then the next independent step; none left, the report.
11. **Never**: merge; push to `main`; force-push; rewrite a published history; tag or create a release; delete a repository; change the marketplace `soon`; push to a third party's repository.
12. **A third party's plugin** becomes one of Soon's — `plugin-<domaine>`, repository `soonlysoul/<nom>`, author Soon — and keeps its licence and its attribution, untouched.
13. **Without `AskUserQuestion`** (subagent, `claude -p`): recommended values as hypotheses, generate, commit nothing and push nothing.
14. **No secret, no credential, no e-mail address in memory.** No dependency is installed. No paid eval runs unless the cadrage says « Oui » with its cap.

## The tool

`forge.sh <command>` below stands for:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>
```

It writes the memory in its fixed form, checks the model and refuses what the method forbids (exit 2, « refusé : … »). `forge.sh help` lists its commands.

## Read first

- `${CLAUDE_PLUGIN_ROOT}/docs/PARCOURS.md` — the path, phase by phase, with the command for each gesture. Read it before the inventory.
- `${CLAUDE_PLUGIN_ROOT}/docs/QUESTIONS.md` — how to ask, and the exact form of the approval. Read it before the first question.
- `${CLAUDE_PLUGIN_ROOT}/docs/MODELE.md` — the model; `forge.sh check <dir>` names the rule each gap breaks.

## The path, in short

0. **Inventory** — `forge.sh inventory <dir>`, `forge.sh lessons show`. Memory found and a plan under way: `forge.sh resume <dir>`. A plan already finished: `forge.sh plan-new <dir> modifier`. Then `forge.sh audit <dir>` — with `--origine "tiers — <auteur>, <source>"` when Soon said where the plugin comes from — and `forge.sh import-memory <dir>` when the inventory names a memory of another format. A folder without a plugin is not for this skill: use `new`.
1. **Interview** — what must change, then what `forge.sh cadrage-pending <dir>` still lists; `forge.sh cadrage-set` records each answer; for a third party's plugin, its new name after `forge.sh name-check <nom> --github`; `forge.sh cadrage-assume <dir>` on « ça suffit, génère ».
2. **Plan** — the first step is the model (`forge.sh plan-add`, commit `chore(modele): …`), then one step per functional change, each with its test seen red first; `forge.sh plan-note` for hypotheses, risks and each outgoing gesture.
3. **Approval** — a French summary that names the model commits, then the question exactly as `QUESTIONS.md` gives it. `forge.sh accord <dir>` exits 0 when it holds.
4. **Work** — a work branch; the memory committed; `forge.sh conform <dir> --commit` makes the mechanical fixes, one `chore(modele)` commit per kind, and lists what is left; fix that by hand, one `chore(modele)` commit each, until `forge.sh check <dir>` reports no gap. Only then the functional steps: `forge.sh step <dir> start <n>`, the test red (`forge.sh run <dir> <n> -- …`), the work (`forge.sh add` for a new component), green, `forge.sh step <dir> done <n>`, one commit. End when the suite is green, `claude plugin validate <dir> --strict` exits 0 and `forge.sh check <dir>` reports no gap. Then push the branch and open the pull request, its body carrying the plan and the report.
5. **Report** — in French, from the disk: what is done with commits and pull request; the red then green runs (command, exit code, decisive line); the hypotheses to confirm; the blockers; the next step; the lessons added with `forge.sh lessons add`.
