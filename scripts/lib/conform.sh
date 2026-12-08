# shellcheck shell=bash
# Bringing an existing plugin to the model: every fix a rule dictates without judgment, one kind
# at a time. With --commit each kind is its own « chore(modele): … » commit, so the move to the
# model comes first and apart from any functional change. What needs judgment stays a gap,
# listed at the end. A fix never changes what the plugin does.

CONFORM_COMMIT=0
CONFORM_DONE=0

# json_edit <file> <jq arguments...>: the file rewritten by a jq filter, its key order kept.
json_edit() {
  local file=$1 tmp
  shift
  tmp=$(mktemp)
  jq "$@" "$file" >"$tmp" && cat "$tmp" >"$file"
  rm -f "$tmp"
}
# rewrite <file> <awk program>: the file passed through awk, its mode kept.
rewrite() {
  local tmp
  tmp=$(mktemp)
  awk "$2" "$1" >"$tmp" && cat "$tmp" >"$1"
  rm -f "$tmp"
}
# fm_set <file> <key> <value>: a top-level key of the frontmatter is set, added when absent.
fm_set() {
  K="$2:" V="$2: $3" rewrite "$1" '
    NR == 1 { print; inside = 1; next }
    inside && $0 == "---" { if (!set) print ENVIRON["V"]; inside = 0; print; next }
    inside && !set && index($0, ENVIRON["K"]) == 1 { print ENVIRON["V"]; set = 1; skip = 1; next }
    inside && skip && /^[ \t]+[^ \t]/ { next }
    { skip = 0; print }'
}
# fm_drop <file> <ERE of keys>: the top-level keys leave the frontmatter, with their indented block.
fm_drop() {
  K="^($2):" rewrite "$1" '
    NR == 1 { print; inside = 1; next }
    inside && $0 == "---" { inside = 0; skip = 0; print; next }
    inside && $0 ~ ENVIRON["K"] { skip = 1; next }
    inside && skip && /^[ \t]+[^ \t]/ { next }
    { skip = 0; print }'
}

fix_audit() {
  [[ ! -f $1/$MEMORY/AUDIT.md ]] || return 0
  audit_write "$1"
  echo "AUDIT.md écrit — origine : $(audit_get "$1" origine)"
}

fix_import() {
  local notes
  notes=$(import_memory "$1" 2>/dev/null) || return 0
  echo "$(grep -c '^- .* → ' <<<"$notes") fichier(s) repris sous $MEMORY/import/"
}

fix_harness() { copy_harness "$1" --missing; }

# M1, M3: the name the cadrage holds, Soon as author, the dedicated repository.
fix_manifest() {
  local d=$1 pj=$1/.claude-plugin/plugin.json name old wanted repo licence file cited
  name=$(plugin_name "$d") old=$name
  wanted=$(sed -n -E 's/^- nom : (.+) — \[(dit|proposé|hypothèse)\] [0-9-]+$/\1/p' "$d/$MEMORY/CADRAGE.md" | head -n 1)
  if [[ -n $wanted && $wanted != "$name" && -z $(name_error "$wanted") ]]; then
    json_edit "$pj" --arg n "$wanted" '.name = $n'
    name=$wanted
    echo "nom : $old → $name"
    cited=$(visible_files "$d" | grep -vE "^($MEMORY/|CHANGELOG\.md$|\.claude-plugin/)" | while IFS= read -r file; do
      grep -qIwF -- "$old" "$d/$file" 2>/dev/null && printf '%s ' "$file"; done)
    [[ -z $cited ]] || echo "l'ancien nom « $old » reste cité, à relire : ${cited% }"
  fi
  if ! jq -e '.author == {name: "Soon"}' "$pj" >/dev/null; then
    json_edit "$pj" '.author = {name: "Soon"}'
    echo "author : Soon, sans e-mail"
  fi
  if jq -e 'has("version") | not' "$pj" >/dev/null; then
    json_edit "$pj" '.version = "0.1.0"'
    echo "version : 0.1.0"
  fi
  if jq -e '(.license // "") == ""' "$pj" >/dev/null; then
    licence=MIT
    ! adopted "$d" || licence=$(audit_get "$d" "licence d'origine")
    if [[ -n $licence && $licence != 'non déclarée' ]]; then
      json_edit "$pj" --arg l "$licence" '.license = $l'
      echo "license : $licence"
    fi
  fi
  if [[ -z $(name_error "$name") ]]; then
    repo="https://github.com/$OWNER/$name"
    if ! jq -e --arg r "$repo" '.homepage == $r and .repository == $r' "$pj" >/dev/null; then
      json_edit "$pj" --arg r "$repo" '.homepage = $r | .repository = $r'
      echo "homepage et repository : $repo"
    fi
  fi
}

