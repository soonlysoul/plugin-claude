# shellcheck shell=bash
# Publier: what a publication needs, prepared and checked on the machine — the rehearsal, the
# version the commits call for, the CHANGELOG entry, the entry of the marketplace soon. Nothing
# here commits, pushes, tags or merges: the changes leave by branches and pull requests, after
# Soon's approval; the merges and the tag are Soon's, and release-commands gives them exactly.

PUBLICATION_MARK=.git/plugin-forge-publication

# last_release <dir> <name>: « version<TAB>tag » of the newest <name>--vX.Y.Z or vX.Y.Z tag that
# HEAD contains; nothing when the plugin was never tagged.
last_release() {
  git -C "$1" tag --merged HEAD -l 2>/dev/null | sed -nE "s/^($2--v|v)([0-9]+\.[0-9]+\.[0-9]+)\$/\2\t&/p" | sort -t$'\t' -k1,1V | tail -n 1
}
# newer <a> <b>: version a is strictly above version b.
newer() { [[ $1 != "$2" && $(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n 1) == "$1" ]]; }

# next_version <dir>: the version to publish — the manifest's for a first publication, else the
# last tag's raised by what the commits since say: a break, a feature, or a fix. Fails when no
# commit touched the plugin since the tag.
next_version() {
  local d=$1 last version tag log major minor patch
  last=$(last_release "$d" "$(plugin_name "$d")")
  if [[ -z $last ]]; then jq -r '.version // "" | tostring' "$d/.claude-plugin/plugin.json"; return 0; fi
  version=${last%%$'\t'*} tag=${last#*$'\t'}
  log=$(git -C "$d" log --format='%s%n%b' "$tag..HEAD" -- . ":(exclude)$MEMORY")
  [[ -n $log ]] || return 1
  IFS=. read -r major minor patch <<<"$version"
  if grep -qE '^[a-z]+(\([^)]*\))?!:|^BREAKING[ -]CHANGE' <<<"$log"; then
    # Before 1.0.0 a break raises the minor number.
    if ((major == 0)); then minor=$((minor + 1)) patch=0; else major=$((major + 1)) minor=0 patch=0; fi
  elif grep -qE '^feat(\([^)]*\))?:' <<<"$log"; then minor=$((minor + 1)) patch=0
  else patch=$((patch + 1)); fi
  echo "$major.$minor.$patch"
}

# changelog_sections <dir> <tag or "">: the commits since the tag as the sections of an entry.
# Memory, test and release commits are left out.
changelog_sections() {
  git -C "$1" log --reverse --format=%s ${2:+"$2..HEAD"} -- . ":(exclude)$MEMORY" | awk '
    /^Merge / || /^(test|ci|build|chore\(release\)|docs\(memoire\))(\([^)]*\))?!?:/ { next }
    {
      subject = $0; type = "autre"
      if (match(subject, /^[a-z]+(\([^)]*\))?!?: /)) {
        head = substr(subject, 1, RLENGTH); subject = substr(subject, RLENGTH + 1)
        type = head; sub(/[(!:].*/, "", type)
        if (head ~ /!: $/) subject = subject " — rupture : ce qui s’en servait change"
      }
      if (type == "feat") added[++a] = subject; else if (type == "fix") fixed[++f] = subject; else changed[++c] = subject
    }
    END {
      if (a) { print "### Ajouté\n"; for (i = 1; i <= a; i++) print "- " added[i]; print "" }
      if (c) { print "### Modifié\n"; for (i = 1; i <= c; i++) print "- " changed[i]; print "" }
      if (f) { print "### Corrigé\n"; for (i = 1; i <= f; i++) print "- " fixed[i]; print "" }
      if (!a && !c && !f) print "### Modifié\n\n- Entretien, sans changement de comportement.\n"
    }'
}

