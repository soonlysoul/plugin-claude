# shellcheck shell=bash
# Catalogue: the marketplace soon as a work of its own — adding, aligning, removing or renaming
# its entries. The catalogue is no plugin: its memory lives in plugin-forge's data folder
# (market_home), and a git copy of soonlysoul/claude-plugins opens to the work only under the valid
# approval of that catalogue plan, with the marker the guard reads (PUBLICATION_MARK, release.sh).
# Nothing here commits, pushes or merges: the changes leave by a branch and a pull request; the
# merges are Soon's. market-status only reads: GitHub through gh, the catalogue on origin/main.

# The word a catalogue work writes in the marker; a publication writes its plugin's name there.
MARKET_MARK_WORD=catalogue

# market_home: the folder whose docs/memoire/ holds the memory of the catalogue work — beside the
# lessons, outside every plugin and its cache.
market_home() { printf '%s/marketplace' "${PLUGIN_FORGE_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/plugin-forge}"; }

# market_mem: the folder of the catalogue memory; refuses while that memory is missing.
market_mem() {
  local h
  h=$(market_home)
  [[ -f $h/$MEMORY/ETAT.md ]] \
    || die "pas de mémoire du catalogue dans $h/$MEMORY — forge.sh memory-init \"\$(forge.sh market-home)\" catalogue $MARKET_NAME, puis le cadrage, le plan et l'accord de Soon"
  printf '%s' "$h"
}

# market_opener <copy>: who holds the copy open — « catalogue », a plugin's name for a
# publication, or nothing when the copy is closed.
market_opener() {
  local word=''
  [[ -e $1/$PUBLICATION_MARK ]] || return 0
  read -r word _ <"$1/$PUBLICATION_MARK" || true
  printf '%s' "${word:-?}"
}

