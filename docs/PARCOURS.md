# Parcours — the path of the modes créer and modifier

Read by the skills `new` and `change` before the inventory, and again after a compaction. `forge.sh <command>` stands for `bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>`; `forge.sh help` lists every command, and a command exits 0 when done, 1 on gaps, 2 when it refuses (« refusé : … »). `<dir>` is the plugin's folder. Everything said to Soon is in French.

The order never changes: inventory, interview, cadrage then plan, one approval, autonomous work, report. Memory is written as each fact falls, through `forge.sh`, never only at the end; after a compaction or a break the disk is the authority, and `forge.sh resume <dir>` says where to go on.

## 0. Inventory, without a question

Nothing is asked before the inventory is done, and the inventory changes nothing but `docs/memoire/`.

1. `forge.sh inventory <dir>` — the target folder and its git state, its memory, a memory of another format, the lessons, the tools found, the Claude Code version, the names taken in the marketplace `soon`, the installed plugins. A missing tool (bash, git, jq, gh, claude) is reported to Soon, never installed.
2. `forge.sh lessons show` — the lessons shared by every plugin: platform facts, traps, Soon's stable preferences. Read them before proposing anything.
3. The installed skills are the ones the session lists: a trigger phrase one of them already quotes is not proposed again.
4. If the inventory says « reprendre »: `forge.sh resume <dir>`, then go straight to the phase it names. Nothing recorded is asked again.
5. Mode créer — the target folder is the one Soon names, else a folder named after the plugin under the current one. The memory needs a name before the interview settles it: take a working name `plugin-<domaine>` from the need, check it (`forge.sh name-check <nom>`), then `forge.sh memory-init <dir> créer <nom>`. If the interview settles another name, rename the folder and the first line of each memory file before the plan is written.
6. Mode modifier — `forge.sh audit <dir>` writes `AUDIT.md` (origin, found state, gaps to the model) and lays the memory when it is missing; pass `--origine "tiers — <auteur>, <source>"` or `--origine Soon` when Soon says where the plugin comes from. When the inventory names a memory of another format, `forge.sh import-memory <dir>` takes it into `docs/memoire/` and keeps the originals byte for byte under `docs/memoire/import/`. Both run before the approval: the import changes the cadrage.
7. A plugin already managed whose plan is finished gets a new plan: `forge.sh plan-new <dir> <créer|modifier>`. The old plan is kept under `docs/memoire/plans/`; its approval does not carry over.

Then `forge.sh state <dir> phase=interview`.

## 1. Interview

The rules are in `QUESTIONS.md`, next to this file: one question per call, 5 to 10 in all, `AskUserQuestion` for a choice and a plain message for an open question, each answer recorded at once with `forge.sh cadrage-set`, « ça suffit, génère » stops it with `forge.sh cadrage-assume`.

- `forge.sh cadrage-pending <dir>` lists what is still to ask; it is the only source of the next question.
- Propose the components from the need — `forge.sh kinds` says when each kind fits and what it costs.
- Check a name before offering it: `forge.sh name-check <nom> --github`.

The interview ends when `forge.sh cadrage-pending <dir>` reports 0 line. Then `forge.sh state <dir> phase=plan`.

## 2. Cadrage, puis plan

`CADRAGE.md` is complete; write `PLAN.md` with the tool.

- One step per verifiable result: `forge.sh plan-add <dir> <titre> <but> <fichiers> <test> <vérification> <commit>`. Each step carries its goal, the files it touches, the test that proves it — seen red first —, the verification command, the commit message (Conventional Commits) and its status.
- Order — mode créer: the scaffold first, then one step per component, then the documentation and the final checks, then the delivery. Mode modifier: the commits that bring the plugin to the model first, then the functional steps, then the documentation and the final checks, then the delivery.
- `forge.sh plan-note <dir> hypothèse|risque|geste "<texte>"` lists the hypotheses (every `[hypothèse]` line of the cadrage), the risks and every outgoing gesture: repository created and its visibility, push of a branch, pull request. A gesture that is not listed is not made.
- A plugin taken from a third party becomes one of Soon's: named `plugin-<domaine>`, in a repository `soonlysoul/<nom>`, author and local marketplace Soon's; its licence and its attribution stay (`AUDIT.md`, section `## Origine` of the README).
- `forge.sh memory-check <dir>` keeps the memory in form.