# M4: the local marketplace, one entry whose source is the plugin itself.
fix_marketplace() {
  local d=$1 pj=$1/.claude-plugin/plugin.json mj=$1/.claude-plugin/marketplace.json name
  name=$(plugin_name "$d")
  [[ -n $name ]] || return 0
  if ! jq -e '.plugins | type == "array"' "$mj" >/dev/null 2>&1; then
    jq -n --arg n "$name" --arg d "$(jq -r '.description // "" | tostring' "$pj")" \
      '{name: $n, description: ("Marketplace locale du plugin Claude Code " + $n + "."), owner: {name: "Soon"},
        plugins: [{name: $n, source: "./"} + (if $d == "" then {} else {description: $d} end)]}' >"$mj"
    echo "marketplace.json écrit : une entrée, source ./"
  elif jq -e '.plugins | length == 1' "$mj" >/dev/null && ! jq -e --arg n "$name" \
    '.owner.name == "Soon" and .plugins[0].source == "./" and .plugins[0].name == $n and (.plugins[0] | has("version") | not)' "$mj" >/dev/null; then
    json_edit "$mj" --arg n "$name" '.owner = {name: "Soon"} | .plugins[0].source = "./" | .plugins[0].name = $n | del(.plugins[0].version)'
    echo "marketplace.json : owner, source et nom de l'entrée ramenés au modèle"
  fi
}