# market_kept <copy>: the copy is one Claude Code keeps up to date itself — the installed
# marketplace (market_dir) or any folder under ~/.claude/plugins/marketplaces/ — which « claude
# plugin marketplace update » overwrites. Resolved paths are compared, never strings: <copy> comes
# resolved from market_copy.
market_kept() {
  local root
  for root in "$(market_dir)" "${HOME:-}/.claude/plugins/marketplaces"; do
    root=$(cd "$root" 2>/dev/null && pwd -P) || continue
    [[ $1 == "$root" || $1 == "${root%/}"/* ]] && return 0
  done
  return 1
}

# market_branch <copy>: the branch the copy is on, empty on a detached HEAD.
market_branch() { git -C "$1" symbolic-ref --short -q HEAD 2>/dev/null; }

# @cmd market-home — le dossier de la mémoire du catalogue soon, sous le dossier de données de plugin-forge ; le pose s'il manque
cmd_market_home() {
  local h
  [[ $# == 0 ]] || die "usage : market-home"
  h=$(market_home)
  mkdir -p "$h" || die "dossier du catalogue impossible à créer : $h"
  say "$h"
}

# @cmd market-open <copie du catalogue> — ouvre une copie git du catalogue soon au travail, jamais celle que Claude Code tient à jour : mémoire du catalogue en mode catalogue et accord valide de Soon sur son plan ; pose le marqueur que la garde lit ; dit la branche de la copie
cmd_market_open() {
  local h c opener branch
  [[ $# == 1 ]] || die "usage : market-open <copie du catalogue>"
  need jq git
  h=$(market_mem) || exit 2
  [[ $(state_get "$h" mode) == catalogue ]] \
    || die "le catalogue ne s'ouvre que pour un plan de catalogue : la mémoire de $h n'est pas en mode catalogue (forge.sh plan-new $h catalogue, à la demande de Soon)"
  [[ $(accord_status "$h") == valide ]] || die "le catalogue ne s'ouvre qu'après l'accord de Soon sur le plan de catalogue (forge.sh accord $h)"
  c=$(market_copy "$1") || exit 2
  ! market_kept "$c" \
    || die "$c est la copie que Claude Code tient à jour (claude plugin marketplace update l'écrase) — cloner $MARKET_REPO ailleurs"
  opener=$(market_opener "$c")
  [[ -z $opener || $opener == "$MARKET_MARK_WORD" ]] \
    || die "$c est ouverte pour la publication de $opener : forge.sh release-close la referme d'abord"
  printf '%s %s\n' "$MARKET_MARK_WORD" "$(now_iso)" >"$c/$PUBLICATION_MARK"
  branch=$(market_branch "$c")
  journal_add "$h" catalogue "forge.sh market-open" 0 "catalogue $MARKET_NAME ouvert : $c, branche ${branch:-détachée}"
  say "catalogue ouvert : la garde laisse modifier, commiter et pousser une branche dans $c — jamais main, jamais de fusion ; forge.sh market-close le referme"
  case $branch in
    '') warn "attention : la copie n'est sur aucune branche (HEAD détachée) — le travail part sur une branche : git -C $c switch -c <branche>" ;;
    main | master) warn "attention : la copie est sur $branch — le travail part sur une branche : git -C $c switch -c <branche>" ;;
    *) say "branche de la copie : $branch" ;;
  esac
}

# @cmd market-close <copie du catalogue> — referme une copie du catalogue soon ouverte par market-open : la garde refuse à nouveau de la modifier ; une publication se referme par release-close
cmd_market_close() {
  local c opener h
  [[ $# == 1 ]] || die "usage : market-close <copie du catalogue>"
  need jq
  c=$(market_copy "$1") || exit 2
  opener=$(market_opener "$c")
  if [[ -z $opener ]]; then say "catalogue déjà refermé : $c"; return 0; fi
  [[ $opener == "$MARKET_MARK_WORD" ]] \
    || die "$c est ouverte pour la publication de $opener, pas pour le catalogue : forge.sh release-close la referme"
  rm -f "$c/$PUBLICATION_MARK"
  h=$(market_home)
  [[ ! -f $h/$MEMORY/ETAT.md ]] || journal_add "$h" catalogue "forge.sh market-close" 0 "catalogue $MARKET_NAME refermé : $c"
  say "catalogue refermé : $c"
}

# --- GitHub, read only: every call goes through gh and comes back as raw JSON, read here by jq
# (never --jq nor --template). Each reader prints its result, or the reason it failed with status 1.

# gh_get <gh arguments...>: the JSON a read-only gh call prints, pages joined into one value; on
# failure, gh's error on one line, status 1.
gh_get() {
  local out err rc
  err=$(mktemp) || { printf 'fichier temporaire impossible'; return 1; }
  out=$(gh "$@" 2>"$err")
  rc=$?
  if ((rc)); then
    out=$(one_line "$(cat "$err")")
    rm -f "$err"
    printf '%s' "${out:0:200}"
    [[ -n $out ]] || printf 'gh %s : sortie %s' "$1" "$rc"
    return 1
  fi
  rm -f "$err"
  jq -cs 'if length > 1 then add else .[0] end' <<<"$out" 2>/dev/null || { printf 'réponse de gh illisible'; return 1; }
}
# gh_repo <owner/repo>: the repository, as GitHub describes it (private, archived, default_branch…).
gh_repo() { gh_get api "repos/$1"; }
# gh_plugin_json <owner/repo>: the .claude-plugin/plugin.json of the default branch, as JSON;
# status 1 when the repository has none that reads (« plugin.json absent » on HTTP 404), 2 when
# GitHub could not be read — the reason on stdout.
gh_plugin_json() {
  local out
  if ! out=$(gh_get api "repos/$1/contents/.claude-plugin/plugin.json"); then
    if [[ $out == *'HTTP 404'* ]]; then printf 'plugin.json absent'; return 1; fi
    printf '%s' "$out"
    return 2
  fi
  jq -r '.content // empty' <<<"$out" | base64 -d 2>/dev/null | jq -ce 'objects' 2>/dev/null || { printf 'plugin.json illisible'; return 1; }
}
# gh_tags <owner/repo>: the names of the repository's tags, one per line, every page read.
gh_tags() {
  local out
  out=$(gh_get api --paginate "repos/$1/tags") || { printf '%s' "$out"; return 1; }
  jq -r '.[]?.name // empty' <<<"$out"
}
# gh_open_prs / gh_merged_prs: the open pull requests of the catalogue, [{number, title,
# headRefName}], and the last merged ones, [{number, headRefName}].
gh_open_prs() { gh_get pr list --repo "$MARKET_REPO" --state open --limit 100 --json number,title,headRefName; }
gh_merged_prs() { gh_get pr list --repo "$MARKET_REPO" --state merged --limit 100 --json number,headRefName; }
# gh_public_repos: the names of the owner's public repositories that are not archived, one per line.
gh_public_repos() {
  local out
  out=$(gh_get repo list "$OWNER" --visibility public --no-archived --limit 200 --json name) || { printf '%s' "$out"; return 1; }
  jq -r '.[]?.name // empty' <<<"$out"
}

# name_pattern <name>: a regular expression (ERE, and jq's) that finds the name as a whole word —
# « catalogue/ajout-plugin-x » and « Ajoute plugin-x. » name plugin-x, « plugin-x-2 » does not.
name_pattern() { printf '(^|[^a-z0-9])%s($|[^a-z0-9-])' "$(sed 's/[][\.^$*+?(){}|/]/\\&/g' <<<"$1")"; }
# prs_naming <prs JSON> <name>: the pull requests whose title or branch names the plugin, « #n title »
# one per line.
prs_naming() {
  jq -r --arg re "$(name_pattern "$2")" '.[]? | select((.title // "" | test($re)) or (.headRefName // "" | test($re))) | "#\(.number) \(.title // "")"' <<<"$1"
}
# market_prs_naming <name>: the open pull requests of the catalogue that already name the plugin;
# status 1 with the reason when they cannot be read.
market_prs_naming() {
  local prs
  command -v gh >/dev/null 2>&1 || { printf 'gh introuvable'; return 1; }
  prs=$(gh_open_prs) || { printf '%s' "$prs"; return 1; }
  prs_naming "$prs" "$1"
}

# The README of the catalogue: its table is the first run of consecutive rows « | `<name>` | », its
# install block the first run of consecutive lines « claude plugin install <name>@soon --scope
# user ». Such lines further down — a migration « Depuis … » — are neither the table nor the block.
README_ROW_RE='^[|] `[^`]+` [|] '
README_INSTALL_RE="^claude plugin install [^ ]+@$MARKET_NAME --scope user\$"

# first_run_lines <file|-> <ERE>: « start end », the numbers of the first and the last line of the
# first run of consecutive lines that match the ERE; nothing, status 1, when no line matches.
first_run_lines() {
  RE=$2 awk '$0 ~ ENVIRON["RE"] { if (!s) s = NR; e = NR; next } s { exit } END { if (!s) exit 1; print s, e }' "$1"
}

# readme_lines <file|-> <exact|prefix> <text> [in|out <start> <end>]: the numbers of the lines equal
# to the text, or that start with it — all of them, or only those inside, or outside, start..end.
readme_lines() {
  M=$2 T=$3 W=${4:-} S=${5:-0} E=${6:-0} awk '
    (ENVIRON["M"] == "exact" ? $0 == ENVIRON["T"] : index($0, ENVIRON["T"]) == 1) {
      inside = NR >= ENVIRON["S"] + 0 && NR <= ENVIRON["E"] + 0
      if (ENVIRON["W"] == "" || (ENVIRON["W"] == "in") == inside) print NR
    }' "$1"
}

# The findings of market-status, one per line, counted: « ok : », « ÉCART : », « non vérifié : »,
# « à relire : ». MS_GAPS and MS_UNVERIFIED make the exit code.
MS_GAPS=0 MS_UNVERIFIED=0
ms_ok() { say "ok : $*"; }
ms_gap() { MS_GAPS=$((MS_GAPS + 1)); say "ÉCART : $*"; }
ms_unverified() { MS_UNVERIFIED=$((MS_UNVERIFIED + 1)); say "non vérifié : $*"; }
ms_count() { echo $((MS_GAPS + MS_UNVERIFIED)); }

# ms_entries <copy> <marketplace JSON>: each entry against its plugin.json on the default branch of
# its repository, its tag <name>--v<version>, and its repository — public, not archived.
ms_entries() {
  local e name repo info pj rc pname pversion pdesc edesc eversion tags tag before
  local -a entries=()
  mapfile -t entries < <(jq -c '.plugins[]?' <<<"$2")
  say "== entrées — ${#entries[@]}, face à leur plugin.json sur GitHub"
  for e in ${entries[@]+"${entries[@]}"}; do
    before=$(ms_count)
    name=$(jq -r '.name // "" | tostring' <<<"$e")
    repo=$(jq -r 'if (.source | type) == "object" and .source.source == "github" then .source.repo // "" else "" end' <<<"$e")
    if [[ -z $repo ]]; then ms_unverified "$name — source $(jq -c .source <<<"$e") : pas un dépôt GitHub, rien à lire"; continue; fi
    if info=$(gh_repo "$repo"); then
      [[ $(jq -r '.private' <<<"$info") != true ]] || ms_gap "$name — dépôt $repo privé : un autre poste ne peut pas l'installer"
      [[ $(jq -r '.archived' <<<"$info") != true ]] || ms_gap "$name — dépôt $repo archivé"
    elif [[ $info == *'HTTP 404'* ]]; then ms_gap "$name — dépôt $repo introuvable sur GitHub"; continue
    else ms_unverified "$name — dépôt $repo : $info"; fi
    pj=$(gh_plugin_json "$repo")
    rc=$?
    if ((rc == 1)); then ms_gap "$name — $pj sur la branche par défaut de $repo"; continue
    elif ((rc)); then ms_unverified "$name — plugin.json de $repo : $pj"; continue; fi
    pname=$(jq -r '.name // "" | tostring' <<<"$pj") pversion=$(jq -r '.version // "" | tostring' <<<"$pj")
    pdesc=$(jq -r '.description // "" | tostring' <<<"$pj")
    edesc=$(jq -r '.description // "" | tostring' <<<"$e") eversion=$(jq -r '.version // "" | tostring' <<<"$e")
    [[ $pname == "$name" ]] || ms_gap "$name — son plugin.json s'appelle « $pname » : l'entrée porte le même nom"
    [[ $pdesc == "$edesc" ]] || ms_gap "$name — description à aligner sur son plugin.json : « $pdesc »"
    [[ -z $eversion || $eversion == "$pversion" ]] \
      || ms_gap "$name — l'entrée porte la version $eversion, son plugin.json ${pversion:-aucune} : retirer version de l'entrée, le plugin.json fait foi"
    tag=${pname:-$name}--v$pversion
    if [[ -z $pversion ]]; then ms_gap "$name — plugin.json sans version : aucune étiquette à attendre"
    elif tags=$(gh_tags "$repo"); then
      grep -qxF -- "$tag" <<<"$tags" \
        || ms_gap "$name — étiquette $tag absente de $repo$(grep -qxF -- "v$pversion" <<<"$tags" && printf ' (v%s présente, ancienne forme)' "$pversion")"
    else ms_unverified "$name — étiquettes de $repo : $tags"; fi
    (($(ms_count) > before)) || ms_ok "$name $pversion — nom, description et étiquette $tag à jour, dépôt $repo public"
  done
}

# ms_prs <copy> <open PRs JSON> <shallow>: each open PR tried against main, then against each other,
# by git merge-tree on the remote-tracking branches — nothing is merged, no working tree is touched.
ms_prs() {
  local c=$1 line n head title rc i j
  local -a lines=() nums=() heads=()
  mapfile -t lines < <(jq -r 'sort_by(.number)[] | [.number, .headRefName, .title] | @tsv' <<<"$2")
  say "== PR ouvertes de $MARKET_REPO — ${#lines[@]}"
  ((${#lines[@]})) || { say "aucune PR ouverte"; return 0; }
  for line in "${lines[@]}"; do
    IFS=$'\t' read -r n head title <<<"$line"
    if [[ $3 == true ]]; then say "PR #$n $title ($head) — non essayée : copie superficielle"; continue; fi
    if ! git -C "$c" rev-parse -q --verify "refs/remotes/origin/$head^{commit}" >/dev/null; then
      ms_unverified "PR #$n $title — branche $head introuvable sur origin (PR d'un fork ?)"
      continue
    fi
    git -C "$c" merge-tree --write-tree origin/main "refs/remotes/origin/$head" >/dev/null 2>&1
    rc=$?
    case $rc in
      0) ms_ok "PR #$n $title ($head) — se fusionne dans main" ;;
      1) ms_gap "PR #$n $title ($head) — en conflit avec main : à remettre à jour" ;;
      *) ms_unverified "PR #$n $title ($head) — essai de fusion impossible (git merge-tree, sortie $rc)" ;;
    esac
    nums+=("$n") heads+=("$head")
  done
  for ((i = 0; i < ${#nums[@]}; i++)); do
    for ((j = i + 1; j < ${#nums[@]}; j++)); do
      git -C "$c" merge-tree --write-tree "refs/remotes/origin/${heads[i]}" "refs/remotes/origin/${heads[j]}" >/dev/null 2>&1
      rc=$?
      case $rc in
        0) ;;
        1) ms_gap "les PR #${nums[i]} et #${nums[j]} se gênent : fusionner l'une, puis remettre l'autre à jour" ;;
        *) ms_unverified "PR #${nums[i]} et #${nums[j]} — essai de fusion impossible (git merge-tree, sortie $rc)" ;;
      esac
    done
  done
}

# ms_unlisted <marketplace JSON> <open PRs JSON or "">: the owner's public repositories that carry a
# plugin.json and are neither an entry nor a name renames maps.
ms_unlisted() {
  local list repo full pj rc pname pversion before by known renamed target
  local -a repos=()
  say "== dépôts publics de $OWNER qui portent un plugin"
  if ! list=$(gh_public_repos); then ms_unverified "dépôts publics de $OWNER : $list"; return 0; fi
  mapfile -t repos <<<"$list"
  before=$(ms_count)
  known=$(jq -r '.plugins[]? | ((.source | objects | select(.source == "github") | .repo // empty), (.name // empty))' <<<"$1")
  renamed=$(jq -r '(.renames // {}) | to_entries[] | [.key, (.value // "")] | @tsv' <<<"$1")
  for repo in ${repos[@]+"${repos[@]}"}; do
    [[ -n $repo ]] || continue
    full=$OWNER/$repo
    [[ $full != "$MARKET_REPO" ]] || continue
    grep -qxF -- "$full" <<<"$known" && continue
    pj=$(gh_plugin_json "$full")
    rc=$?
    if ((rc == 1)); then continue
    elif ((rc)); then ms_unverified "$full : plugin.json non lu — $pj"; continue; fi
    pname=$(jq -r '.name // "" | tostring' <<<"$pj") pversion=$(jq -r '.version // "" | tostring' <<<"$pj")
    if grep -qxF -- "$pname" <<<"$known"; then ms_ok "$full — $pname, déjà au catalogue par un autre dépôt"; continue; fi
    if target=$(awk -F'\t' -v n="$pname" -v r="$repo" '$1 == n || $1 == r { print $2; found = 1; exit } END { exit !found }' <<<"$renamed"); then
      ms_ok "$full — $pname, $([[ -n $target ]] && printf 'renommé en %s' "$target" || printf 'retiré du catalogue') (renames)"
      continue
    fi
    by=$([[ -n ${2:-} ]] && prs_naming "$2" "$pname" | sed 's/ .*//' | joined)
    ms_gap "plugin public hors du catalogue : $full ($pname${pversion:+ $pversion})${by:+ — nommé par la PR ouverte $by}"
  done
  (($(ms_count) > before)) || say "aucun plugin public hors du catalogue"
}

# ms_branches <copy> <open PRs JSON or ""> <shallow>: the branches of origin already merged — those
# main contains, and those of a merged PR — that still stand.
ms_branches() {
  local c=$1 b merged open prn before
  local -a branches=()
  say "== branches de origin"
  mapfile -t branches < <(git -C "$c" for-each-ref --format='%(refname:lstrip=3)' refs/remotes/origin/ | grep -vxE 'main|HEAD')
  if ! merged=$(gh_merged_prs); then ms_unverified "PR fusionnées du catalogue : $merged"; merged='[]'; fi
  open=$(jq -r '.[]?.headRefName // empty' <<<"${2:-[]}")
  before=$(ms_count)
  for b in ${branches[@]+"${branches[@]}"}; do
    [[ -n $b ]] || continue
    grep -qxF -- "$b" <<<"$open" && continue
    prn=$(jq -r --arg b "$b" '[.[]? | select(.headRefName == $b) | "#\(.number)"] | join(", ")' <<<"$merged")
    if [[ -n $prn ]] || { [[ $3 != true ]] && git -C "$c" merge-base --is-ancestor "refs/remotes/origin/$b" origin/main 2>/dev/null; }; then
      ms_gap "branche fusionnée encore présente : $b${prn:+ (PR $prn)}"
    fi
  done
  (($(ms_count) > before)) || say "aucune branche fusionnée encore présente"
}

# ms_readme <marketplace JSON> <README text>: the table and the install block of the README against
# marketplace.json — a row or an install line met only outside them is out of place; the names
# renames maps that the README still cites are to be read again.
ms_readme() {
  local mj=$1 readme=$2 name desc prefix row install before x k target n run rs=0 re=0 is=0 ie=0
  say "== README face à marketplace.json"
  if [[ -z $readme ]]; then ms_gap "README.md absent de origin/main"; return 0; fi
  before=$(ms_count)
  if run=$(first_run_lines - "$README_ROW_RE" <<<"$readme"); then read -r rs re <<<"$run"; fi
  if run=$(first_run_lines - "$README_INSTALL_RE" <<<"$readme"); then read -r is ie <<<"$run"; fi
  while IFS=$'\t' read -r name desc; do
    [[ -n $name ]] || continue
    prefix="| \`$name\` | "
    n=$(readme_lines - prefix "$prefix" in "$rs" "$re" <<<"$readme" | head -n 1)
    if [[ -n $n ]]; then
      row=$(sed -n "${n}p" <<<"$readme")
      [[ $row == "$prefix${desc//|/\\|} |"* ]] || ms_gap "README — $name : description du tableau à aligner sur marketplace.json"
    else
      n=$(readme_lines - prefix "$prefix" <<<"$readme" | head -n 1)
      if [[ -n $n ]]; then ms_gap "README — $name : ligne du tableau hors du tableau des plugins (ligne $n)"
      else ms_gap "README — $name : pas de ligne au tableau"; fi
    fi
    install="claude plugin install $name@$MARKET_NAME --scope user"
    if [[ -z $(readme_lines - exact "$install" in "$is" "$ie" <<<"$readme") ]]; then
      n=$(readme_lines - exact "$install" <<<"$readme" | head -n 1)
      if [[ -n $n ]]; then ms_gap "README — $name : ligne d'installation hors du bloc d'installation (ligne $n)"
      else ms_gap "README — $name : ligne d'installation « $install » absente"; fi
    fi
  done < <(jq -r '.plugins[]? | [.name // "", .description // ""] | @tsv' <<<"$mj")
  while IFS= read -r x; do
    [[ -n $x ]] && ! jq -e --arg n "$x" '[.plugins[]?.name] | index($n) != null' <<<"$mj" >/dev/null \
      && ms_gap "README — $x : ligne du tableau d'un plugin absent de marketplace.json"
  done < <(sed -nE 's/^\| `([^`]+)` \| .*/\1/p' <<<"$readme")
  while IFS= read -r x; do
    [[ -n $x ]] && ! jq -e --arg n "$x" '[.plugins[]?.name] | index($n) != null' <<<"$mj" >/dev/null \
      && ms_gap "README — $x : ligne d'installation d'un plugin absent de marketplace.json"
  done < <(sed -nE "s/^claude plugin install ([^ @]+)@$MARKET_NAME --scope user\$/\\1/p" <<<"$readme")
  (($(ms_count) > before)) || ms_ok "tableau et lignes d'installation du README suivent marketplace.json"
  while IFS=$'\t' read -r k target; do
    [[ -n $k ]] || continue
    n=$(grep -cE -- "$(name_pattern "$k")" <<<"$readme")
    ((n == 0)) || say "à relire : README — « $k » cité $n fois ; ce nom $([[ -n $target ]] && printf 'renvoie à %s' "$target" || printf 'est retiré du catalogue') (renames)"
  done < <(jq -r '(.renames // {}) | to_entries[] | [.key, (.value // "")] | @tsv' <<<"$mj")
}

# ms_validate <copy>: claude plugin validate --strict on an export of origin/main, in a temporary
# folder removed afterwards — never on the copy.
ms_validate() {
  local tmp out
  say "== validation stricte de origin/main"
  command -v claude >/dev/null 2>&1 || { say "validation stricte : non faite — claude introuvable"; return 0; }
  tmp=$(mktemp -d) || { ms_unverified "validation stricte : dossier temporaire impossible"; return 0; }
  if ! git -C "$1" archive origin/main | tar -x -C "$tmp" 2>/dev/null; then ms_unverified "validation stricte : export de origin/main impossible"
  elif out=$(claude plugin validate "$tmp" --strict 2>&1); then ms_ok "claude plugin validate --strict"
  else ms_gap "validation stricte : $(grep -F '❯' <<<"$out" | sed 's/^ *❯ *//' | joined)"; fi
  rm -rf "$tmp"
}

# @cmd market-status <copie du catalogue> — l'état du catalogue soon, lu sur GitHub par gh et sur origin/main de la copie : chaque entrée face à son plugin.json et à son étiquette, PR ouvertes essayées contre main et entre elles, plugins publics hors du catalogue, branches fusionnées, README, validation stricte ; n'écrit rien — seul git fetch met à jour les références distantes de la copie ; sortie 0 sans écart, 1 sinon
cmd_market_status() {
  local c out mj readme prs='' shallow short
  [[ $# == 1 ]] || die "usage : market-status <copie du catalogue>"
  need jq git gh
  c=$(market_copy "$1") || exit 2
  git -C "$c" remote get-url origin >/dev/null 2>&1 || die "$c n'a pas de remote origin : l'état du catalogue se lit sur origin/main"
  MS_GAPS=0 MS_UNVERIFIED=0
  # Every branch of origin, into the remote-tracking references only: no branch of the copy, no
  # working tree moves.
  out=$(git -C "$c" fetch --quiet --prune origin '+refs/heads/*:refs/remotes/origin/*' 2>&1) \
    || ms_unverified "git fetch origin a échoué — $(one_line "$out" | cut -c1-160) ; état lu sur les références déjà là"
  git -C "$c" rev-parse -q --verify 'origin/main^{commit}' >/dev/null || die "origin/main introuvable dans $c"
  mj=$(git -C "$c" show origin/main:.claude-plugin/marketplace.json 2>/dev/null | jq -c . 2>/dev/null) || die "marketplace.json illisible sur origin/main de $c"
  readme=$(git -C "$c" show origin/main:README.md 2>/dev/null) || readme=''
  shallow=$(git -C "$c" rev-parse --is-shallow-repository 2>/dev/null)
  short=$(git -C "$c" rev-parse --short origin/main)
  say "catalogue $MARKET_NAME — $c, origin/main $short ; lu sur GitHub par gh et sur origin/main : seules les références distantes de la copie ont suivi origin"
  [[ $shallow != true ]] \
    || ms_unverified "la copie est superficielle (clone --depth) : ni essai de fusion des PR, ni recherche des branches que main contient — cloner $MARKET_REPO en entier"
  ms_entries "$c" "$mj"
  if prs=$(gh_open_prs); then ms_prs "$c" "$prs" "$shallow"
  else say "== PR ouvertes de $MARKET_REPO"; ms_unverified "PR ouvertes du catalogue : $prs"; prs=''; fi
  ms_unlisted "$mj" "$prs"
  ms_branches "$c" "$prs" "$shallow"
  ms_readme "$mj" "$readme"
  ms_validate "$c"
  if (($(ms_count) == 0)); then say "catalogue $MARKET_NAME en ordre : aucun écart — origin/main $short"; return 0; fi
  say "catalogue $MARKET_NAME : $MS_GAPS écart(s), $MS_UNVERIFIED non vérifié(s) — origin/main $short"
  return 1
}

# --- Writing the catalogue: only in a copy market-open holds open, only in its working tree —
# the branch being prepared. Nothing here commits: the changes leave by a pull request.

# market_require_open <copy>: refuses unless market-open holds the copy open for the catalogue.
market_require_open() {
  local opener
  opener=$(market_opener "$1")
  [[ $opener != "$MARKET_MARK_WORD" ]] || return 0
  [[ -z $opener ]] \
    || die "$1 est ouverte pour la publication de $opener, pas pour le catalogue : forge.sh release-close la referme, puis forge.sh market-open, après l'accord de Soon sur le plan de catalogue"
  die "le catalogue n'est pas ouvert dans $1 : forge.sh market-open, après l'accord de Soon sur le plan de catalogue"
}

# The one writer of an entry, for market-add, market-sync and release-entry. Each part prints one
# line per change, nothing when the copy is already up to date: the caller says « déjà à jour ».
# A line that holds « à la main » is a change the writer could not make.

# market_entry_json <copy> <name> <description> <owner/repo>: the entry of marketplace.json, in the
# form the catalogue uses — a github source, no version —, updated in place when the name is there
# (source and description, its other keys kept), appended otherwise.
market_entry_json() {
  local mj=$1/.claude-plugin/marketplace.json
  jq -e --arg n "$2" --arg d "$3" --arg r "$4" \
    '.plugins[] | select(.name == $n) | .source == {source: "github", repo: $r} and .description == $d' "$mj" >/dev/null 2>&1 && return 0
  json_edit "$mj" --arg n "$2" --arg d "$3" --arg r "$4" '
    if ([.plugins[].name] | index($n)) != null
    then .plugins |= map(if .name == $n then .source = {source: "github", repo: $r} | .description = $d else . end)
    else .plugins += [{name: $n, source: {source: "github", repo: $r}, description: $d}] end'
  say "marketplace.json : entrée $2"
}

# market_entry_readme <copy> <name> <description> <owner/repo>: where the README already has a
# table and an install block (README_ROW_RE, README_INSTALL_RE), the row — the « | » of the
# description escaped — replaced in the table, or added after its last row; the install line added
# after the last line of the block. A line of the plugin met only further down does not count: it
# is named, to be read again, never deleted.
market_entry_readme() {
  local readme=$1/README.md name=$2 repo=$4 cell prefix row install run s e added_row=false added_install=false
  [[ -f $readme ]] || return 0
  cell=${3//|/\\|}
  prefix="| \`$name\` | "
  row="$prefix$cell | [$repo](https://github.com/$repo) |"
  if run=$(first_run_lines "$readme" "$README_ROW_RE"); then
    read -r s e <<<"$run"
    if [[ -z $(readme_lines "$readme" exact "$row" in "$s" "$e") ]]; then
      if [[ -n $(readme_lines "$readme" prefix "$prefix" in "$s" "$e") ]]; then
        P=$prefix R=$row S=$s E=$e rewrite "$readme" '
          NR >= ENVIRON["S"] + 0 && NR <= ENVIRON["E"] + 0 && index($0, ENVIRON["P"]) == 1 { print ENVIRON["R"]; next } { print }'
        say "README : ligne du tableau mise à jour"
      else
        N=$e R=$row rewrite "$readme" '{ print } NR == ENVIRON["N"] + 0 { print ENVIRON["R"] }'
        say "README : ligne ajoutée au tableau"
        added_row=true
      fi
    fi
  else say "README : tableau des plugins introuvable — ligne à ajouter à la main : $row"; fi
  install="claude plugin install $name@$MARKET_NAME --scope user"
  if run=$(first_run_lines "$readme" "$README_INSTALL_RE"); then
    read -r s e <<<"$run"
    if [[ -z $(readme_lines "$readme" exact "$install" in "$s" "$e") ]]; then
      N=$e R=$install rewrite "$readme" '{ print } NR == ENVIRON["N"] + 0 { print ENVIRON["R"] }'
      say "README : ligne d'installation ajoutée"
      added_install=true
    fi
  else say "README : lignes d'installation introuvables — à ajouter à la main : $install"; fi
  # Numbered on the README as written now: both additions shift the lines below them.
  [[ $added_row != true ]] || readme_strays "$readme" "$README_ROW_RE" prefix "$prefix"
  [[ $added_install != true ]] || readme_strays "$readme" "$README_INSTALL_RE" exact "$install"
}

# readme_strays <file> <ERE of the run> <exact|prefix> <text>: « à relire » with its number, for
# each line like the text outside the first run the ERE makes.
readme_strays() {
  local run s e n
  run=$(first_run_lines "$1" "$2") || return 0
  read -r s e <<<"$run"
  for n in $(readme_lines "$1" "$3" "$4" out "$s" "$e"); do
    say "à relire : README ligne $n : $(sed -n "${n}p" "$1")"
  done
}

# market_write_entry <copy> <name> <description> <owner/repo>: the whole entry — marketplace.json,
# then the row of the table and the install line of the README.
market_write_entry() {
  market_entry_json "$@"
  market_entry_readme "$@"
}

# market_done <copy> <command> <exit code> <decisive line>: the change journaled in the catalogue
# memory when it exists, then what is left to do — nothing is committed.
market_done() {
  local h branch
  h=$(market_home)
  [[ ! -f $h/$MEMORY/ETAT.md ]] || journal_add "$h" catalogue "$2" "$3" "$4"
  branch=$(market_branch "$1")
  say "rien n'est commité : à relire, puis commit sur la branche ${branch:-de travail} de $1 et pull request vers $MARKET_REPO"
}

# @cmd market-add <copie du catalogue> <propriétaire/dépôt> — écrit l'entrée d'un plugin, géré par plugin-forge ou non, depuis son plugin.json sur GitHub : marketplace.json, ligne du tableau et ligne d'installation du README ; refuse un nom qui diffère du dépôt ou hors modèle, un dépôt privé ou archivé ; avertit quand l'étiquette de sa version manque ; copie ouverte par market-open ; ne commite rien
cmd_market_add() {
  local c repo info pj rc name version description err tag tags out
  [[ $# == 2 ]] || die "usage : market-add <copie du catalogue> <propriétaire/dépôt>"
  need jq git gh
  c=$(market_copy "$1") || exit 2
  market_require_open "$c"
  repo=$2
  [[ $repo =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || die "« $repo » n'est pas un dépôt GitHub : propriétaire/dépôt attendu, par exemple $OWNER/plugin-x"
  [[ $repo != "$MARKET_REPO" ]] || die "$MARKET_REPO est le catalogue lui-même, pas un plugin"
  if ! info=$(gh_repo "$repo"); then
    [[ $info != *'HTTP 404'* ]] || die "dépôt $repo introuvable sur GitHub"
    die "dépôt $repo non lu sur GitHub — $info"
  fi
  [[ $(jq -r '.private' <<<"$info") != true ]] \
    || die "dépôt $repo privé : un autre poste ne pourrait pas installer le plugin — le rendre public revient à Soon"
  [[ $(jq -r '.archived' <<<"$info") != true ]] || die "dépôt $repo archivé : le catalogue ne liste pas un plugin archivé"
  pj=$(gh_plugin_json "$repo")
  rc=$?
  ((rc != 1)) || die "$pj sur la branche par défaut de $repo : pas de plugin à inscrire au catalogue"
  ((rc == 0)) || die "plugin.json de $repo non lu sur GitHub — $pj"
  name=$(jq -r '.name // "" | tostring' <<<"$pj") version=$(jq -r '.version // "" | tostring' <<<"$pj")
  description=$(jq -r '.description // "" | tostring' <<<"$pj")
  [[ $name == "${repo#*/}" ]] \
    || die "le plugin.json de $repo s'appelle « $name », son dépôt « ${repo#*/} » : le catalogue liste un plugin par son dépôt, du même nom (M2) — renommer le dépôt en ${repo%%/*}/$name revient à Soon, puis forge.sh market-add $c ${repo%%/*}/$name"
  err=$(name_error "$name")
  [[ -z $err ]] || die "nom de plugin $err (M1) : le catalogue ne liste que des noms au modèle"
  [[ -n $description ]] || die "plugin.json de $repo sans description : l'entrée du catalogue la reprend"
  # The tag is Soon's and may come after: a warning, never a refusal.
  tag=$name--v$version
  if [[ -z $version ]]; then warn "attention : plugin.json de $repo sans version — aucune étiquette $name--v<version> à attendre ; la version est à poser avant de fusionner la PR du catalogue"
  elif tags=$(gh_tags "$repo"); then
    grep -qxF -- "$tag" <<<"$tags" \
      || warn "attention : étiquette $tag absente de $repo — à poser avant de fusionner la PR du catalogue : claude plugin tag . --push, dans une copie de $repo à jour de sa branche par défaut ; l'étiquette revient à Soon"
  else warn "attention : étiquettes de $repo non lues — $tags ; l'étiquette $tag est à vérifier avant de fusionner la PR du catalogue"; fi
  out=$(market_write_entry "$c" "$name" "$description" "$repo")
  if [[ -z $out ]]; then say "entrée déjà à jour : $name dans $c"; return 0; fi
  say "$out"
  market_done "$c" "forge.sh market-add $repo" 0 "entrée $name${version:+ $version} de $repo écrite dans $c"
}

# @cmd market-sync <copie du catalogue> — aligne en une passe, dans l'arbre de travail d'une copie ouverte par market-open, la description de chaque entrée et sa ligne du tableau du README sur le plugin.json de son dépôt GitHub ; un nom qui diffère reste un écart, une lecture manquée « non vérifié » ; ne commite rien ; sortie 0 quand tout est lu, 1 sinon
cmd_market_sync() {
  local c mj branch e name repo pj rc pname pdesc out line aligned=0
  local -a entries=() lines=()
  [[ $# == 1 ]] || die "usage : market-sync <copie du catalogue>"
  need jq git gh
  c=$(market_copy "$1") || exit 2
  market_require_open "$c"
  mj=$c/.claude-plugin/marketplace.json
  jq -e '.plugins | arrays' "$mj" >/dev/null 2>&1 || die "marketplace.json de $c sans liste plugins"
  MS_GAPS=0 MS_UNVERIFIED=0
  mapfile -t entries < <(jq -c '.plugins[]' "$mj")
  branch=$(market_branch "$c")
  say "catalogue $MARKET_NAME — $c, branche ${branch:-détachée} : ${#entries[@]} entrée(s) de l'arbre de travail face à leur plugin.json sur GitHub"
  for e in ${entries[@]+"${entries[@]}"}; do
    name=$(jq -r '.name // "" | tostring' <<<"$e")
    repo=$(jq -r 'if (.source | type) == "object" and .source.source == "github" then .source.repo // "" else "" end' <<<"$e")
    if [[ -z $repo ]]; then say "laissée telle quelle : $name — source $(jq -c .source <<<"$e") : pas un dépôt GitHub"; continue; fi
    pj=$(gh_plugin_json "$repo")
    rc=$?
    if ((rc == 1)); then ms_gap "$name — $pj sur la branche par défaut de $repo : rien à aligner"; continue
    elif ((rc)); then ms_unverified "$name — plugin.json de $repo : $pj"; continue; fi
    pname=$(jq -r '.name // "" | tostring' <<<"$pj") pdesc=$(jq -r '.description // "" | tostring' <<<"$pj")
    if [[ $pname != "$name" ]]; then ms_gap "$name — son plugin.json s'appelle « $pname » : entrée laissée telle quelle ; le catalogue liste un plugin sous le nom de son dépôt"; continue; fi
    if [[ -z $pdesc ]]; then ms_gap "$name — plugin.json de $repo sans description : rien à aligner"; continue; fi
    # A source pinned to a ref or a sha is Soon's choice: the writer would drop the pin.
    if [[ $(jq -c '.source | keys' <<<"$e") != '["repo","source"]' ]]; then
      if [[ $(jq -r '.description // "" | tostring' <<<"$e") == "$pdesc" ]]; then ms_ok "$name — description à jour, source épinglée"
      else ms_gap "$name — source épinglée $(jq -c .source <<<"$e") : description à aligner à la main sur « $pdesc »"; fi
      continue
    fi
    out=$(market_write_entry "$c" "$name" "$pdesc" "$repo")
    if [[ -z $out ]]; then ms_ok "$name — description à jour"; continue; fi
    mapfile -t lines <<<"$out"
    if grep -qv 'à la main' <<<"$out"; then
      aligned=$((aligned + 1))
      say "aligné : $name — « $pdesc »"
    fi
    for line in "${lines[@]}"; do
      if [[ $line == *'à la main'* ]]; then ms_gap "$name — $line"; else say "  $line"; fi
    done
  done
  if ((aligned)); then market_done "$c" "forge.sh market-sync" "$(($(ms_count) > 0))" "$aligned description(s) alignée(s) dans $c, $MS_GAPS écart(s), $MS_UNVERIFIED non vérifié(s)"; fi
  say "catalogue $MARKET_NAME : $aligned description(s) alignée(s), $MS_GAPS écart(s), $MS_UNVERIFIED non vérifié(s)"
  (($(ms_count) == 0))
}

# --- Removing or renaming a plugin. renames is the catalogue's history, append-only: a key is
# added, never rewritten nor dropped; Claude Code follows a chain from the oldest name, through the
# keys of renames, to null (the plugin is gone) or to a name of plugins (its successor).

# RENAMES_JQ: the jq definitions both the check and the commands read the chains with.
# chain($r; $seen; $v): the names met from a key, its end last — null, a name outside the keys of
# renames, or the name that closes a cycle. resolves($r; $names; $seen; $v): nothing when the chain
# ends on null or on a name of plugins, else the reason it does not.
# shellcheck disable=SC2016  # jq variables, not shell ones
RENAMES_JQ='
  def chain($r; $seen; $v):
    if ($v | type) == "string" and ($r | has($v)) and ($seen | index($v)) == null
    then chain($r; $seen + [$v]; $r[$v]) else $seen + [$v] end;
  def shown: map(. // "null" | tostring) | join(" → ");
  def resolves($r; $names; $seen; $v):
    if $v == null then empty
    elif ($v | type) != "string" then "valeur \($v | tojson) : ni un nom ni null"
    elif ($r | has($v)) then
      if ($seen | index($v)) != null then "cycle : \($seen + [$v] | shown)"
      else resolves($r; $names; $seen + [$v]; $r[$v]) end
    elif ($names | index($v)) != null then empty
    else "chaîne sans issue : \($seen + [$v] | shown) — « \($v) » : ni une entrée de plugins, ni une clé de renames, ni null" end;'

# market_renames_errors <marketplace.json>: each key of renames whose chain does not resolve the way
# claude plugin validate follows it — a cycle, a dead end, a value that is neither a name nor null —
# one line per key, nothing when every chain resolves.
market_renames_errors() {
  jq -r "$RENAMES_JQ"'
    (.renames // {}) as $r | [.plugins[]?.name] as $names
    | $r | keys_unsorted[] as $k | resolves($r; $names; [$k]; $r[$k]) | "renames.\($k) : \(.)"' "$1" 2>/dev/null \
    || printf "marketplace.json illisible, ou renames qui n'est pas un objet : %s\n" "$1"
}

# market_remove_readme <copy> <name>: the row of the table and the install line of the plugin taken
# out of the README, one line per change.
market_remove_readme() {
  local readme=$1/README.md row install
  [[ -f $readme ]] || return 0
  row="| \`$2\` | " install="claude plugin install $2@$MARKET_NAME --scope user"
  if P=$row awk 'index($0, ENVIRON["P"]) == 1 { found = 1 } END { exit !found }' "$readme"; then
    P=$row rewrite "$readme" 'index($0, ENVIRON["P"]) == 1 { next } { print }'
    say "README : ligne du tableau retirée"
  fi
  if grep -qxF -- "$install" "$readme"; then
    I=$install rewrite "$readme" '$0 == ENVIRON["I"] { next } { print }'
    say "README : ligne d'installation retirée"
  fi
}

# market_readme_mentions <copy> <name>: every other line of the README that still names the plugin
# as a whole word — prose for the skill to read again and edit by hand.
market_readme_mentions() {
  [[ -f $1/README.md ]] || return 0
  grep -nE -- "$(name_pattern "$2")" "$1/README.md" | sed -E 's/^([0-9]+):/à relire : README ligne \1 : /'
}

# @cmd market-remove <copie du catalogue> <nom> [--to <successeur>] [--force-remove] — retire l'entrée d'un plugin du catalogue soon et renvoie son nom, dans renames, vers null ou vers un successeur déjà au catalogue : historique en ajout seul, chaînes vérifiées ; retire sa ligne du tableau et sa ligne d'installation du README, nomme les autres mentions à relire ; --force-remove pose forceRemoveDeletedPlugins ; copie ouverte par market-open ; ne commite rien
cmd_market_remove() {
  local usage c name to='' force=false mj target listed keyed current repo errs saved out mentions forced=''
  local -a done_=()
  usage="usage : market-remove <copie du catalogue> <nom> [--to <successeur>] [--force-remove]"
  (($# >= 2)) || die "$usage"
  c=$1 name=$2
  shift 2
  while (($#)); do
    case $1 in
      --to) [[ -n ${2:-} && $2 != -* ]] || die "$usage"; to=$2; shift ;;
      --force-remove) force=true ;;
      *) die "$usage" ;;
    esac
    shift
  done
  need jq git
  c=$(market_copy "$c") || exit 2
  market_require_open "$c"
  mj=$c/.claude-plugin/marketplace.json
  jq -e '.plugins | arrays' "$mj" >/dev/null 2>&1 || die "marketplace.json de $c sans liste plugins"
  [[ $to != "$name" ]] || die "« $name » ne se renvoie pas vers lui-même : --to nomme le plugin qui le remplace"
  errs=$(market_renames_errors "$mj")
  [[ -z $errs ]] || die "renames ne se résout déjà pas dans $c — $(joined <<<"$errs") ; à corriger à la main avant tout retrait"
  target=$(jq -nc --arg t "$to" 'if $t == "" then null else $t end')
  listed=$(jq --arg n "$name" '[.plugins[].name] | index($n) != null' "$mj")
  keyed=$(jq --arg n "$name" '(.renames // {}) | has($n)' "$mj")
  current=$(jq -c --arg n "$name" '(.renames // {})[$n]' "$mj")
  [[ $listed == true || $keyed == true ]] || die "« $name » n'est ni une entrée du catalogue ni un nom de renames : rien à retirer"
  if [[ -n $to ]]; then
    jq -e --arg s "$to" '[.plugins[].name] | index($s) != null' "$mj" >/dev/null \
      || die "le successeur « $to » n'est pas une entrée du catalogue : forge.sh market-add $c $OWNER/$to d'abord, puis le retrait"
    jq -e --arg s "$to" '(.renames // {}) | has($s) | not' "$mj" >/dev/null \
      || die "le successeur « $to » est aussi une clé de renames, vers $(jq -r --arg s "$to" '.renames[$s] // "null"' "$mj") : Claude Code suivrait la chaîne au-delà de lui — renames est à corriger à la main d'abord"
  fi
  [[ $keyed != true || $current == "$target" ]] \
    || die "« $name » est déjà renvoyé vers $(jq -r 'if . == null then "null" else "« \(.) »" end' <<<"$current") dans renames : l'historique de renames ne se réécrit pas — une clé s'ajoute, aucune ne change"
  repo=$(jq -r --arg n "$name" 'first(.plugins[] | select(.name == $n) | .source | objects | select(.source == "github") | .repo // empty)' "$mj")
  # One edit of marketplace.json, only when something changes: a file already in shape keeps its form.
  [[ $listed != true ]] || done_+=("marketplace.json : entrée $name retirée")
  if [[ $keyed != true ]]; then
    if [[ -n $to ]]; then done_+=("marketplace.json : renames : $name → $to, les postes suivent le renommage")
    else done_+=("marketplace.json : renames : $name → null, retiré du catalogue"); fi
  fi
  [[ $force != true ]] || jq -e '.forceRemoveDeletedPlugins == true' "$mj" >/dev/null \
    || forced="marketplace.json : forceRemoveDeletedPlugins posé — à l'ouverture d'une session, Claude Code désinstalle les plugins du catalogue ni listés ni renommés"
  if ((${#done_[@]})) || [[ -n $forced ]]; then
    saved=$(mktemp) || die "fichier temporaire impossible"
    cat "$mj" >"$saved"
    json_edit "$mj" --arg n "$name" --argjson t "$target" --argjson f "$force" '
      .plugins |= map(select(.name != $n))
      | if (.renames // {}) | has($n) then . else .renames = ((.renames // {}) + {($n): $t}) end
      | if $f then .forceRemoveDeletedPlugins = true else . end'
    errs=$(market_renames_errors "$mj")
    if [[ -n $errs ]]; then
      cat "$saved" >"$mj"
      rm -f "$saved"
      die "le retrait romprait renames — $(joined <<<"$errs") ; marketplace.json remis tel quel"
    fi
    rm -f "$saved"
    # The older names that led to the removed one keep their key: their chain now goes on through it.
    if [[ $keyed != true ]]; then
      while IFS= read -r out; do [[ -z $out ]] || done_+=("marketplace.json : renames gardé : $out"); done < <(
        jq -r --arg n "$name" "$RENAMES_JQ"'
          (.renames // {}) as $r | $r | keys_unsorted[] as $k | select($k != $n)
          | chain($r; [$k]; $r[$k]) | select(index($n) != null) | shown' "$mj")
    fi
    [[ -z $forced ]] || done_+=("$forced")
  fi
  out=$(market_remove_readme "$c" "$name")
  [[ -z $out ]] || done_+=("$out")
  mentions=$(market_readme_mentions "$c" "$name")
  if ((${#done_[@]} == 0)); then
    say "déjà retiré : « $name » n'est plus une entrée et renames le renvoie déjà vers ${to:-null} — rien à changer dans $c"
    [[ -z $mentions ]] || say "$mentions"
    return 0
  fi
  printf '%s\n' "${done_[@]}"
  [[ -z $mentions ]] || say "$mentions"
  market_done "$c" "forge.sh market-remove $name${to:+ --to $to}$([[ $force == true ]] && printf ' --force-remove')" 0 \
    "$name retiré de $c, renvoyé vers ${to:-null} dans renames"
  # A renamed plugin's repository may be the successor's under its old name — GitHub redirects it:
  # its archiving is never suggested.
  if [[ -z $to && -n $repo ]]; then
    say "les gestes de Soon, une fois la PR prête — fusion, archivage de $repo, désinstallation de secours : forge.sh market-commands $c --pr <n> --archive $repo"
  else say "les gestes de Soon, une fois la PR prête — fusion, désinstallations de secours : forge.sh market-commands $c --pr <n>"; fi
}

# @cmd market-commands <copie du catalogue> [--pr <n>]... [--delete-branch <branche>]... [--archive <propriétaire/dépôt>]... — pour le bilan : les commandes exactes de ce qui reste à Soon, dans l'ordre — fusions des PR du catalogue, branches fusionnées à supprimer, archivages, mise à jour d'un poste avec ses désinstallations de secours, vérification ; lit la copie, n'exécute rien
cmd_market_commands() {
  local usage c tree main k end n=0 p
  local -a prs=() branches=() archives=() gone=() moved=()
  usage="usage : market-commands <copie du catalogue> [--pr <n>]... [--delete-branch <branche>]... [--archive <propriétaire/dépôt>]..."
  (($# >= 1)) || die "$usage"
  c=$1
  shift
  while (($#)); do
    case $1 in
      --pr) [[ ${2:-} =~ ^[0-9]+$ ]] || die "--pr attend le numéro d'une pull request du catalogue — $usage"; prs+=("$2"); shift ;;
      --delete-branch)
        [[ -n ${2:-} && $2 != -* ]] || die "$usage"
        [[ $2 != main && $2 != master ]] || die "$2 ne se supprime pas : --delete-branch nomme une branche déjà fusionnée"
        branches+=("$2"); shift ;;
      --archive)
        [[ ${2:-} =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || die "--archive attend un dépôt GitHub, propriétaire/dépôt — $usage"
        [[ $2 != "$MARKET_REPO" ]] || die "$MARKET_REPO est le catalogue lui-même : --archive nomme le dépôt d'un plugin retiré"
        archives+=("$2"); shift ;;
      *) die "$usage" ;;
    esac
    shift
  done
  need jq git
  c=$(market_copy "$c") || exit 2
  tree=$(jq -c . "$c/.claude-plugin/marketplace.json" 2>/dev/null) || die "marketplace.json illisible dans $c"
  for p in ${archives[@]+"${archives[@]}"}; do
    k=$(jq -r --arg r "$p" '[.plugins[]? | select(.source | objects | .source == "github" and ((.repo // "") | ascii_downcase) == ($r | ascii_downcase)) | .name] | join(", ")' <<<"$tree")
    [[ -z $k ]] || die "$p porte encore l'entrée $k du catalogue : il ne s'archive pas"
  done
  # What the branch changes for a machine: the names of renames that origin/main still lists and the
  # working tree no longer does, each chain followed to its end. Read only: git show, no fetch.
  main=$(git -C "$c" show origin/main:.claude-plugin/marketplace.json 2>/dev/null | jq -c . 2>/dev/null)
  while IFS=$'\t' read -r k end; do
    [[ -n $k ]] || continue
    if [[ -z $end ]]; then gone+=("$k"); else moved+=("$k"$'\t'"$end"); fi
  done < <(jq -r --argjson main "${main:-null}" "$RENAMES_JQ"'
    (.renames // {}) as $r | [.plugins[]?.name] as $names
    | ($main | if . == null then null else [.plugins[]?.name] end) as $before
    | $r | keys_unsorted[] as $k
    | select(($names | index($k)) == null and ($before == null or ($before | index($k)) != null))
    | [$k, (chain($r; [$k]; $r[$k]) | last // "")] | @tsv' <<<"$tree")
  say "Ce qui reste à Soon, dans cet ordre — ces gestes sont les siens : plugin-forge n'en exécute aucun."
  say ""
  if ((${#prs[@]})); then
    n=$((n + 1))
    say "$n. Relire puis fusionner les pull requests du catalogue, dans cet ordre :"
    for p in "${prs[@]}"; do say "     gh pr merge $p --repo $MARKET_REPO --merge"; done
  fi
  if ((${#branches[@]})); then
    n=$((n + 1))
    say "$n. Supprimer sur GitHub les branches déjà fusionnées, depuis la copie du catalogue :"
    for p in "${branches[@]}"; do say "     git -C $(printf '%q' "$c") push origin --delete $(printf '%q' "$p")"; done
    say "   puis, une fois, pour que GitHub supprime de lui-même la branche d'une PR à sa fusion :"
    say "     gh repo edit $MARKET_REPO --delete-branch-on-merge"
  fi
  if ((${#archives[@]})); then
    n=$((n + 1))
    say "$n. Archiver les dépôts des plugins retirés — réversible : gh repo unarchive <dépôt> ; jamais l'ancien nom d'un dépôt renommé, que GitHub redirige vers le nouveau :"
    for p in "${archives[@]}"; do say "     gh repo archive $p --yes"; done
  fi
  n=$((n + 1))
  say "$n. Sur chaque poste, une fois les fusions faites :"
  say "     claude plugin marketplace update $MARKET_NAME"
  [[ -n $main ]] || say "   origin/main illisible dans $c : les gestes de secours couvrent chaque nom de renames de l'arbre de travail"
  if ((${#gone[@]} + ${#moved[@]})); then
    say "   puis, en secours, si la mise à jour ne l'a pas déjà fait — l'effet de forceRemoveDeletedPlugins sur un nom renvoyé vers null n'est pas documenté clairement :"
    for k in ${gone[@]+"${gone[@]}"}; do say "     claude plugin uninstall $k@$MARKET_NAME --scope user"; done
    for p in ${moved[@]+"${moved[@]}"}; do
      say "     claude plugin install ${p#*$'\t'}@$MARKET_NAME --scope user"
      say "     claude plugin uninstall ${p%%$'\t'*}@$MARKET_NAME --scope user"
    done
  fi
  n=$((n + 1))
  say "$n. Vérifier :"
  say "     claude plugin list"
}