Then `forge.sh state <dir> phase=accord`.

## 3. Un seul accord

As `QUESTIONS.md` says under « The single approval »: a French summary of the cadrage and the plan, then « Approuver le plan ? » with `AskUserQuestion`, options « Non » puis « Oui », none recommended, the absolute path of `docs/memoire/PLAN.md` in the description of « Oui ». Only a « Oui » without a note is an approval; the hook writes it into `PLAN.md`; Claude never answers and never writes the line.

- `forge.sh accord <dir>` exits 0 once the approval is valid. Until then nothing leaves the machine, and a commit made once the work has begun is refused.
- On « Non » or a note: fix the plan, present it again. No new interview.
- Without `AskUserQuestion`: no approval is asked and none is assumed — hypotheses mode, section 4.

Then `forge.sh state <dir> phase=travail`.

## 4. Travail autonome

No question until the report.

### Before the first step

Mode créer — the repository first, with the visibility of the cadrage and a README alone on `main`; all the work goes on a branch:

```
gh repo create soonlysoul/<nom> --private --add-readme     # --public when the cadrage says so
git -C <dir> init -b main                                  # when <dir> is not a repository yet
git -C <dir> remote add origin https://github.com/soonlysoul/<nom>.git
git -C <dir> fetch origin main
git -C <dir> switch -c <branche> --no-track origin/main    # e.g. feat/initial
forge.sh scaffold <dir> <nom> "<description>" --lang <français|anglais>
```

The scaffold keeps the memory already written and replaces GitHub's one-line README.

Mode modifier — a branch first, then the model:

```
git -C <dir> switch -c <branche>                           # e.g. chore/modele, from the default branch
git -C <dir> add docs/memoire && git -C <dir> commit -m "docs(memoire): audit, cadrage, plan et accord"
forge.sh conform <dir> --commit                            # one commit « chore(modele): … » per kind of fix
forge.sh check <dir>                                       # what is left to fix by hand
```

`conform --commit` wants a valid approval and a clean tree: the memory is committed first.

Fix by hand what `conform` lists, each in its own `chore(modele): …` commit, until `forge.sh check <dir>` reports no gap. Only then come the functional commits: a commit never mixes the two. A plugin taken from a third party, or one without a repository under `soonlysoul/`, gets its repository as in mode créer (a gesture of the plan); keep the third party's remote under another name and never push to it, then attach the history to the new `main`:

```
git -C <dir> remote rename origin upstream
git -C <dir> remote add origin https://github.com/soonlysoul/<nom>.git
git -C <dir> fetch origin main
git -C <dir> merge --allow-unrelated-histories -X ours -m "chore: rattache l'historique d'origine à soonlysoul/<nom>" origin/main
```

### Each step: red, green, one commit

```
forge.sh step <dir> start <n>
forge.sh run <dir> <n> -- bash tests/<test de l'étape>     # red first: the test fails before the work
# … the work …
forge.sh run <dir> <n> -- bash tests/<test de l'étape>     # green
forge.sh run <dir> <n> -- bash tests/run-all.sh            # the whole suite
forge.sh step <dir> done <n>                               # refused without a red-then-green pair in the journal
git -C <dir> add -A && git -C <dir> commit -m "<message de l'étape>"
```

