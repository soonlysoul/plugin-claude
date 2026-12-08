# shellcheck shell=bash
# The transverse lessons, LECONS.md: one file for every plugin of Soon, outside the plugin and
# its cache, so it survives updates and uninstalls. Read at the inventory, completed at the bilan.

lessons_file() { printf '%s/LECONS.md' "${PLUGIN_FORGE_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/plugin-forge}"; }

LESSON_SECTIONS=('Faits de plateforme' 'Pièges' 'Préférences de Soon' 'Contre le modèle')

lessons_init() {
  local f
  f=$(lessons_file)
  [[ -f $f ]] && return
  mkdir -p "$(dirname "$f")" || die "dossier des leçons impossible à créer : $(dirname "$f")"
  cat >"$f" <<'HEAD'
# Leçons — plugin-forge

Leçons transverses, partagées par tous les plugins de Soon : lues à l'inventaire, complétées au bilan. Une leçon qui contredit le modèle est proposée au bilan comme une évolution de plugin-forge, jamais appliquée directement.

## Faits de plateforme

## Pièges

## Préférences de Soon

## Contre le modèle
HEAD
}

# lessons_count: « faits de plateforme : N, pièges : N, … », zeros when the file is missing.
lessons_count() {
  local f section out=''
  f=$(lessons_file)
  for section in "${LESSON_SECTIONS[@]}"; do
    out+="${out:+, }$(tr '[:upper:]' '[:lower:]' <<<"${section% de Soon}") : $(S="## $section" awk '
      /^## / { inside = ($0 == ENVIRON["S"]) } inside && /^- / { n++ } END { print n + 0 }' "$f" 2>/dev/null || echo 0)"
  done
  printf '%s' "$out"
}

# lessons_errors: the lines of LECONS.md that are neither a heading, the header nor a dated lesson.
lessons_errors() {
  local f section
  f=$(lessons_file)
  [[ -f $f ]] || return 0
  for section in "${LESSON_SECTIONS[@]}"; do
    grep -qxF "## $section" "$f" || echo "LECONS.md : section « ## $section » absente"
  done
  awk 'NR > 4 && $0 != "" && $0 !~ /^## / && $0 !~ /^- [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [|] .+/ {
         printf "LECONS.md:%d : leçon hors forme — « - AAAA-MM-JJ | … »\n", NR }' "$f"
}

# @cmd lessons <path|show|count|check|add> — les leçons transverses LECONS.md ; add <fait|piège|préférence|contre-modèle> <texte> [--version v] [--source s] [--plugin p] [--règle M]
cmd_lessons() {
  local action=${1:-show} f kind text version='' source='' plugin='' rule='' line section errors
  f=$(lessons_file)
  case $action in
    path) say "$f" ;;
    show) if [[ -s $f ]]; then cat "$f"; else say "aucune leçon pour l'instant ($f)"; fi ;;
    count) say "$(lessons_count)" ;;
    check)
      errors=$(lessons_errors)
      [[ -z $errors ]] || { say "$errors"; return 1; }
      say "leçons en forme" ;;
    add)
      kind=${2:-} text=$(one_line "${3:-}")
      [[ -n $text ]] || die "usage : lessons add <fait|piège|préférence|contre-modèle> <texte> [options]"
      shift 3
      while (($#)); do
        case $1 in
          --version) version=${2:-} ;; --source) source=$(one_line "${2:-}") ;;
          --plugin) plugin=${2:-} ;; --règle) rule=${2:-} ;;
          *) die "option « $1 » inconnue" ;;
        esac
        shift 2 || die "option $1 sans valeur"
      done
      ! grep -qE -- "$MF_SECRETS" <<<"$text $source" || die "la leçon porte un identifiant en clair : aucun secret dans la mémoire"
      case $kind in
        fait)
          [[ -n $source ]] || die "un fait de plateforme se note avec sa source : --source <page de doc ou sonde>"
          [[ -n $version ]] || version=$(claude_version)
          section='Faits de plateforme' line="- $(today) | Claude Code ${version:-version inconnue} | $source | $text" ;;
        piège) section='Pièges' line="- $(today) | ${plugin:-tous} | $text" ;;
        préférence) section='Préférences de Soon' line="- $(today) | $text" ;;
        contre-modèle)
          [[ -n $rule ]] || die "une leçon contre le modèle nomme la règle qu'elle contredit : --règle <M…>"
          section='Contre le modèle' line="- $(today) | $rule | $text — à proposer au bilan comme évolution de plugin-forge, jamais appliquée directement" ;;
        *) die "sorte « $kind » inconnue — fait, piège, préférence ou contre-modèle" ;;
      esac
      lessons_init
      if grep -qF -- "| $text" "$f"; then say "leçon déjà notée"; return 0; fi
      section_append "$f" "$section" "$line"
      say "leçon notée dans $f" ;;
    *) die "usage : lessons <path|show|count|check|add>" ;;
  esac
}
