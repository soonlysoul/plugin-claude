# shellcheck shell=bash
# The static, free check of what triggers a skill: the phrases Soon gave are quoted by the
# description, the near phrases are not, no other skill quotes them, the boundary is written.
# It rules defects out; it does not prove the skill fires — only a paid eval does.

# skill_text <SKILL.md>: what the platform reads to decide — description and when_to_use, lowercased.
skill_text() { printf '%s %s' "$(fm_value "$1" description)" "$(fm_value "$1" when_to_use)" | tr '[:upper:]' '[:lower:]'; }

# other_skills <dir> <skill>: the SKILL.md of every other skill — in the plugin, then installed
# elsewhere (PLUGIN_FORGE_SKILL_DIRS, colon-separated), the plugin's own installed copy left out.
other_skills() {
  local d=$1 skill=$2 name root file
  name=$(plugin_name "$d")
  for file in "$d"/skills/*/SKILL.md; do
    [[ -f $file && $file != "$d/skills/$skill/SKILL.md" ]] && printf '%s\n' "$file"
  done
  IFS=: read -ra roots <<<"${PLUGIN_FORGE_SKILL_DIRS-$HOME/.claude/plugins/cache:$HOME/.claude/skills}"
  for root in "${roots[@]}"; do
    [[ -d $root ]] || continue
    find "$root" -name SKILL.md -not -path "*/$name/*" 2>/dev/null
  done
}

# trigger_errors <dir> <skill>: one line per defect.
trigger_errors() {
  local d=$1 skill=$2 file="$1/skills/$2/SKILL.md" list="$1/tests/triggers/$2.txt" text phrase other count
  text=$(skill_text "$file")
  ((${#text} <= 1536)) || echo "description et when_to_use de ${#text} caractères, tronqués au-delà de 1 536"
  grep -qiE '(not for|pas pour|ne pas |do not use)' <<<"$text" || echo "description sans frontière — ce que le skill ne fait pas (« Not for … »)"
  if [[ ! -f $list ]]; then echo "tests/triggers/$skill.txt absent : les phrases attendues (« + ») et les phrases proches (« - »)"; return; fi
  grep -nvE '^([+-] .+|#.*|)$' "$list" | sed -E 's/^([0-9]+):.*/tests\/triggers\/'"$skill"'.txt:\1 : ligne hors forme — « + phrase », « - phrase proche » ou « # commentaire »/'
  count=$(grep -c '^+ ' "$list")
  ((count > 0)) || echo "aucune phrase attendue (« + phrase ») : rien ne dit ce qui déclenche le skill"
  grep -q '^- ' "$list" || echo "aucune phrase proche (« - phrase ») : rien ne dit ce qui ne doit pas le déclencher"
  while IFS= read -r phrase; do
    phrase=$(tr '[:upper:]' '[:lower:]' <<<"${phrase:2}")
    [[ $text == *"$phrase"* ]] || echo "la description ne cite pas la phrase attendue « $phrase »"
    while IFS= read -r other; do
      [[ -n $other ]] || continue
      [[ $(skill_text "$other") != *"$phrase"* ]] || echo "la phrase « $phrase » est aussi citée par ${other#"$d"/}"
    done < <(other_skills "$d" "$skill")
  done < <(grep '^+ ' "$list")
  while IFS= read -r phrase; do
    phrase=$(tr '[:upper:]' '[:lower:]' <<<"${phrase:2}")
    [[ $text != *"$phrase"* ]] || echo "la description cite la phrase proche « $phrase », qui ne doit pas déclencher le skill"
  done < <(grep '^- ' "$list")
}

# @cmd triggers <dir> [skill] — le contrôle statique et gratuit des déclencheurs de chaque skill ; il écarte des défauts, il ne prouve pas le déclenchement
cmd_triggers() {
  local d only=${2:-} file skill errors failed=0 seen=0
  d=$(abs_dir "${1:-.}") || exit 2
  [[ -z $only || -f $d/skills/$only/SKILL.md ]] || die "skill « $only » absent de $d/skills/"
  shopt -s nullglob
  for file in "$d"/skills/*/SKILL.md; do
    skill=$(basename "$(dirname "$file")")
    [[ -z $only || $skill == "$only" ]] || continue
    seen=1
    if [[ $(fm_value "$file" disable-model-invocation) == true ]]; then
      say "ok     $skill : skill manuel, aucune phrase ne le déclenche"
      continue
    fi
    errors=$(trigger_errors "$d" "$skill")
    if [[ -z $errors ]]; then
      say "ok     $skill : $(grep -c '^+ ' "$d/tests/triggers/$skill.txt") phrase(s) citée(s), $(grep -c '^- ' "$d/tests/triggers/$skill.txt") phrase(s) proche(s) écartée(s)"
    else
      failed=1
      sed "s/^/ÉCART  $skill : /" <<<"$errors"
    fi
  done
  shopt -u nullglob
  ((seen)) || say "aucun skill à contrôler"
  return "$failed"
}