# origin_text <dir> <lang>: the README section that keeps the attribution of a third-party plugin.
origin_text() {
  local origin author source licence first
  origin=$(audit_get "$1" origine) licence=$(audit_get "$1" "licence d'origine") first=$(audit_get "$1" "nom d'origine")
  origin=${origin#tiers — } author=${origin%, *} source=${origin##*, }
  if [[ $2 == *anglais* ]]; then
    printf '## Origin\n\nThis plugin is based on `%s`, written by %s — %s —, under the %s license. The original license is kept as is in this repository; the changes are by Soon.\n' "$first" "$author" "$source" "$licence"
  else
    printf '## Origine\n\nCe plugin reprend `%s`, écrit par %s — %s —, sous licence %s. La licence d'"'"'origine est gardée telle quelle dans ce dépôt ; les modifications sont de Soon.\n' "$first" "$author" "$source" "$licence"
  fi
}

# M5: the root files. A third-party plugin keeps its licence file untouched and gains the section
# that says where it comes from.
fix_root() {
  local d=$1 name version lang entry
  name=$(plugin_name "$d") version=$(jq -r '.version // "" | tostring' "$d/.claude-plugin/plugin.json")
  lang=$(sed -n -E 's/^- langue du plugin : (.+) — \[.*$/\1/p' "$d/$MEMORY/CADRAGE.md" 2>/dev/null | head -n 1)
  if [[ ! -s $d/README.md ]]; then
    readme_text "$name" "$(jq -r '.description // "" | tostring' "$d/.claude-plugin/plugin.json")" "${lang:-français}" \
      "$(adopted "$d" && audit_get "$d" "licence d'origine" || echo MIT)" >"$d/README.md"
    echo "README.md posé, à compléter"
  fi
  if adopted "$d"; then
    if ! grep -qE '^## Origine?$' "$d/README.md"; then
      { [[ -z $(tail -n 1 "$d/README.md") ]] || echo; origin_text "$d" "$lang"; } >>"$d/README.md"
      echo "README.md : section Origine — auteur, source et licence d'origine"
    fi
  elif [[ -z $(find "$d" -maxdepth 1 -type f \( -name 'LICENSE*' -o -name 'COPYING*' \)) ]]; then
    sed "s/^Copyright (c) [0-9]* Soon\$/Copyright (c) $(today | cut -c1-4) Soon/" "$FORGE_ROOT/LICENSE" >"$d/LICENSE"
    echo "LICENSE MIT posée"
  fi
  if [[ $version =~ $SEMVER ]] && ! grep -qF "## [$version]" "$d/CHANGELOG.md" 2>/dev/null; then
    if adopted "$d"; then entry=$(changelog_entry "$version" "repris le $(today)" Modifié "Reprise du plugin d'origine et mise au modèle des plugins de Soon, sans changement de comportement.")
    else entry=$(changelog_entry "$version" "non publiée" Modifié "Mise au modèle des plugins de Soon, sans changement de comportement."); fi
    if [[ ! -f $d/CHANGELOG.md ]]; then
      changelog_text "$entry" >"$d/CHANGELOG.md"
      echo "CHANGELOG.md posé, entrée $version"
    else
      E=$entry rewrite "$d/CHANGELOG.md" '!placed && /^## / { print ENVIRON["E"]; print ""; placed = 1 } { print }
        END { if (!placed) { print ""; print ENVIRON["E"] } }'
      echo "CHANGELOG.md : entrée $version"
    fi
  fi
  if [[ ! -f $d/.gitignore ]]; then
    gitignore_text >"$d/.gitignore"
    echo ".gitignore posé"
  fi
}

# M8: a shell-form hook that names one script and nothing else becomes an exec-form hook that
# runs the same script; it gains a timeout and says what a failure does. The script moves under
# hooks/scripts/ unless it locates its neighbours from its own path.
fix_hooks() {
  local d=$1 hj=$1/hooks/hooks.json path hook before event command script rel base file mode
  jq -e '(.hooks // {}) | type == "object"' "$hj" >/dev/null 2>&1 || return 0
  while IFS= read -r path; do
    hook=$(jq -c --argjson p "$path" 'getpath($p)' "$hj") before=$hook
    event=$(jq -r '.[1]' <<<"$path")
    command=$(jq -r '.command // "" | tostring' <<<"$hook")
    if jq -e 'has("args") | not' <<<"$hook" >/dev/null \
      && [[ $command =~ ^((ba)?sh[[:space:]]+)?\"?(\$\{CLAUDE_PLUGIN_ROOT\}/[A-Za-z0-9_./-]+\.sh)\"?$ ]]; then
      hook=$(jq -c --arg s "${BASH_REMATCH[3]}" '.command = "bash" | .args = [$s]' <<<"$hook")
      echo "$event : forme exec"
    fi
    jq -e '.command == "bash" and ((.args // []) | length == 1)' <<<"$hook" >/dev/null || continue
    script=$(jq -r '.args[0]' <<<"$hook")
    rel=${script#'${CLAUDE_PLUGIN_ROOT}/'} base=${script##*/}
    if [[ $script == '${CLAUDE_PLUGIN_ROOT}/'*.sh && $rel != hooks/scripts/* ]]; then
      if [[ -f $d/$rel && ! -e $d/hooks/scripts/$base ]] && ! grep -qE 'BASH_SOURCE|dirname|\$0' "$d/$rel"; then
        mkdir -p "$d/hooks/scripts" && mv "$d/$rel" "$d/hooks/scripts/$base"
        echo "$rel → hooks/scripts/$base"
      fi
      # A script another entry already moved, or the one just moved.
      if [[ ! -e $d/$rel && -f $d/hooks/scripts/$base ]]; then
        script="\${CLAUDE_PLUGIN_ROOT}/hooks/scripts/$base" rel=hooks/scripts/$base
        hook=$(jq -c --arg s "$script" '.args = [$s]' <<<"$hook")
      fi
    fi
    file=$d/$rel
    if jq -e '.timeout | type != "number"' <<<"$hook" >/dev/null; then
      hook=$(jq -c '.timeout = 60' <<<"$hook")
      echo "$event ${base} : timeout de 60 s, à ajuster"
    fi
    if [[ ! $event =~ ^(Stop|SubagentStop|TaskCompleted|TeammateIdle)$ ]] && jq -e 'has("onFailure") | not' <<<"$hook" >/dev/null; then
      mode=continue
      ! grep -q '^# Fail-closed' "$file" 2>/dev/null || mode=block
      hook=$(jq -c --arg m "$mode" '.onFailure = $m' <<<"$hook")
      echo "$event ${base} : onFailure $mode"
    fi
    [[ $hook == "$before" ]] || json_edit "$hj" --argjson p "$path" --argjson h "$hook" 'setpath($p; $h)'
    if [[ $rel == hooks/scripts/* && -f $file ]] && ! grep -qE '^# Fail-(closed|open)' "$file"; then
      if [[ $(jq -r '.onFailure // "continue"' <<<"$hook") == block ]]; then L='# Fail-closed: a failure of this hook blocks the action.'
      else L='# Fail-open: a failure of this hook never blocks the session.'; fi
      L=$L rewrite "$file" 'NR == 1 && /^#!/ { print; print ENVIRON["L"]; next } NR == 1 { print ENVIRON["L"] } { print }'
      echo "$rel : en-tête ${L%%:*}"
    fi
  done < <(jq -c '[paths(objects | .type == "command")] | map(select(.[0] == "hooks" and length == 5)) | .[]' "$hj")
}

# M10: an interpreter found through the PATH.
fix_scripts() {
  local d=$1 file
  while IFS= read -r file; do
    [[ $file =~ ^(scripts|hooks/scripts|servers|tests)/.*\.sh$ ]] || continue
    [[ $(head -n 1 "$d/$file") =~ ^#!(/usr)?(/local)?/bin/bash$ ]] || continue
    replace_line "$d/$file" '#!' '#!/usr/bin/env bash'
    echo "$file : #!/usr/bin/env bash"
  done < <(visible_files "$d")
}

# M11: a skill is named after its folder.
fix_skills() {
  local d=$1 dir file name value
  shopt -s nullglob
  for dir in "$d"/skills/*/; do
    name=$(basename "$dir") file=${dir}SKILL.md
    frontmatter "$file" >/dev/null 2>&1 || continue
    value=$(fm_value "$file" name)
    [[ $value != "$name" ]] || continue
    fm_set "$file" name "$name"
    echo "skills/$name : name « $value » → « $name »"
  done
  shopt -u nullglob
}

# M13: an agent is named after its file and carries no field the platform ignores.
fix_agents() {
  local d=$1 file name value
  shopt -s nullglob
  for file in "$d"/agents/*.md; do
    name=$(basename "$file" .md)
    frontmatter "$file" >/dev/null 2>&1 || continue
    value=$(frontmatter "$file" | grep -oE "^($AGENT_IGNORED):" | tr -d ':' | tr '\n' ' ')
    if [[ -n $value ]]; then
      fm_drop "$file" "$AGENT_IGNORED"
      echo "agents/$name.md : champs ignorés par la plateforme retirés — ${value% }"
    fi
    value=$(fm_value "$file" name)
    if [[ $value != "$name" ]]; then
      fm_set "$file" name "$name"
      echo "agents/$name.md : name « $value » → « $name »"
    fi
  done
  shopt -u nullglob
}

# conform_step <dir> <subject> <fix>: the fix runs; what it says it changed is journaled and, with
# --commit, becomes one commit.
conform_step() {
  local d=$1 subject=$2 changed
  changed=$("$3" "$d")
  [[ -n $changed ]] || return 0
  CONFORM_DONE=$((CONFORM_DONE + 1))
  journal_add "$d" modèle "forge.sh conform — $subject" 0 "$(tr '\n' ';' <<<"$changed" | sed 's/;$//; s/;/ ; /g')"
  say "corrigé — $subject"
  sed 's/^/  /' <<<"$changed"
  ((CONFORM_COMMIT)) || return 0
  git -C "$d" add -A -- . && git -C "$d" commit -q -m "chore(modele): $subject" \
    || die "commit impossible pour « chore(modele): $subject » — la correction est faite, à commiter à la main"
}

# @cmd conform <dir> [--commit] — met un plugin existant au modèle : les corrections mécaniques, sorte par sorte, sans changer ce que fait le plugin ; avec --commit, chacune dans son commit « chore(modele): … » ; liste ce qui reste à corriger à la main (sortie 1)
cmd_conform() {
  local d gaps
  d=$(abs_dir "${1:-}") || exit 2
  need jq git
  jq -e 'type == "object"' "$d/.claude-plugin/plugin.json" >/dev/null 2>&1 \
    || die "pas de plugin dans $d : .claude-plugin/plugin.json absent ou illisible"
  CONFORM_COMMIT=0 CONFORM_DONE=0
  case ${2:-} in
    '') ;;
    --commit)
      CONFORM_COMMIT=1
      git -C "$d" rev-parse --show-toplevel >/dev/null 2>&1 || die "pas de dépôt git dans $d : conform sans --commit, ou « git init » d'abord"
      # The model commits are steps of the plan: no commit before Soon's approval. The import of
      # another format's memory completes the cadrage, so it comes before the approval.
      [[ $(accord_status "$d") == valide ]] \
        || die "conform --commit attend l'accord de Soon sur le plan (forge.sh accord) ; sans accord, conform sans --commit corrige et ne commite rien"
      [[ -z $(foreign_memory "$d") ]] \
        || die "une mémoire d'un autre format reste à reprendre : forge.sh import-memory d'abord — l'import complète le cadrage, il précède l'accord"
      [[ -z $(git -C "$d" status --porcelain -- .) ]] \
        || die "arbre de travail non propre : commiter ou remiser d'abord, pour que chaque correction ait son commit" ;;
    *) die "usage : conform <dir> [--commit]" ;;
  esac
  conform_step "$d" "audit de l'état trouvé" fix_audit
  conform_step "$d" "mémoire d'un autre format reprise" fix_import
  conform_step "$d" "harnais de tests" fix_harness
  conform_step "$d" "manifeste" fix_manifest
  conform_step "$d" "marketplace locale" fix_marketplace
  conform_step "$d" "fichiers racine" fix_root
  conform_step "$d" "hooks en forme exec, bornés" fix_hooks
  conform_step "$d" "interpréteurs portables" fix_scripts
  conform_step "$d" "noms des skills" fix_skills
  conform_step "$d" "en-têtes des agents" fix_agents
  say "$CONFORM_DONE sorte(s) de correction mécanique$( ((CONFORM_COMMIT)) && echo ", chacune dans son commit « chore(modele): … »")"
  gaps=$(check_gaps "$d")
  if [[ -z $gaps ]]; then say "aucun écart au modèle"; return 0; fi
  say "$gaps"
  say "$(grep -c . <<<"$gaps") écart(s) restent, à corriger à la main — chacun dans un commit « chore(modele): … », avant tout commit fonctionnel"
  return 1
}
