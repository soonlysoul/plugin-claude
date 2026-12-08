# Questions — how plugin-forge asks Soon

Read by the skills `new` and `change` before the first question, and again after a compaction. Soon reads French: every question, option, summary and report is in French. The French strings quoted below are used word for word. `forge.sh <command>` stands for `bash "${CLAUDE_PLUGIN_ROOT}/scripts/forge.sh" <command>`.

## What is asked

- Only what changes the result, and only what the disk does not answer. `forge.sh cadrage-pending <dir>` lists the lines of `CADRAGE.md` still « à demander »; a line already recorded is never asked again, not even after a compaction, a break or a switch to a fresh context.
- One question per call: one `AskUserQuestion` call carries one question; one message carries one open question. Then the turn ends and Soon answers.
- 5 to 10 questions in all. What the inventory or the need already answers is proposed, not asked (`proposé`). At the tenth question, offer to generate instead of asking an eleventh.
- Each answer is recorded the moment it falls, before the next question: `forge.sh cadrage-set <dir> <clé> <dit|proposé|hypothèse> "<valeur>"`. `dit`: Soon's own words. `proposé`: a value Claude proposed and Soon accepted. `hypothèse`: a value taken without Soon, to confirm in the report. A key the cadrage does not carry yet goes in with `--section <titre de section>`.
- No secret, no credential, no e-mail address in an answer written to memory: write what the answer means, not the secret.

## How it is asked

| Question | Tool | Form |
| --- | --- | --- |
| A choice between known options | `AskUserQuestion` | 2 to 4 options. The recommended one comes first, its label ends with « (Recommandé) », its description gives the reason. The tool adds the free-text option itself. |
| An open question — the need, the out-of-scope, the success criteria | a plain message | One question, no list of options, then wait. |

- Never set `answers` in an `AskUserQuestion` call: only Soon answers, and the guard refuses the call.
- A label is short; a description says what the choice changes — files, cost, risk.
- A note attached to an answer is part of the answer: record it with the value.

## Themes

Ask in this order; skip a theme the disk already answers.

1. The need, and who has it — keys `besoin`, `utilisateurs`. Open.
2. The phrases that must trigger the plugin and the near phrases that must not — keys `phrases déclencheuses`, `phrases proches à ne pas déclencher`. Open.
3. The out-of-scope — key `hors périmètre`. Open.
4. Success criteria that can be verified: a command, an exit code, an observable fact — key `critères de succès`. Open.
5. The components, proposed from the need — key `composants`. A deterministic control becomes a hook or a script; a judgment becomes a skill; a bounded task to delegate becomes an agent; an external system becomes an MCP server; `forge.sh kinds` lists every kind, when to propose it and what it costs — those the platform accepts and the model's own two, `usage-memory` and `resume`. Announce the cost of a costly or hard-to-test component in the option's description.
   - The usage memory — key `mémoire à l'usage` — is proposed from the need, not asked, whenever the need answers it. When the need shows a long job or a state to keep between sessions, propose a state the plugin keeps for its users — scope « utilisateur », on the user's machine, or « projet », in the user's project — with its resume hook and the switch rule: `forge.sh add <dir> usage-memory <nom> --scope <user|project>`, then `forge.sh add <dir> resume <nom> --skill <skill>`. For a single-gesture plugin the proposed value is « aucune » and nothing is added. Record the scope, or « aucune », under that key.
6. For each hook, one example it must catch and one it must let through — keys `hook <nom>, à attraper` and `hook <nom>, à laisser passer`, with `--section Composants`. Open.
7. The name, `plugin-<domaine>`, after `forge.sh name-check <nom> --github` says it is free — key `nom`. Offer only free names.
8. The language of the generated plugin — key `langue du plugin`: « français » or « anglais ».
9. The visibility of the repository — key `visibilité du dépôt`: « privé (Recommandé) » or « public ».
10. Paid evals — key `évals payantes`: « Non (Recommandé) » or « Oui ». On « Oui », give the estimate before anything runs — cases × runs (3 by default) × arms (2 with the no-plugin baseline), plus the judge calls — and ask for the cap in dollars; record both. Without that line, no eval is ever run.

