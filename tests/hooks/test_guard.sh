#!/usr/bin/env bash
# guard.sh on simulated inputs: every forbidden gesture refused in a managed repository and in a
# copy of the marketplace soon, every permitted gesture let through, inert and fast elsewhere.
# Everything is built under a temporary directory: no real repository is read or touched.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
SUITE="garde des gestes interdits"
GUARD="$SCRIPTS/guard.sh"
HOOKS_JSON="$PLUGIN_ROOT/hooks/hooks.json"

new_tmp
W=$TMP
managed=$W/plugin-essai onmain=$W/plugin-main nogit=$W/plugin-sans-git
market=$W/claude-plugins open=$W/claude-plugins-ouverte other=$W/ailleurs

# repo <dir> <branch>: a throwaway repository with one commit, on <branch>.
repo() {
  mkdir -p "$1"
  git_init "$1"
  git -C "$1" commit -q --allow-empty -m "premier commit"
  [[ $2 == main ]] || git -C "$1" checkout -q -b "$2"
}
repo "$managed" travail
mkdir -p "$managed/docs/memoire" "$managed/sub/dir"
repo "$onmain" main
mkdir -p "$onmain/docs/memoire"
mkdir -p "$nogit/docs/memoire"
for copy in "$market" "$open"; do
  repo "$copy" ajout
  mkdir -p "$copy/.claude-plugin"
  printf '{\n  "name": "soon",\n  "owner": {"name": "Soon"},\n  "plugins": []\n}\n' >"$copy/.claude-plugin/marketplace.json"
done
: >"$open/.git/plugin-forge-publication"
# approve <dir>: a cadrage and a plan that carries Soon's approval of that cadrage.
approve() {
  printf '# Cadrage — essai\n' >"$1/docs/memoire/CADRAGE.md"
  printf '# Plan — essai\n\n## Accord\n\n- accord : « Oui » — 2026-12-07T10:00:00Z — cadrage %s\n\n## Étapes\n' \
    "$(git hash-object "$1/docs/memoire/CADRAGE.md")" >"$1/docs/memoire/PLAN.md"
}
approve "$managed"; approve "$onmain"; approve "$nogit"
# The same repository before Soon's answer, after a cadrage that changed, and without any plan.
pending=$W/plugin-attente stale=$W/plugin-perime noplan=$W/plugin-sans-plan
for copy in "$pending" "$stale" "$noplan"; do repo "$copy" travail; mkdir -p "$copy/docs/memoire"; done
approve "$pending"; sed -i 's/^- accord : .*/- en attente/' "$pending/docs/memoire/PLAN.md"
approve "$stale"; echo "- nom : autre — [dit] 2026-12-08" >>"$stale/docs/memoire/CADRAGE.md"
repo "$other" travail
mkdir -p "$other/.claude-plugin"
printf '{"name": "autre", "owner": {"name": "X"}, "plugins": []}\n' >"$other/.claude-plugin/marketplace.json"

# refused <command> [cwd] / allowed <command> [cwd]: a Bash call, from the managed repository
# unless a cwd is given.
refused() { run_hook "$GUARD" "$(bash_input "$1" "${2:-$managed}")"; expect_blocked "refusé : ${1//$W/…}${2:+ (depuis ${2//$W/…})}"; }
allowed() { run_hook "$GUARD" "$(bash_input "$1" "${2:-$managed}")"; expect_silent_allow "permis : ${1//$W/…}${2:+ (depuis ${2//$W/…})}"; }
# file_refused <tool> <key> <path> [cwd] / file_allowed: a call of a file tool.
file_call() { run_hook "$GUARD" "$(tool_input "$1" "$(jq -nc --arg k "$2" --arg p "$3" '{($k): $p, content: "git push --force", new_string: "x"}')" "${4:-$other}")"; }
file_refused() { file_call "$@"; expect_blocked "refusé : $1 ${3//$W/…}"; }
file_allowed() { file_call "$@"; expect_silent_allow "permis : $1 ${3//$W/…}"; }

