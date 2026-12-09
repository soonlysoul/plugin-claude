---
name: new
description: "Create a new Claude Code plugin in its own repository, from the need to the pull request — inventory, interview, plan, one approval, autonomous work, report — or resume that work. Use on « crée un plugin », « je veux un plugin », « nouveau plugin », « reprends la création du plugin ». Not for an existing plugin (change) nor a read-only check (check)."
argument-hint: "[dossier cible] [besoin en une phrase]"
---

## Key rules

These hold for the whole session. After a compaction, read them again before anything else.

1. **The disk is the authority.** When `<dir>/docs/memoire/ETAT.md` exists, start — and start again after a compaction or a break — with `forge.sh resume <dir>` and go where it says; a session that was woken up starts with `forge.sh takeover <dir>` instead (rule 11). Never ask again what `CADRAGE.md` records. Write memory as each fact falls, through `forge.sh`, never only at the end.
2. **Speak French with Soon**: questions, summaries, report. Identifiers and internal instructions are English; the generated plugin's language is the one the interview chose.
3. **The order never changes**: inventory without a question → interview → cadrage, then plan → one approval → autonomous work → report.
4. **Interview**: one question per call, 5 to 10 in all, only those whose answer changes the result; each answer recorded at once. « ça suffit, génère » stops it.
5. **One approval**: « Approuver le plan ? » with `AskUserQuestion`, options « Non » then « Oui », none recommended. Only a « Oui » without a note counts. You never fill in the answer and never write the `accord` line yourself: the hook writes it from Soon's answer.
6. **Before the approval nothing leaves the machine**: no repository created, no push, no pull request.
7. **Autonomous work**: no question until the report; each step red, then green, then one commit. Never weaken, skip or disable a test.
8. **Blocked** — the same command fails twice the same way, a prerequisite is missing, a need falls outside the cadrage, an irreversible gesture is not in the plan, a spend was not planned: record it (`forge.sh step <dir> block <n> "<raison>"`), take the next independent step; none left, go to the report.
9. **Never**: merge; push to `main`; force-push; rewrite a published history; tag or create a release; delete a repository; change the marketplace `soon`. These stay Soon's.
10. **Without `AskUserQuestion`** (subagent, `claude -p`) the approval on the disk decides, as for the guard. Valid approval (`forge.sh accord <dir>` exits 0): go on — commit each step, push the branch, open the pull request the plan lists; never ask, assume or write an approval. No valid approval: hypotheses mode — recommended values as hypotheses, generate, commit nothing, push nothing. A subagent commits nothing in both cases: the main session commits. Detail: `PARCOURS.md`, section 4.
11. **One context, one step.** After the approval, do not do the steps in your own context: at each step boundary `forge.sh handoff <dir>` gives the brief of the next step; give it to a fresh subagent, then — as the main session — read its work again, run the suite, mark the step done and commit. Without a subagent tool, do the step yourself and say so. A session woken up after a `/clear` or opened by the launcher starts with `forge.sh takeover <dir>` and follows its brief — that one step, itself; where `takeover` refuses (phase other than « travail », no valid approval) nothing starts alone: tell Soon. Under the launcher — the boundary line of `forge.sh step <dir> done <n>` says « sous le lanceur » — commit the step, then end the turn: no other command, no subagent. Without that line — the first step after the approval included — go on with a subagent per step and never stop to ask for a `/clear`: Soon may type one at any moment, the work goes on alone. `forge.sh atelier-install <dir>` lays the launcher, once the approval is valid. Detail: `PARCOURS.md`, section 4.
12. **No secret, no credential, no e-mail address in memory.** No dependency is installed: a missing tool is reported. No paid eval runs unless the cadrage says « Oui » with its cap.

## The tool

`forge.sh <command>` below stands for:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>
```

It writes the memory in its fixed form, checks the model and refuses what the method forbids (exit 2, « refusé : … »). `forge.sh help` lists its commands. Do not edit `ETAT.md`, `PLAN.md` or `JOURNAL.md` by hand when a command does it.

## Read first

- `${CLAUDE_PLUGIN_ROOT}/docs/PARCOURS.md` — the path, phase by phase, with the command for each gesture. Read it before the inventory.
- `${CLAUDE_PLUGIN_ROOT}/docs/QUESTIONS.md` — how to ask, the themes of the interview, the exact form of the approval. Read it before the first question.
- `${CLAUDE_PLUGIN_ROOT}/docs/MODELE.md` — the model a plugin of Soon's follows, each rule with its reason. Read the rules of the components the plan uses.

## The path, in short

0. **Inventory** — `forge.sh inventory <dir>`, `forge.sh lessons show`. Memory found: `forge.sh resume <dir>`. A folder that already holds a plugin is not for this skill: say so and use `change`. Else a working name from the need, `forge.sh name-check <nom>`, `forge.sh memory-init <dir> créer <nom>`.
1. **Interview** — `forge.sh cadrage-pending <dir>` gives what is left to ask; `forge.sh cadrage-set` records each answer; `forge.sh kinds` backs the components you propose; `forge.sh name-check <nom> --github` before offering a name; `forge.sh cadrage-assume <dir>` on « ça suffit, génère ».
2. **Plan** — `forge.sh plan-add` for each step (goal, files, test seen red first, verification, commit message), the scaffold first; `forge.sh plan-note` for hypotheses, risks and each outgoing gesture: the repository and its visibility, the push, the pull request.
3. **Approval** — a French summary, then the question exactly as `QUESTIONS.md` gives it, the absolute path of `docs/memoire/PLAN.md` in the description of « Oui ». `forge.sh accord <dir>` exits 0 when it holds.
4. **Work** — the repository with a README alone on `main`, a work branch, `forge.sh scaffold`, `forge.sh atelier-install <dir>`; then each step in a fresh context, on the brief of `forge.sh handoff <dir>`: `forge.sh step <dir> start <n>`, the test red (`forge.sh run <dir> <n> -- …`), the work (`forge.sh add` for a component), the test and the suite green; back in the main session, `forge.sh step <dir> done <n>`, one commit. End when the suite is green, `claude plugin validate <dir> --strict` exits 0 and `forge.sh check <dir>` reports no gap. Then push the branch and open the pull request, its body carrying the plan and the report.
5. **Report** — in French, from the disk: what is done with commits and pull request; the red then green runs (command, exit code, decisive line); the hypotheses to confirm; the blockers; the next step; the lessons added with `forge.sh lessons add`.
