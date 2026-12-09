# shellcheck shell=bash
# The launcher on the machine, forge.sh atelier-install. The launcher itself is scripts/atelier.sh:
# self-contained, it opens claude in Soon's terminal and changes session in Soon's place. The
# folder of the plugin changes with every update, so Soon never runs that file: this command lays
# a copy of it in the data folder of the machine — beside LECONS.md —, byte for byte. Its version
# is its content: a copy that differs was left by another version of the plugin, and is rewritten.
# In a managed repository it also lays ./atelier, a file of a few lines that goes to its own
# folder and runs the machine's launcher — kept out of git by .git/info/exclude, never by a
# versioned file: the launcher is Soon's tool, not a part of the plugin.
# The alias in Soon's shell configuration is Soon's gesture: the command gives the line, and
# writes nothing outside the data folder and the managed repository it is given.

# The second line of a ./atelier laid here starts with this marker: only such a file is rewritten.
ATELIER_MARKER='# plugin-forge atelier'

# atelier_file: the machine's launcher.
atelier_file() { printf '%s/atelier' "${PLUGIN_FORGE_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/plugin-forge}"; }

# same_content <file> <file>: both are regular files with the same bytes.
same_content() { [[ -f $1 && -f $2 ]] && [[ $(cksum <"$1") == "$(cksum <"$2")" ]]; }

# atelier_state: the machine's launcher — « absent », « à jour » (an executable copy of
# scripts/atelier.sh) or « périmé » (anything else at its place).
atelier_state() {
  local file
  file=$(atelier_file)
  if [[ ! -e $file && ! -L $file ]]; then echo absent
  elif [[ -x $file ]] && same_content "$file" "$FORGE_ROOT/scripts/atelier.sh"; then echo "à jour"
  else echo périmé; fi
}

# atelier_line: the line of forge.sh inventory. It reads, never writes.
atelier_line() {
  local file
  file=$(atelier_file)
  case $(atelier_state) in
    absent) say "lanceur : absent — forge.sh atelier-install le pose ($file)" ;;
    'à jour') say "lanceur : à jour — $file" ;;
    *) say "lanceur : périmé — $file diffère du lanceur de cette version de plugin-forge ; forge.sh atelier-install le réécrit" ;;
  esac
}