In mode modifier the audit answers most of these: ask what must change, then only what `AUDIT.md` and the imported memory leave open — for a third-party plugin, its new name `plugin-<domaine>`.

The paid relay is not a theme, and not a line of a new cadrage: ask it only when Soon himself wants the chain of `claude -p` sessions, one fresh session per step of the plan (`forge.sh relay`). Give the estimate first — the sessions, two per step at most, × the cap per session — then record his answer in the form the command reads, key `relais payant`: `forge.sh cadrage-set <dir> "relais payant" dit "« Oui », plafond <n> $ par session" --section Contraintes`. The value starts with « Oui », and the cap it names bounds `--budget`; without that line `forge.sh relay` refuses. Ask it before the single approval: a line added to the cadrage afterwards makes the approval stale.

## « ça suffit, génère »

When Soon says « ça suffit, génère », or accepts the offer made at the tenth question, the interview stops at once: `forge.sh cadrage-assume <dir> [clé=valeur...]` gives every remaining line its recommended value, marked `[hypothèse]`. Pass as `clé=valeur` the lines it reports as having no recommended value, from what the need suggests. The hypotheses are listed in the plan and again in the report, to confirm.

## The single approval

1. Summarize in French, in the message: the cadrage (need, out-of-scope, components, name, language), the plan (the steps by title), the hypotheses and risks, the outgoing gestures (repository created and its visibility, push of a branch, pull request) and, in mode modifier, the commits that bring the plugin to the model.
2. Then one `AskUserQuestion` call, exactly:
   - question: « Approuver le plan ? » — these words, nothing added;
   - header: « Accord »;
   - options « Non » puis « Oui », in this order, none recommended:
     - label « Non », description « Je corrige le plan selon ce que tu me dis, puis je le représente. »;
     - label « Oui », description « Travail autonome jusqu'à la PR, selon `<absolute path of the plugin>/docs/memoire/PLAN.md`. » — the absolute path lets the hook find the plan from any folder;
   - `multiSelect` false; `answers` never set.
3. Only a « Oui » without a note is an approval. The `PostToolUse` hook then writes the line `- accord : « Oui » — <date> — cadrage <empreinte>` under `## Accord` of `PLAN.md`, Soon's answer word for word with its date, and says so. `forge.sh accord <dir>` exits 0 when the approval is valid.
4. « Non », a note, or a free-text answer is not an approval: fix the plan — or the cadrage — as Soon says, present it again, ask again. The interview is not done again.
5. Claude never writes the `accord` line: the guard refuses it. If Soon answered « Oui » and the line is missing, show him the output of `forge.sh accord-line <dir>` and ask him to paste it himself under `## Accord`.
6. After the approval the plan may still change: each change goes to `PLAN.md` with its reason (`forge.sh plan-note <dir> écart "<texte>"`). A change of `CADRAGE.md` makes the approval stale — the line carries the cadrage's fingerprint — and needs a new approval, asked the same way. So no line of the cadrage changes during the autonomous work unless the need itself changed.

## Without AskUserQuestion

In a subagent, or under `claude -p` without a permission host, `AskUserQuestion` is not there and nobody answers a message. Then nothing is asked: the approval on the disk decides, by the guard's rule — `forge.sh accord <dir>` exits 0 when it is valid.

- Under a valid approval the gestures the plan lists are authorized, whatever the session: a session of the relay, which cannot ask, like a session that resumes after a break, goes on with the autonomous work, commits each step, pushes the branch and opens the pull request the plan lists. It never asks, assumes or writes an approval, and the forbidden gestures stay refused.
- Without a valid approval — hypotheses mode, unchanged: take the recommended values as hypotheses (`forge.sh cadrage-assume`), write the plan, generate — and commit nothing, push nothing: no commit, no push, no repository created, no pull request. The approval stays « en attente » — or « périmé » when the cadrage changed since the « Oui » —, the guard refuses a commit once the work has begun, and the report says the approval is still to be asked.
- A subagent commits nothing in both cases: the main session reads its work again, runs the suite, marks the step done and commits.

Never treat a missing answer as a « Oui ».