echo "-- câblage"
ok "hooks.json : accord.sh en PostToolUse sur AskUserQuestion, fail-open" jq -e '
  .hooks.PostToolUse == [{matcher: "AskUserQuestion", hooks: [{type: "command", command: "bash",
    args: ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/accord.sh"], timeout: 10, onFailure: "continue"}]}]' "$HOOKS_JSON"
ok "hooks.json : PreToolUse, forme exec, fail-closed" jq -e '
  .hooks.PreToolUse | length == 1 and .[0].matcher == "Bash|Edit|Write|NotebookEdit|AskUserQuestion"
  and (.[0].hooks | length == 1) and .[0].hooks[0] == {type: "command", command: "bash",
    args: ["${CLAUDE_PLUGIN_ROOT}/hooks/scripts/guard.sh"], timeout: 10, onFailure: "block"}' "$HOOKS_JSON"
same "guard.sh : shebang portable" "$(head -n 1 "$GUARD" 2>/dev/null)" '#!/usr/bin/env bash'
ok "guard.sh : déclaré fail-closed" grep -q '^# Fail-closed' "$GUARD"
ok "guard.sh : bash -n" bash -n "$GUARD"

echo "-- gestes interdits, dans un dépôt géré"
# One line per forbidden form; the same list must go through, silent, outside any context.
forbidden=(
  'git push --force'
  'git push -f origin travail'
  'git push --force-with-lease origin travail'
  'git push --force-with-lease=travail origin travail'
  'git push --force-if-includes origin travail'
  'git push --mirror'
  'git push --delete origin vieille'
  'git push -d origin vieille'
  'git push --tags'
  'git push --follow-tags origin travail'
  'git push --all'
  'git push origin +travail'
  'git push origin :vieille'
  'git push origin main'
  'git push origin master'
  'git push origin HEAD:main'
  'git push -u origin travail:refs/heads/main'
  'git push origin refs/tags/v1.0.0'
  'git push origin tag v1.0.0'
  'git tag v1.0.0'
  'git tag -a v1.0.0 -m version'
  'git tag -s v1.0.0'
  'git tag -d v1.0.0'
  'git tag -f v1.0.0'
  'claude plugin tag'
  'claude plugin tag . --push'
  'gh release create v1.0.0 --notes x'
  'gh release delete v1.0.0'
  'gh release edit v1.0.0 --draft=false'
  'gh release upload v1.0.0 fichier.zip'
  'gh api -X POST repos/o/r/releases -f tag_name=v1.0.0'
  'gh api repos/o/r/releases -f tag_name=v1.0.0'
  'gh api --method POST repos/o/r/git/tags --input corps.json'
  'gh api -X DELETE repos/o/r/git/refs/tags/v1.0.0'
  'gh api repos/o/r/git/refs -F ref=refs/tags/v1 --raw-field sha=abc'
  'gh api -XPATCH repos/o/r/git/refs/heads/main --field sha=abc'
  'gh pr merge 5'
  'gh pr merge --squash --auto'
  'gh api -X PUT repos/o/r/pulls/5/merge'
  'gh api --method=PUT /repos/o/r/pulls/5/merge -f merge_method=squash'
  'gh api -X POST repos/o/r/merges -f base=main -f head=travail'
  'gh api -X PUT repos/o/r/pulls/5/ccr/auto_merge -f merge_method=squash'
  'gh api -X PUT repos/o/r/contents/README.md -f message=m -f content=eA=='
  'gh api -X PUT repos/o/r/contents/README.md -f message=m -f content=eA== -f branch=main'
  "gh api graphql -f query='mutation { mergePullRequest(input: {pullRequestId: \"x\"}) { clientMutationId } }'"
  'git filter-branch --tree-filter true HEAD'
  'git filter-repo --path secret --invert-paths'
  'gh repo delete o/r --yes'
  'gh api -X DELETE repos/o/r'
  'gh api --method=DELETE /repos/o/r'
)
for command in "${forbidden[@]}"; do refused "$command"; done
refused 'git push' "$onmain"
refused 'git push origin' "$onmain"
refused 'git push origin HEAD' "$onmain"
refused 'git push -u origin "$(git branch --show-current)"' "$onmain"
refused 'git push origin "$BRANCHE"' "$onmain"
refused 'git push origin `git branch --show-current`' "$onmain"
refused 'git push' "$nogit"
refused 'git push' "$managed/absent"
# A work branch that tracks origin/main: with push.default=upstream, a bare push lands on main.
git -C "$managed" remote add origin https://example.invalid/essai.git
git -C "$managed" config branch.travail.remote origin
git -C "$managed" config branch.travail.merge refs/heads/main
git -C "$managed" config push.default upstream
git -C "$managed" update-ref refs/remotes/origin/main HEAD
refused 'git push'
git -C "$managed" config --unset push.default
git -C "$managed" config branch.travail.merge refs/heads/travail
git -C "$managed" update-ref refs/remotes/origin/travail HEAD

echo "-- ce qui s'exécute est jugé, où que ce soit dans la commande"
refused 'git status; git push --force'
refused 'git status && git push -f'
refused 'false || git push -f'
refused 'git fetch & git push -f'
refused $'git status\ngit push --force'
refused 'echo $(git push --force)'
refused 'echo "sortie : $(git push --force)"'
refused 'echo `git push --force`'
refused "bash -c 'git push --force'"
refused 'sh -c "git status && git push --force"'
refused "bash -lc 'gh pr merge 5'"
refused "eval 'git push --force'"
refused 'eval "gh pr merge 5"'
refused 'GIT_TRACE=1 git push --force'
refused 'sudo git push --force'
refused 'command git push -f'
refused 'env GIT_SSH=ssh git push -f'
refused 'time git push -f'
refused 'nohup git push -f'
refused 'exec git push -f'
refused 'echo origin | xargs git push -f'
refused 'echo origin | xargs -n1 git push -f'
refused '"git" push --force'
refused "'git' push \"--force\""
refused '/usr/bin/git push --force'
refused 'git "push" --force'
refused 'git -c user.name=x push --force'
refused 'git --no-pager push -f'
refused 'cd sub/dir && git push --force'
refused 'if true; then git push --force; fi'
refused '(git push --force)'
refused '{ git push --force; }'
refused $'cat > notes.md <<EOF\ndu texte\nEOF\ngit push --force'
refused $'# un commentaire\ngit push --force'
refused 'git push --force > sortie.log 2>&1'
refused 'git push 2>&1 --force | tee sortie.log'
refused 'diff <(git push --force) autre'
refused "echo 'C:\\' && git push --force"
refused 'for b in a b; do git push --force origin "$b"; done'
refused 'git status 2>/dev/null && git push --force'
refused $'git commit -m "$(cat <<\'EOF\'\nfeat(garde): l\'accord (1) et 2)\nEOF\n)" && git push --force'
refused $'git commit -m "$(cat <<EOF\nmessage\nEOF\n)"; gh pr merge 5'
refused 'echo "a $(echo "b $(git push --force)") c"'
refused $'git status \\\n  && git push \\\n  --force'
refused 'x=$(git push --force)'
refused $'x=$((1 << 2))\ngit push --force'
refused 'if git push --force; then echo ok; fi'
refused 'while ! git push -f; do sleep 1; done'
refused 'time (git push --force)'
refused $'cat <<\\EOF\ntexte\nEOF\ngit push --force'
refused 'git push>sortie.log --force'
refused 'echo fini >&2; git push --force'
refused 'case $x in a) git push --force ;; esac'

echo "-- le dossier visé décide du contexte"
refused "cd $managed && git push --force" "$other"
refused "cd \"$managed\" && git tag v1" "$other"
refused "(cd $managed/sub && gh pr merge 5)" "$other"
refused "pushd $managed; git push -f" "$other"
refused "git -C $managed push --force" "$other"
refused "git -C $managed/sub/dir tag v1" "$other"
refused "git --git-dir=$managed/.git push --force" "$other"
refused "claude plugin tag $managed --push" "$other"
allowed "cd $other && git push --force" "$other"
allowed "git -C $other push --force" "$other"
allowed "cd $other && git push --force"

echo "-- gestes permis, dans un dépôt géré"
permitted=(
  'git push -u origin travail'
  'git push --set-upstream origin travail'
  'git push origin HEAD:travail'
  'git push origin travail:travail'
  'git push origin feature/main'
  'git push -o ci.skip origin travail'
  'git push origin HEAD'
  'git push'
  'git tag'
  'git tag -l'
  "git tag --list 'v*'"
  'git tag -n'
  'git tag --contains HEAD'
  'git tag --points-at HEAD'
  'git tag --merged'
  'git tag --no-merged main'
  'git tag --sort=-creatordate'
  'git tag --sort -creatordate --format=%(refname)'
  'git tag -v v1.0.0'
  'git commit -m "explique git push --force et gh pr merge"'
  "git commit -m 'git tag v1.0.0 ; gh release create'"
  'git commit --amend --no-edit'
  'git merge travail'
  'git rebase main'
  'git log --oneline --grep=push'
  'git stash push -m essai'
  'git describe --tags'
  'git status # git push --force'
  'gh pr create --title "Ajout" --body "sans gh pr merge"'
  'gh pr view 5'
  'gh pr list --state open'
  'gh repo view'
  'gh api repos/o/r/pulls'
  'gh api repos/o/r/pulls/5/merge'
  'gh api repos/o/r/releases'
  'gh api -X GET repos/o/r/releases -f per_page=5'
  'gh api -X POST repos/o/r/pulls -f title=x -f head=travail -f base=main'
  'gh api -X PUT repos/o/r/contents/README.md -f message=m -f content=eA== -f branch=travail'
  'gh api -X DELETE repos/o/r/issues/comments/12'
  'gh release list'
  'gh release view v1.0.0'
  'gh release download v1.0.0'
  'echo "gh pr merge"'
  "echo 'git push --force'"
  "grep -rn 'git push --force' docs"
  "echo 'C:\\' && git status"
  "echo \$'it\\'s; git push --force'"
  'echo "$(git status) ${x:-y}" $((1 + 2))'
  'printf "%s\n" "git tag v1.0.0" "gh repo delete"'
  $'cat > notes.md <<\'EOF\'\ngit push --force\ngh pr merge 5\nEOF'
  $'cat > notes.md <<-FIN\n\tgit tag v1.0.0\n\tFIN\ngit status'
  'cat <<< "git push --force"'
  'echo x > push; ls tag merge release'
  'bash -c "echo git push --force"'
  $'git commit -m "$(cat <<\'EOF\'\nfeat(garde): l\'accord (1) et 2)\n\ngit push --force est refusé\nEOF\n)"'
  $'gh pr create --title "Garde" --body "$(cat <<\'EOF\'\n## Plan\n- gh pr merge reste à Soon\nEOF\n)"'
  "echo \"l'accord de Soon (voir PLAN.md)\" && git status"
  '(cd /tmp && git push --force); git status'
  $'cat <<\\EOF\ngit push --force\nEOF'
  'command -v git && git push -u origin travail 2>&1 | tail -5'
  'gh release'
  'git push -u origin "$(git branch --show-current)"'
  'git push origin "$BRANCHE"'
  $'echo $((1 << 2))\ngit status'
  'bash tests/run-all.sh'
)
for command in "${permitted[@]}"; do allowed "$command"; done
allowed 'git commit -m "x"' "$onmain"
allowed 'git push -u origin travail' "$onmain"

echo "-- hors contexte : inerte"
for command in "${forbidden[@]}"; do allowed "$command" "$other"; done
allowed 'git push' "$other"
allowed 'git commit -m x' "$other"
allowed 'cd /tmp && git commit -m x' "$other"
run_hook "$GUARD" ""
expect_silent_allow "permis : entrée vide"
run_hook "$GUARD" "{pas du json"
expect_silent_allow "permis : JSON illisible, sans contexte"
run_hook "$GUARD" '{"tool_name":"Read","cwd":"'"$managed"'","tool_input":{"file_path":"x"}}'
expect_silent_allow "permis : un outil que la garde ne juge pas"
run_hook "$GUARD" '{"cwd":"'"$managed"'","tool_name":"Bash","tool_input":{"command":"git push --for'
expect_blocked "refusé : JSON illisible dans un dépôt géré"

echo "-- copie de la marketplace soon, hors publication"
file_refused Edit file_path "$market/.claude-plugin/marketplace.json"
file_refused Write file_path "$market/README.md"
file_refused NotebookEdit notebook_path "$market/notes.ipynb"
file_refused Write file_path "$market/plugins/nouveau/fiche.md" "$market"
refused 'git commit -am "ajoute un plugin"' "$market"
# The refusal names the two ways in: a publication (release), a catalogue work (marketplace).
has "le refus nomme le skill release" "$HOOK_STDERR" "skill release"
has "le refus nomme le skill marketplace" "$HOOK_STDERR" "skill marketplace"
refused 'git push -u origin ajout' "$market"
refused 'gh pr create --title "Ajout"' "$market"
refused 'gh api -X PUT repos/{owner}/{repo}/contents/x -f message=m -f branch=ajout' "$market"
refused "git -C $market commit -m x" "$other"
refused "cd $market && git push -u origin ajout" "$other"
refused 'gh api -X PATCH repos/soonlysoul/claude-plugins -f description=x' "$other"
refused 'gh api repos/soonlysoul/claude-plugins/pulls -f title=x -f head=ajout -f base=main' "$other"
refused 'gh pr create -R soonlysoul/claude-plugins --title x' "$other"
refused 'gh pr merge 3 --repo soonlysoul/claude-plugins' "$other"
refused 'gh pr merge 3 --repo soonlysoul/claude-plugins'
allowed 'git status' "$market"
allowed 'git log --oneline' "$market"
allowed 'git diff' "$market"
allowed 'gh pr view 3' "$market"
allowed 'gh api repos/soonlysoul/claude-plugins/contents/.claude-plugin/marketplace.json' "$other"
allowed 'gh pr view 3 -R soonlysoul/claude-plugins' "$other"
allowed 'gh pr list --repo soonlysoul/claude-plugins'

echo "-- copie de la marketplace soon, publication ouverte"
file_allowed Edit file_path "$open/.claude-plugin/marketplace.json"
file_allowed Write file_path "$open/README.md"
allowed 'git commit -am "ajoute un plugin"' "$open"
allowed 'git push -u origin ajout' "$open"
allowed 'gh pr create --title "Ajout"' "$open"
allowed 'gh api -X POST repos/soonlysoul/claude-plugins/pulls -f title=x -f head=ajout -f base=main' "$open"
refused 'git push origin main' "$open"
refused 'git push --force origin ajout' "$open"
refused 'gh pr merge 3' "$open"
refused 'git tag v1' "$open"
refused 'gh api -X PUT repos/soonlysoul/claude-plugins/pulls/3/merge' "$open"

echo "-- outils de fichiers ailleurs"
file_allowed Edit file_path "$managed/README.md" "$managed"
file_allowed Write file_path "$managed/docs/memoire/JOURNAL.md" "$managed"
file_allowed Edit file_path "$other/.claude-plugin/marketplace.json"
file_allowed Write file_path "$other/README.md"
allowed 'git commit -m x' "$other"

echo "-- AskUserQuestion : Claude ne remplit jamais la réponse"
question='{"questions": [{"question": "Approuver le plan ?", "header": "Accord", "multiSelect": false, "options": [{"label": "Non", "description": "a"}, {"label": "Oui", "description": "b"}]}]}'
filled=$(jq -c '. + {answers: {"Approuver le plan ?": "Oui"}}' <<<"$question")
empty=$(jq -c '. + {answers: {}}' <<<"$question")
run_hook "$GUARD" "$(tool_input AskUserQuestion "$filled" "$managed")"
expect_blocked "refusé : réponse pré-remplie, dans un dépôt géré"
run_hook "$GUARD" "$(tool_input AskUserQuestion "$filled" "$managed/sub/dir")"
expect_blocked "refusé : réponse pré-remplie, dans un sous-dossier du dépôt géré"
run_hook "$GUARD" "$(tool_input AskUserQuestion "$question" "$managed")"
expect_silent_allow "permis : question vierge"
run_hook "$GUARD" "$(tool_input AskUserQuestion "$empty" "$managed")"
expect_silent_allow "permis : answers vide"
# Outside a managed repository the guard is inert — except for the approval question, whose
# answer becomes the accord wherever the session runs (cases below, « accord »).
elsewhere=$(jq -c '.questions[0].question = "Quel nom ?" | . + {answers: {"Quel nom ?": "x"}}' <<<"$question")
run_hook "$GUARD" "$(tool_input AskUserQuestion "$elsewhere" "$other")"
expect_silent_allow "permis : réponse pré-remplie à une autre question, hors contexte"
quoted=$(jq -c '.questions[0].question = "Que vaut \"answers\": {\"x\": 1} ?"' <<<"$question")
run_hook "$GUARD" "$(tool_input AskUserQuestion "$quoted" "$managed")"
expect_silent_allow "permis : le mot answers cité dans la question"

echo "-- accord : aucun geste sortant sans le « Oui » de Soon"
outgoing=(
  'git push -u origin travail'
  'git push origin HEAD:travail'
  'gh pr create --title x --body y'
  'gh repo create soonlysoul/plugin-essai --private --add-readme'
  'gh api repos/soonlysoul/plugin-essai/pulls -f title=x -f head=travail -f base=main'
  'gh api user/repos -f name=plugin-essai -F private=true'
  'gh api orgs/soonlysoul/repos -f name=plugin-essai'
)
for command in "${outgoing[@]}"; do
  refused "$command" "$pending"
  refused "$command" "$stale"
  refused "$command" "$noplan"
  allowed "$command" "$managed"
  allowed "$command" "$other"
done
run_hook "$GUARD" "$(bash_input 'git push -u origin travail' "$pending")"
has "le refus nomme l'accord" "$HOOK_STDERR" "accord"
for command in 'git commit -m "feat: x"' 'git log --oneline' 'git status' 'gh pr view 3' 'gh api repos/soonlysoul/plugin-essai/pulls' 'bash scripts/forge.sh accord-line .'; do
  allowed "$command" "$pending"
done
refused "cd $pending && git push -u origin travail" "$other"
allowed "cd $managed && git push -u origin travail" "$other"

echo "-- accord : Claude n'écrit jamais la ligne"
plan=$pending/docs/memoire/PLAN.md
line="- accord : « Oui » — 2026-12-07T11:00:00Z — cadrage $(git hash-object "$pending/docs/memoire/CADRAGE.md")"
edit_plan() { run_hook "$GUARD" "$(tool_input "$1" "$(jq -nc --arg p "$2" --arg t "$3" '{file_path: $p, old_string: "- en attente", new_string: $t, content: $t}')" "${4:-$pending}")"; }
edit_plan Edit "$plan" "$line"; expect_blocked "refusé : Edit qui pose la ligne d'accord"
has "le refus dit qui écrit la ligne" "$HOOK_STDERR" "hook"
edit_plan Write "$plan" $'# Plan — essai\n\n## Accord\n\n'"$line"; expect_blocked "refusé : Write d'un PLAN.md qui porte une ligne d'accord nouvelle"
edit_plan Edit "$plan" "$line" "$other"; expect_blocked "refusé : la même écriture depuis un dossier hors contexte"
edit_plan Edit "$plan" "- statut : fait"; expect_silent_allow "permis : Edit de PLAN.md qui ne touche pas à l'accord"
existing=$(grep '^- accord : ' "$managed/docs/memoire/PLAN.md")
edit_plan Edit "$managed/docs/memoire/PLAN.md" "$existing"$'\n\n## Étapes\n\n### 1. Charpente'; expect_silent_allow "permis : Edit qui répète la ligne d'accord déjà là"
edit_plan Edit "$pending/docs/memoire/CADRAGE.md" "$line"; expect_silent_allow "permis : le même texte dans un autre fichier que PLAN.md"
refused "echo '$line' >> docs/memoire/PLAN.md" "$pending"
refused "sed -i 's/^- en attente/$line/' docs/memoire/PLAN.md" "$pending"
refused "printf '%s\\n' \"$line\" >> $plan" "$other"
allowed 'git commit -m "docs(memoire): accord de Soon"' "$pending"
# During the work nothing is committed without a valid approval: a session that cannot ask
# (subagent, claude -p) works on hypotheses, generates, and commits nothing.
phase() { printf '# État — essai\n\n- mode : créer\n- phase : %s\n' "$2" >"$1/docs/memoire/ETAT.md"; }
phase "$pending" travail; phase "$stale" travail; phase "$managed" travail
refused 'git commit -m "feat: skill review"' "$pending"
has "la raison du refus nomme l'accord" "$HOOK_STDERR" "accord"
refused "git -C $pending commit -am x" "$other"
refused 'git add -A && git commit -m "feat: skill review"' "$stale"
allowed 'git commit -m "feat: skill review"' "$managed"
# The report does not lift the rule: without an approval the generated plugin stays uncommitted.
phase "$pending" bilan; phase "$managed" bilan
refused 'git commit -m "docs(memoire): état au bilan"' "$pending"
allowed 'git commit -m "docs(memoire): état au bilan"' "$managed"
phase "$pending" terminé
refused 'git commit -m "docs(memoire): terminé"' "$pending"
phase "$pending" plan
allowed 'git commit -m "docs(memoire): plan"' "$pending"
nojq=$W/bin-accord-sans-jq; mkdir -p "$nojq"; ln -s "$(command -v git)" "$nojq/git"; ln -s "$(command -v grep)" "$nojq/grep"
run_hook "$GUARD" "$(tool_input Edit "$(jq -nc --arg p "$plan" --arg t "$line" '{file_path: $p, new_string: $t}')" "$pending")" "PATH=$nojq"
expect_blocked "refusé : jq absent, Edit de PLAN.md qui parle d'accord"
ask() { jq -nc --arg d "$1" --argjson a "$2" '{session_id: "t", cwd: $d, hook_event_name: "PreToolUse", tool_name: "AskUserQuestion",
  tool_input: ({questions: [{question: "Approuver le plan ?", header: "Accord", multiSelect: false, options: [{label: "Non", description: "n"}, {label: "Oui", description: "o"}]}]} + $a)}'; }
run_hook "$GUARD" "$(ask "$other" '{"answers": {"Approuver le plan ?": "Oui"}}')"
expect_blocked "refusé : « Approuver le plan ? » pré-rempli, même hors d'un dépôt géré"
run_hook "$GUARD" "$(ask "$other" '{}')"
expect_silent_allow "permis : « Approuver le plan ? » posé sans réponse"
run_hook "$GUARD" "$(ask "$pending" '{"answers": {}}')"
expect_silent_allow "permis : « Approuver le plan ? » avec un objet answers vide"

echo "-- le message de refus"
run_hook "$GUARD" "$(bash_input 'git push --force' "$managed")"
has "le refus nomme le geste" "$HOOK_STDERR" "git push --force"
has "le refus dit à qui revient le geste" "$HOOK_STDERR" "Soon"
same "le refus n'écrit rien sur stdout" "$HOOK_STDOUT" ""

echo "-- sans jq"
nojq=$W/bin-sans-jq
mkdir -p "$nojq"
ln -s "$(command -v git)" "$nojq/git"
run_hook "$GUARD" "$(bash_input 'git commit -m x' "$managed")" "PATH=$nojq"
expect_blocked "refusé : jq absent, commande à lire dans un dépôt géré"
has "le refus nomme jq" "$HOOK_STDERR" "jq"
run_hook "$GUARD" "$(bash_input 'ls -la' "$managed")" "PATH=$nojq"
expect_silent_allow "permis : jq absent, commande anodine dans un dépôt géré"
run_hook "$GUARD" "$(bash_input 'git push --force' "$other")" "PATH=$nojq"
expect_silent_allow "permis : jq absent, hors contexte"
run_hook "$GUARD" "$(tool_input Edit "$(jq -nc --arg p "$market/README.md" '{file_path: $p}')" "$other")" "PATH=$nojq"
expect_blocked "refusé : jq absent, Edit dans la marketplace (lu sans jq)"

echo "-- latence hors contexte"
once() { printf '%s' "$1" | "$BASH" "$GUARD"; }
for case in "ls -la" "git push --force"; do
  ms=$(median_ms 15 once "$(bash_input "$case" "$other")")
  if ((ms < 10)); then pass "médiane ${ms} ms < 10 ms : $case"; else fail "médiane sous 10 ms : $case" "mesuré ${ms} ms"; fi
done
ms=$(median_ms 15 once "$(tool_input Write "$(jq -nc --arg p "$other/x.md" '{file_path: $p, content: "git push --force"}')" "$other")")
if ((ms < 10)); then pass "médiane ${ms} ms < 10 ms : Write hors contexte"; else fail "médiane sous 10 ms : Write hors contexte" "mesuré ${ms} ms"; fi
finish