- A component is added test first: `forge.sh add <dir> <sorte> <nom> [options] --step <n>` writes the test, sees it red, writes the component, and journals both runs. A hook's skeleton lets everything through: its test stays red on the example to catch until the logic is written in `hooks/scripts/<nom>.sh`.
- `forge.sh run` journals the command, its exit code and its decisive line; a fact that is not a command goes in with `forge.sh journal`; a choice with `forge.sh decide`. A change to the plan is noted: `forge.sh plan-note <dir> écart "<texte>"`.
- Ne contourne jamais un test: never weaken, skip or disable a test to get green. A test that is wrong is fixed in its own step, the reason noted.
- Independent steps — files that do not overlap — may go to subagents. A subagent cannot ask: it works on hypotheses, journals its red and green runs with `forge.sh run`, notes its hypotheses with `forge.sh plan-note`, and commits nothing. The main session reads its work again, runs the suite, marks the step done and commits.
- Paid evals run only if the cadrage line « évals payantes » says « Oui » with its cap, as `claude plugin eval` with `--max-cost-usd <plafond>`. Otherwise the cases are written, checked for free by the suite, and never run.

### Blocked

A step is blocked when: the same command échoue deux fois de la même façon (fails twice the same way); a prerequisite is missing; a need falls outside the cadrage; an irreversible gesture is not in the plan; a spend was not planned.

`forge.sh step <dir> block <n> "<raison>"` records it in `ETAT.md`. Go on with the next step that does not depend on it. When none is left, stop and go to the report. Never try a third time, never work around.

### Never

Merging; pushing to `main`; a forced push; rewriting a published history; a tag or a release; deleting a repository; changing the marketplace `soon` outside the mode publier. These stay Soon's, and the guard refuses them. No secret, no credential, no e-mail address goes into the memory.

### End conditions

```
bash tests/run-all.sh                    # in <dir>: the suite is green
claude plugin validate <dir> --strict    # exit 0
forge.sh check <dir>                     # no gap
forge.sh triggers <dir>                  # every skill's phrases hold
forge.sh cost <dir> --alert              # the always-on cost, an alert above 1,000 tokens
forge.sh memory-check <dir>              # the memory is in form
```

### Delivery

With a valid approval only. The memory written since the last step goes in first, so the branch carries the state the report is made from:

```
forge.sh state <dir> phase=bilan
git -C <dir> add docs/memoire && git -C <dir> commit -m "docs(memoire): état au bilan"
git -C <dir> push -u origin <branche>
gh pr create --repo soonlysoul/<nom> --base main --head <branche> --title "<titre>" --body-file <fichier>
```

The body of the pull request carries the plan (the steps and their status) and the report. Nothing is merged: the merge is Soon's.

### Hypotheses mode

Without `AskUserQuestion` — a subagent, `claude -p` — or without a valid approval: the recommended values are hypotheses, the plugin is generated in its folder, and nothing is committed, nothing is pushed, no repository is created. The phases are set as usual — `forge.sh state <dir> phase=travail`, then `phase=bilan` — and the guard refuses a commit from the work phase on. The report lists the hypotheses and says the approval is still to be asked.

## 5. Bilan

The report, in French, from what is on the disk — `forge.sh resume <dir>`, `PLAN.md`, `JOURNAL.md`, `git log` — not from memory of the session:

1. What is done: the steps, their commits, the pull request.
2. The red then green runs: for each step the command, its exit code, its decisive line, as the journal has them.
3. The hypotheses taken, to confirm.
4. The blockers, each with its reason.
5. The next step — what is Soon's: the review and the merge of the pull request, then `/plugin-forge:release` if the plugin is to be published.
6. The lessons added: `forge.sh lessons add <fait|piège|préférence|contre-modèle> "<texte>"` for each platform fact verified, trap met or stable preference Soon stated. A lesson that contradicts the model is added as `contre-modèle` and proposed in the report as a change to plugin-forge; it is never applied directly.

Lessons are added before the delivery's memory commit when they change `docs/memoire/`; `LECONS.md` itself lives outside the repository. The phase stays « bilan » until Soon has merged; a later session sets `forge.sh state <dir> phase=terminé`.