# @cmd release-version <dir> — la version à publier : celle du manifeste pour une première publication, sinon la dernière étiquette relevée selon les commits (rupture, nouveauté, correctif) ; sortie 1 quand rien n'a changé
cmd_release_version() {
  local d version
  d=$(abs_dir "${1:-}") || exit 2
  need jq git
  version=$(next_version "$d") || { warn "rien à publier : aucun commit ne touche le plugin depuis la dernière étiquette"; return 1; }
  say "$version"
}

# @cmd release-check <dir> — la répétition d'une publication, en lecture seule : arbre propre, aucun écart au modèle, suite verte, version proposée, entrée de la marketplace soon, PR ouvertes du catalogue qui nomment déjà le plugin ; sortie 0 quand le plugin est prêt
cmd_release_check() {
  local d name version last out names entry line
  local -a problems=()
  d=$(abs_dir "${1:-}") || exit 2
  need jq git
  name=$(plugin_name "$d")
  [[ -n $name ]] || die "pas de plugin dans $d : .claude-plugin/plugin.json absent ou illisible"
  if ! git -C "$d" rev-parse --show-toplevel >/dev/null 2>&1; then problems+=("pas de dépôt git")
  elif [[ -n $(git -C "$d" status --porcelain -- .) ]]; then problems+=("arbre de travail non propre : $(git -C "$d" status --porcelain -- . | grep -c .) fichier(s) à commiter ou à écarter"); fi
  out=$(check_gaps "$d")
  if [[ -z $out ]]; then say "modèle : aucun écart"; else say "$out"; problems+=("$(grep -c . <<<"$out") écart(s) au modèle"); fi
  if [[ -f $d/tests/run-all.sh ]]; then
    out=$(cd "$d" && bash tests/run-all.sh 2>&1 | tail -n 1)
    say "suite : ${out:-aucune sortie}"
    [[ $out == 'suite verte'* ]] || problems+=("la suite du plugin n'est pas verte (bash tests/run-all.sh)")
  else problems+=("pas de suite tests/run-all.sh"); fi
  last=$(last_release "$d" "$name")
  if version=$(next_version "$d"); then
    if [[ -z $last ]]; then say "version — première publication : $version"
    else say "version — dernière étiquette ${last#*$'\t'} ; proposée d'après les commits : $version"; fi
    [[ $version =~ $SEMVER ]] || problems+=("version « $version » hors SemVer")
  else problems+=("rien à publier : aucun commit ne touche le plugin depuis ${last#*$'\t'}"); fi
  grep -qF "plugin install $name@$MARKET_NAME" "$d/README.md" 2>/dev/null \
    || say "README : sans ligne d'installation « /plugin install $name@$MARKET_NAME » — à ajouter avant de publier"
  if names=$(market_names); then
    entry=$(jq -c --arg n "$name" '.plugins[]? | select(.name == $n)' "$(market_dir)/.claude-plugin/marketplace.json")
    if [[ -z $entry ]]; then say "marketplace $MARKET_NAME : entrée à ajouter (forge.sh release-entry, publication ouverte)"
    elif [[ $(jq -r '.description // ""' <<<"$entry") == "$(jq -r '.description // ""' "$d/.claude-plugin/plugin.json")" ]]; then say "marketplace $MARKET_NAME : entrée présente, description à jour"
    else say "marketplace $MARKET_NAME : entrée présente, description à mettre à jour (forge.sh release-entry)"; fi
  else say "marketplace $MARKET_NAME : copie locale introuvable ($(market_dir)) — à cloner pour préparer l'entrée"; fi
  # Informational: an open PR of the catalogue may already carry the entry; it changes no verdict.
  if out=$(market_prs_naming "$name"); then
    if [[ -z $out ]]; then say "PR ouvertes du catalogue : aucune ne nomme $name"
    else while IFS= read -r line; do say "PR ouverte du catalogue qui nomme déjà $name : $line"; done <<<"$out"; fi
  else say "PR du catalogue non vérifiées — $out"; fi
  if ((${#problems[@]})); then
    printf 'pas prêt : %s\n' "${problems[@]}"
    return 1
  fi
  say "prêt pour une publication : $name $version"
}

# @cmd release-prepare <dir> [version] — écrit la version dans plugin.json et l'entrée datée du CHANGELOG ; ne commite rien
cmd_release_prepare() {
  local d name version=${2:-} last tag='' file current label entry changed=''
  d=$(abs_dir "${1:-}") || exit 2
  need jq git
  name=$(plugin_name "$d")
  [[ -n $name ]] || die "pas de plugin dans $d : .claude-plugin/plugin.json absent ou illisible"
  git -C "$d" rev-parse --show-toplevel >/dev/null 2>&1 || die "pas de dépôt git dans $d : la version se lit dans les commits"
  last=$(last_release "$d" "$name")
  [[ -z $last ]] || tag=${last#*$'\t'}
  current=$(jq -r '.version // "" | tostring' "$d/.claude-plugin/plugin.json")
  if [[ -z $version ]]; then
    version=$(next_version "$d") || { [[ $current =~ $SEMVER ]] && newer "$current" "${last%%$'\t'*}" && version=$current; } \
      || die "rien à publier : aucun commit ne touche le plugin depuis $tag"
  fi
  [[ $version =~ $SEMVER ]] || die "version « $version » hors SemVer — MAJEUR.MINEUR.CORRECTIF"
  [[ -z $last ]] || newer "$version" "${last%%$'\t'*}" || die "la version $version n'avance pas : la dernière étiquette est $tag"
  if [[ $current != "$version" ]]; then
    json_edit "$d/.claude-plugin/plugin.json" --arg v "$version" '.version = $v'
    changed="version $current → $version"
  fi
  file=$d/CHANGELOG.md
  [[ -f $file ]] || changelog_text "" >"$file"
  label=$(V="## [$version] — " awk 'index($0, ENVIRON["V"]) == 1 { print substr($0, length(ENVIRON["V"]) + 1); exit }' "$file")
  if [[ -n $label && ! $label =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
    replace_line "$file" "## [$version] — " "## [$version] — $(today)"
    changed+="${changed:+ ; }entrée $version du CHANGELOG datée"
  elif [[ -z $label ]]; then
    entry=$(printf '## [%s] — %s\n\n%s' "$version" "$(today)" "$(changelog_sections "$d" "$tag")")
    E=$entry rewrite "$file" '!placed && /^## \[/ { print ENVIRON["E"]; print ""; placed = 1 } { print }
      END { if (!placed) { print ""; print ENVIRON["E"] } }'
    changed+="${changed:+ ; }entrée $version écrite au CHANGELOG"
  fi
  if [[ -z $changed ]]; then say "déjà préparé : $name $version"; return 0; fi
  [[ ! -f $d/$MEMORY/ETAT.md ]] || journal_add "$d" publication "forge.sh release-prepare" 0 "$changed"
  say "préparé : $name $version — $changed"
  say "rien n'est commité : relire le CHANGELOG, puis commit « chore(release): $name $version » sur une branche et pull request"
}

# market_copy <dir>: the absolute path of a git copy of the marketplace soon.
market_copy() {
  local c
  c=$(abs_dir "${1:-}") || exit 2
  [[ $(jq -r '.name // ""' "$c/.claude-plugin/marketplace.json" 2>/dev/null) == "$MARKET_NAME" && -d $c/.git ]] \
    || die "$c n'est pas une copie git de la marketplace $MARKET_NAME ($MARKET_REPO)"
  printf '%s' "$c"
}

# @cmd release-open <dir> <copie de la marketplace> — ouvre la marketplace soon à une publication : le plugin doit être en mode publier, son plan approuvé par Soon ; pose le marqueur que la garde lit
cmd_release_open() {
  local d c
  d=$(mem_dir "${1:-}") || exit 2
  need jq git
  [[ $(state_get "$d" mode) == publier ]] \
    || die "la marketplace ne s'ouvre que pour une publication : le plugin n'est pas en mode publier (forge.sh plan-new $d publier, à la demande de Soon)"
  [[ $(accord_status "$d") == valide ]] || die "la marketplace ne s'ouvre qu'après l'accord de Soon sur le plan de publication (forge.sh accord)"
  c=$(market_copy "${2:-}") || exit 2
  printf '%s %s\n' "$(plugin_name "$d")" "$(now_iso)" >"$c/$PUBLICATION_MARK"
  journal_add "$d" publication "forge.sh release-open" 0 "marketplace $MARKET_NAME ouverte : $c"
  say "publication ouverte : la garde laisse modifier $c — branche et pull request seulement ; forge.sh release-close la referme"
}

# @cmd release-close <copie de la marketplace> — referme la marketplace soon : la garde refuse à nouveau de la modifier
cmd_release_close() {
  local c
  c=$(market_copy "${1:-}") || exit 2
  rm -f "$c/$PUBLICATION_MARK"
  say "publication refermée : $c"
}

# @cmd release-entry <dir> <copie de la marketplace> [--replaces <ancien nom>] — écrit l'entrée du plugin dans la marketplace soon (marketplace.json, tableau et ligne d'installation du README) ; --replaces retire l'entrée d'un prédécesseur et y renvoie son nom ; ne commite rien
cmd_release_entry() {
  local d c name description mj readme old='' row install cell n
  local -a done_=()
  d=$(abs_dir "${1:-}") || exit 2
  need jq git
  name=$(plugin_name "$d")
  [[ -n $name && -z $(name_error "$name") ]] || die "nom de plugin « $name » hors modèle : forge.sh check"
  c=$(market_copy "${2:-}") || exit 2
  [[ -e $c/$PUBLICATION_MARK ]] || die "la publication n'est pas ouverte dans $c : forge.sh release-open, après l'accord de Soon"
  case ${3:-} in
    '') ;;
    --replaces) old=${4:-}; [[ -n $old && $old != "$name" ]] || die "usage : release-entry <dir> <copie> [--replaces <ancien nom>]" ;;
    *) die "usage : release-entry <dir> <copie> [--replaces <ancien nom>]" ;;
  esac
  mj=$c/.claude-plugin/marketplace.json readme=$c/README.md
  description=$(jq -r '.description // "" | tostring' "$d/.claude-plugin/plugin.json")
  if [[ -n $old ]]; then
    jq -e --arg o "$old" --arg n "$name" '([.plugins[].name] | index($o)) != null or (.renames // {})[$o] == $n' "$mj" >/dev/null \
      || die "« $old » n'est pas dans la marketplace $MARKET_NAME : rien à remplacer"
  fi
  # marketplace.json: the entry, in the form the catalogue uses — a github source, no version.
  if ! jq -e --arg n "$name" --arg d "$description" --arg r "$OWNER/$name" \
    '.plugins[] | select(.name == $n) | .source == {source: "github", repo: $r} and .description == $d' "$mj" >/dev/null 2>&1; then
    json_edit "$mj" --arg n "$name" --arg d "$description" --arg r "$OWNER/$name" '
      if ([.plugins[].name] | index($n)) != null
      then .plugins |= map(if .name == $n then .source = {source: "github", repo: $r} | .description = $d else . end)
      else .plugins += [{name: $n, source: {source: "github", repo: $r}, description: $d}] end'
    done_+=("marketplace.json : entrée $name")
  fi
  if [[ -n $old ]] && jq -e --arg o "$old" '([.plugins[].name] | index($o)) != null' "$mj" >/dev/null; then
    json_edit "$mj" --arg o "$old" --arg n "$name" '.plugins |= map(select(.name != $o)) | .renames = ((.renames // {}) + {($o): $n})'
    done_+=("marketplace.json : entrée $old retirée, son nom renvoie à $name")
  fi
  # README: the row of the table and the install line, where the catalogue already has such lines.
  if [[ -f $readme ]]; then
    cell=${description//|/\\|}
    row="| \`$name\` | $cell | [$OWNER/$name](https://github.com/$OWNER/$name) |"
    if ! grep -qxF -- "$row" "$readme"; then
      if grep -qF -- "| \`$name\` | " "$readme"; then
        P="| \`$name\` | " R=$row rewrite "$readme" 'index($0, ENVIRON["P"]) == 1 { print ENVIRON["R"]; next } { print }'
        done_+=("README : ligne du tableau mise à jour")
      elif grep -qE '^\| `[^`]+` \| ' "$readme"; then
        n=$(grep -nE '^\| `[^`]+` \| ' "$readme" | tail -n 1 | cut -d: -f1)
        N=$n R=$row rewrite "$readme" '{ print } NR == ENVIRON["N"] + 0 { print ENVIRON["R"] }'
        done_+=("README : ligne ajoutée au tableau")
      else done_+=("README : tableau des plugins introuvable — ligne à ajouter à la main : $row"); fi
    fi
    install="claude plugin install $name@$MARKET_NAME --scope user"
    if ! grep -qxF -- "$install" "$readme"; then
      n=$(grep -nE "^claude plugin install [^ ]+@$MARKET_NAME --scope user\$" "$readme" | tail -n 1 | cut -d: -f1)
      if [[ -n $n ]]; then
        N=$n R=$install rewrite "$readme" '{ print } NR == ENVIRON["N"] + 0 { print ENVIRON["R"] }'
        done_+=("README : ligne d'installation ajoutée")
      else done_+=("README : lignes d'installation introuvables — à ajouter à la main : $install"); fi
    fi
    if [[ -n $old ]] && grep -qE "^(\| \`$old\` \| |claude plugin install $old@$MARKET_NAME --scope user\$)" "$readme"; then
      O="| \`$old\` | " I="claude plugin install $old@$MARKET_NAME --scope user" rewrite "$readme" 'index($0, ENVIRON["O"]) == 1 || $0 == ENVIRON["I"] { next } { print }'
      done_+=("README : $old retiré du tableau et des lignes d'installation")
      n=$(grep -cF -- "$old" "$readme")
      ((n == 0)) || done_+=("README : « $old » reste cité $n fois — à relire")
    fi
  fi
  if ((${#done_[@]} == 0)); then say "entrée déjà à jour : $name dans $c"; return 0; fi
  printf '%s\n' "${done_[@]}"
  say "rien n'est commité : à relire, puis commit sur une branche de $c et pull request vers $MARKET_REPO"
}

# @cmd release-commands <dir> [--pr <n>] [--market-pr <n>] — pour le bilan : les commandes exactes de ce qui reste à Soon — fusions et étiquette — dans l'ordre ; n'exécute rien
cmd_release_commands() {
  local d name version pr='<numéro de la PR du plugin>' market_pr='<numéro de la PR de la marketplace>'
  d=$(abs_dir "${1:-}") || exit 2
  need jq
  shift
  while (($#)); do
    case $1 in
      --pr) pr=${2:-}; shift ;;
      --market-pr) market_pr=${2:-}; shift ;;
      *) die "usage : release-commands <dir> [--pr <n>] [--market-pr <n>]" ;;
    esac
    shift
  done
  name=$(plugin_name "$d") version=$(jq -r '.version // "" | tostring' "$d/.claude-plugin/plugin.json")
  cat <<COMMANDS
Ce qui reste à Soon, dans cet ordre — plugin-forge ne fusionne pas et ne pose aucune étiquette :

1. Relire puis fusionner la pull request du plugin :
     gh pr merge $pr --repo $OWNER/$name --merge
2. Poser l'étiquette $name--v$version sur main, une fois à jour :
     cd $d && git switch main && git pull --ff-only
     claude plugin tag . --dry-run
     claude plugin tag . --push
3. Relire puis fusionner la pull request de la marketplace $MARKET_NAME :
     gh pr merge $market_pr --repo $MARKET_REPO --merge
4. Vérifier sur un poste :
     claude plugin marketplace update $MARKET_NAME
     claude plugin install $name@$MARKET_NAME --scope user   # ou : claude plugin update $name@$MARKET_NAME
     claude plugin details $name
COMMANDS
}
