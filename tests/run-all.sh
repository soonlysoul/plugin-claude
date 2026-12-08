#!/usr/bin/env bash
# Deterministic suite: bash + jq, no network, no Claude session, no quota.
# Usage, from anywhere: bash tests/run-all.sh
# Exit codes: 0 every step passed, 1 a step failed, 2 a prerequisite is missing (a step is
# blocked, never counted as passed).
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
# The whole suite checks this directory: a mutated copy is targeted suite by suite, never here.
unset PLUGIN_UNDER_TEST

command -v jq >/dev/null 2>&1 || { echo "bloqué : jq est requis par la suite et introuvable dans le PATH." >&2; exit 2; }

# Always-on context budget. OVER_BUDGET=fail fails the suite beyond it; alert only says so.
MAX_ALWAYS_ON_TOKENS=1000
OVER_BUDGET=fail

passed=() failed=() skipped=() blocked=() alerts=()

# The suites run side by side, RUN_ALL_JOBS at a time. The tests of the hooks run first, alone:
# they measure a hook's latency, which a loaded machine would skew.
jobs=${RUN_ALL_JOBS:-$(nproc 2>/dev/null || echo 4)}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || jobs=4
logs=$(mktemp -d) || exit 2
trap 'rm -rf "$logs"' EXIT
shopt -s nullglob
suites=(tests/static/test_*.sh tests/hooks/test_*.sh tests/integration/test_*.sh)
alone=(tests/hooks/test_*.sh)
shopt -u nullglob
run_one() {
  bash "${suites[$1]}" >"$logs/$1.out" 2>&1
  echo $? >"$logs/$1.rc"
}
for i in "${!suites[@]}"; do
  [[ " ${alone[*]} " == *" ${suites[i]} "* ]] && run_one "$i"
done
running=0
for i in "${!suites[@]}"; do
  [[ " ${alone[*]} " == *" ${suites[i]} "* ]] && continue
  run_one "$i" &
  running=$((running + 1))
  if ((running >= jobs)); then
    wait -n
    running=$((running - 1))
  fi
done
wait
for i in "${!suites[@]}"; do
  printf '\n== %s\n' "${suites[i]}"
  cat "$logs/$i.out"
  if [[ $(cat "$logs/$i.rc" 2>/dev/null) == 0 ]]; then passed+=("${suites[i]}"); else failed+=("${suites[i]}"); fi
done

# The official validator only checks what its target names: the root is the marketplace and the
# plugin, plugin.json the manifest, agents/ and skills/ the components.
printf '\n== claude plugin validate --strict\n'
if command -v claude >/dev/null 2>&1; then
  for target in . .claude-plugin/plugin.json skills agents; do
    if [[ ! -e $target && $target == .claude-plugin/* ]]; then
      printf '  ÉCHEC  %s (absent)\n' "$target"
      failed+=("claude plugin validate $target --strict ($target absent)")
    elif [[ ! -e $target ]]; then
      printf '  sauté  %s (absent)\n' "$target"
      skipped+=("claude plugin validate $target --strict ($target absent)")
    elif output=$(claude plugin validate "$target" --strict 2>&1); then
      printf '  ok     %s\n' "$target"
      passed+=("claude plugin validate $target --strict")
    else
      printf '  ÉCHEC  %s\n%s\n' "$target" "$output"
      failed+=("claude plugin validate $target --strict")
    fi
  done
else
  printf '  bloqué claude introuvable dans le PATH\n'
  blocked+=("claude plugin validate (claude introuvable dans le PATH)")
fi

# Projected always-on cost, as `claude plugin details` prints it: ~841 tok, ~1,126 tok, ~1.2k tok.
printf '\n== coût en contexte permanent\n'
name=$(jq -r '.name // empty' .claude-plugin/plugin.json 2>/dev/null)
if ! command -v claude >/dev/null 2>&1; then
  printf '  bloqué claude introuvable dans le PATH\n'
  blocked+=("coût en contexte (claude introuvable dans le PATH)")
elif [[ -z $name ]]; then
  printf '  ÉCHEC  nom du plugin illisible dans .claude-plugin/plugin.json\n'
  failed+=("coût en contexte (nom illisible)")
elif ! output=$(claude --plugin-dir . plugin details "$name" 2>&1); then
  printf '  ÉCHEC  claude --plugin-dir . plugin details %s\n%s\n' "$name" "$output"
  failed+=("coût en contexte (plugin details a échoué)")
else
  tokens=$(sed -n 's/.*Always-on:[[:space:]]*~\([0-9.,]*k\{0,1\}\) tok.*/\1/p' <<<"$output" | head -n 1 | tr -d ,)
  tokens=$(awk -v t="$tokens" 'BEGIN { if (t == "") exit; n = t + 0; if (t ~ /k$/) n *= 1000; printf "%d", n }')
  if [[ -z $tokens ]]; then
    printf '  ÉCHEC  coût permanent illisible dans la sortie de plugin details\n%s\n' "$output"
    failed+=("coût en contexte (illisible)")
  elif ((tokens > MAX_ALWAYS_ON_TOKENS)) && [[ $OVER_BUDGET == alert ]]; then
    printf '  alerte coût permanent : %d tokens, au-delà du seuil de %d\n' "$tokens" "$MAX_ALWAYS_ON_TOKENS"
    alerts+=("coût en contexte ($tokens tokens > $MAX_ALWAYS_ON_TOKENS)")
  elif ((tokens > MAX_ALWAYS_ON_TOKENS)); then
    printf '  ÉCHEC  coût permanent : %d tokens, au-delà du seuil de %d\n' "$tokens" "$MAX_ALWAYS_ON_TOKENS"
    failed+=("coût en contexte ($tokens tokens > $MAX_ALWAYS_ON_TOKENS)")
  else
    printf '  ok     coût permanent : %d tokens (seuil %d)\n' "$tokens" "$MAX_ALWAYS_ON_TOKENS"
    passed+=("coût en contexte ($tokens tokens)")
  fi
fi

printf '\n== bilan\n'
printf 'réussies : %d\n' "${#passed[@]}"
printf 'échouées : %d\n' "${#failed[@]}"
for item in ${failed[@]+"${failed[@]}"}; do printf '  - %s\n' "$item"; done
printf 'sautées : %d\n' "${#skipped[@]}"
for item in ${skipped[@]+"${skipped[@]}"}; do printf '  - %s\n' "$item"; done
printf 'bloquées : %d\n' "${#blocked[@]}"
for item in ${blocked[@]+"${blocked[@]}"}; do printf '  - %s\n' "$item"; done
printf 'alertes : %d\n' "${#alerts[@]}"
for item in ${alerts[@]+"${alerts[@]}"}; do printf '  - %s\n' "$item"; done
verdict=verte
((${#blocked[@]} == 0)) || verdict=bloquée
((${#failed[@]} == 0)) || verdict=rouge
# The last line is the decisive one: a journal keeps it.
printf 'suite %s : %d réussies, %d échouées, %d sautées, %d bloquées, %d alertes\n' "$verdict" \
  "${#passed[@]}" "${#failed[@]}" "${#skipped[@]}" "${#blocked[@]}" "${#alerts[@]}"
((${#failed[@]} == 0)) || exit 1
((${#blocked[@]} == 0)) || exit 2
exit 0