# atelier_local: the ./atelier of a managed repository, on stdout. It names no folder of the
# machine: where the machine's launcher lives is read when it runs, as this tool reads it.
atelier_local() {
  cat <<EOF
#!/usr/bin/env bash
$ATELIER_MARKER — laid by \`forge.sh atelier-install\`, kept out of git (.git/info/exclude): opens claude in this folder through the machine's launcher.
launcher="\${PLUGIN_FORGE_HOME:-\${XDG_DATA_HOME:-\$HOME/.local/share}/plugin-forge}/atelier"
[[ -x \$launcher ]] || { echo "atelier : lanceur du poste absent (\$launcher) — forge.sh atelier-install le pose" >&2; exit 2; }
cd "\$(dirname "\${BASH_SOURCE[0]}")" && exec "\$launcher" "\$@"
EOF
}

# atelier_lay <source> <target>: the target becomes an executable copy of the source, written
# whole — a file beside it, then a rename. Says « posé », « déjà à jour » or « réécrit ».
atelier_lay() {
  local source=$1 target=$2 said tmp
  if [[ ! -e $target ]]; then said=posé
  elif [[ -x $target ]] && same_content "$source" "$target"; then
    printf 'déjà à jour'
    return 0
  else said=réécrit; fi
  tmp=$target.$$
  if cp "$source" "$tmp" 2>/dev/null && chmod 755 "$tmp" 2>/dev/null && mv -f "$tmp" "$target" 2>/dev/null; then
    printf '%s' "$said"
    return 0
  fi
  rm -f "$tmp" 2>/dev/null
  return 1
}

# @cmd atelier-install [<dir>] — pose le lanceur du poste : une copie exécutable de scripts/atelier.sh dans le dossier de données de plugin-forge (posé, déjà à jour, ou réécrit quand il diffère) ; avec <dir>, un dépôt géré, pose aussi ./atelier, qui l'appelle depuis ce dossier, et le tient hors de git par .git/info/exclude ; refuse d'écraser un atelier qui n'est pas le sien ou que git suit ; dit comment ouvrir Claude avec et donne la ligne d'alias, qui reste le geste de Soon
cmd_atelier_install() {
  local d='' source="$FORGE_ROOT/scripts/atelier.sh" machine home said='' excluded='' text code exclude
  (($# <= 1)) || die "usage : atelier-install [<dir>]"
  [[ -f $source ]] || die "scripts/atelier.sh introuvable dans $FORGE_ROOT : rien à poser"
  machine=$(atelier_file)
  home=${machine%/*}
  # The refusals first: nothing is laid, the machine's file included.
  if (($#)); then
    d=$(mem_dir "$1") || exit 2
    need git
    if [[ -e $d/atelier || -L $d/atelier ]]; then
      [[ -f $d/atelier && ! -L $d/atelier && $(sed -n 2p "$d/atelier" 2>/dev/null) == "$ATELIER_MARKER"* ]] \
        || die "$d/atelier existe et ne porte pas le marqueur de plugin-forge (« $ATELIER_MARKER », en deuxième ligne) : il n'est pas écrasé — le déplacer, ou lancer le fichier du poste, $machine"
    fi
    ! git -C "$d" ls-files --error-unmatch -- atelier >/dev/null 2>&1 \
      || die "$d/atelier : git le suit — le lanceur du dépôt reste hors de git ; le retirer de l'index (git rm --cached atelier) puis relancer"
  fi
  [[ ! -d $machine ]] || die "$machine est un dossier : le lanceur du poste ne peut pas y être posé"

  mkdir -p "$home" 2>/dev/null || die "dossier de données impossible à créer : $home"
  said=$(atelier_lay "$source" "$machine") || die "lanceur du poste impossible à écrire : $machine"
  say "lanceur du poste : $said — $machine"
  if [[ -n $d ]]; then
    text=$(mktemp) || die "fichier temporaire impossible à créer"
    atelier_local >"$text"
    said=$(atelier_lay "$text" "$d/atelier")
    code=$?
    rm -f "$text"
    ((code == 0)) || die "lanceur du dépôt impossible à écrire : $d/atelier"
    # Out of git, by the repository's own exclusion file — never by a versioned .gitignore.
    if [[ ! -d $d/.git ]]; then excluded="non exclu de git : $d n'a pas de dossier .git — ne pas le commiter"
    elif git -C "$d" check-ignore -q -- atelier 2>/dev/null; then excluded="hors de git : déjà exclu"
    else
      # A last line left without its line break is closed first: the entry starts its own line.
      exclude=$d/.git/info/exclude
      if mkdir -p "$d/.git/info" 2>/dev/null \
        && { [[ ! -s $exclude || -z $(tail -c 1 "$exclude") ]] || printf '\n' >>"$exclude"; } 2>/dev/null \
        && { printf '/atelier\n' >>"$exclude"; } 2>/dev/null; then excluded="hors de git : /atelier ajouté à .git/info/exclude"
      else excluded="non exclu de git : .git/info/exclude impossible à écrire — ne pas le commiter"; fi
    fi
    say "lanceur du dépôt : $said — $d/atelier ($excluded)"
    say "ouvrir Claude avec le lanceur, depuis un terminal, jamais depuis une session : cd $(relay_shown "$d") && ./atelier [options de claude] — ou, de n'importe quel dossier : $(relay_shown "$machine") [options de claude]"
  else
    say "ouvrir Claude avec le lanceur, depuis un terminal, jamais depuis une session, dans le dossier où claude doit s'ouvrir : $(relay_shown "$machine") [options de claude]"
  fi
  say "alias, à écrire par Soon dans la configuration de son shell : alias atelier=$(atelier_quoted "$machine") — plugin-forge n'écrit rien dans la configuration du système"
}

# atelier_quoted <text>: the text between single quotes, as a shell takes it as one word.
atelier_quoted() { printf "'%s'" "${1//\'/\'\\\'\'}"; }
