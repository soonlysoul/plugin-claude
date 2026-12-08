# shellcheck shell=bash
# Catalogue: the marketplace soon as a work of its own — adding, aligning, removing or renaming
# its entries. The catalogue is no plugin: its memory lives in plugin-forge's data folder
# (market_home), and a git copy of soonlysoul/claude-plugins opens to the work only under the valid
# approval of that catalogue plan, with the marker the guard reads (PUBLICATION_MARK, release.sh).
# Nothing here commits, pushes or merges: the changes leave by a branch and a pull request; the
# merges are Soon's.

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
