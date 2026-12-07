# shellcheck shell=bash
# The dated base of platform facts (scripts/facts/facts.json) and its re-audit.
# A fact is acquired only when the documentation of the day states it and, where the validator
# can tell, `claude plugin validate --strict` confirms it. That confirmation is the fact's probe:
# a tiny plugin rebuilt in a temporary directory at each re-audit. No real plugin is read.
# @cmd facts [list | show <id> | check | confirm <id>...] — la base de faits de plateforme : la lister, montrer un fait, contrôler sa forme, dater un fait relu dans la documentation
# @cmd reaudit [--stamp] — relance chaque sonde avec le claude installé, compare les sortes de composants, liste les faits à revérifier ; --stamp date les faits dont la sonde a passé

# FORGE_FACTS replaces the base, for the tests.
facts_file() { printf '%s' "${FORGE_FACTS:-$FORGE_ROOT/scripts/facts/facts.json}"; }
facts_ids() { jq -r '.[].id' "$(facts_file)"; }
# facts_has <id>: 0 when the base holds this fact.
facts_has() { jq -e --arg id "${1:-}" 'any(.[]; .id == $id)' "$(facts_file)" >/dev/null 2>&1; }

# facts_form_errors <file>: one line per defect of form, nothing when the base is well-formed.
facts_form_errors() {
  [[ -f $1 ]] || { echo "base introuvable : $1"; return; }
  jq -r '
    def text: type == "string" and length > 0;
    def inside: text and (startswith("/") | not) and (split("/") | index("..") | not);
    if type != "array" then "la base doit être un tableau JSON de faits"
    elif length == 0 then "la base est un tableau vide : au moins un fait attendu"
    else
      (map(select(type == "object") | .id) | group_by(.) | .[] | select(length > 1) | "id en double : \(.[0])"),
      (to_entries[] | .value as $f | "fait n°\(.key + 1)" as $n
       | if ($f | type) != "object" then "\($n) : un objet attendu"
         else (($f.id // $n) | tostring) as $who
         | (if ($f.id | type == "string" and test("^[a-z0-9]+(-[a-z0-9]+)*$")) then empty
            else "\($who) : id hors kebab-case" end),
           (if ($f.statement | text) then empty else "\($who) : statement absent, une phrase attendue" end),
           (if ($f.claude_version | type == "string" and test("^[0-9]+\\.[0-9]+\\.[0-9]+$")) then empty
            else "\($who) : claude_version mal formée, X.Y.Z attendu" end),
           (if ($f.date | type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")) then empty
            else "\($who) : date mal formée, AAAA-MM-JJ attendu" end),
           (if ($f.status == "verified" or $f.status == "to-verify") then empty
            else "\($who) : status inconnu, verified ou to-verify attendu" end),
           (if ($f.source | text | not) then "\($who) : source absente"
            elif $f.status == "verified" and ($f.source | startswith("https://code.claude.com/docs/en/") | not)
            then "\($who) : source hors de la documentation, https://code.claude.com/docs/en/… attendu pour un fait verified"
            else empty end),
           (if ($f | has("probe") | not) then empty
            elif ($f.probe | type) != "object" then "\($who) : probe, un objet attendu"
            else $f.probe as $p
            | (if ($p.files | type == "object" and length > 0) then
                 ($p.files | to_entries[]
                  | if (.key | inside | not) then "\($who) : chemin de sonde hors du dossier : \(.key)"
                    elif (.value | type) != "string" then "\($who) : contenu de sonde non textuel : \(.key)"
                    else empty end)
               else "\($who) : probe.files absent, au moins un fichier attendu" end),
              (if ($p.command == "validate" or $p.command == "validate-json" or $p.command == "details") then empty
               else "\($who) : probe.command inconnue, validate, validate-json ou details attendu" end),
              (if ($p | has("target") | not) or ($p.target | inside) then empty
               else "\($who) : chemin de sonde hors du dossier : target" end),
              (if ($p.expect.exit | type == "number" and (. == 0 or . == 1 or . == 2)) then empty
               else "\($who) : probe.expect.exit absent, 0, 1 ou 2 attendu" end),
              (if ($p.expect | type == "object" and has("match") and (.match | text | not))
               then "\($who) : probe.expect.match vide" else empty end),
              (if ($p.expect | type == "object" and has("jq")) and (($p.expect.jq | text | not) or $p.command != "validate-json")
               then "\($who) : probe.expect.jq ne vaut que pour validate-json, filtre non vide" else empty end)
            end)
         end),
      (map(select(type == "object" and .id == "validator-provides-keys")) as $kinds
       | if ($kinds | length) == 0 then "validator-provides-keys absent : le fait qui liste les sortes de composants"
         elif ($kinds[0].values | type == "array" and length > 0 and all(.[]; type == "string")) | not
         then "validator-provides-keys : values absent, la liste des clés de provides attendue"
         elif $kinds[0].probe.command != "validate-json"
         then "validator-provides-keys : une sonde validate-json attendue"
         else empty end)
    end' "$1" 2>/dev/null || echo "base illisible, JSON invalide : $1"
}

# facts_stamp <file> <version> <date> <id...>: the version and date of these facts.
facts_stamp() {
  local file=$1 version=$2 date=$3 ids tmp
  shift 3
  ids=$(printf '%s\n' "$@" | jq -R . | jq -sc .)
  tmp=$(mktemp) || die "fichier temporaire impossible"
  if jq --argjson ids "$ids" --arg v "$version" --arg d "$date" \
    'map(if (.id as $id | $ids | index($id)) then .claude_version = $v | .date = $d else . end)' "$file" >"$tmp"; then
    cat "$tmp" >"$file"
  fi
  rm -f "$tmp"
}

cmd_facts() {
  local file action=${1:-list} errors id version
  need jq
  file=$(facts_file)
  [[ $# -gt 0 ]] && shift
  case $action in
    check)
      errors=$(facts_form_errors "$file")
      if [[ -n $errors ]]; then
        say "base de faits mal formée : $file"
        sed 's/^/  - /' <<<"$errors"
        return 1
      fi
      say "base de faits bien formée : $(jq 'length' "$file") faits, $(jq 'map(select(.probe)) | length' "$file") sondes"
      ;;
    list)
      jq -r '.[] | "\(.id) [\(if .probe then "sonde" else "doc" end)] \(.status) \(.claude_version) — \(.statement)"' "$file" \
        || die "base de faits illisible : $file"
      ;;
    show)
      facts_has "${1:-}" || die "fait inconnu : ${1:-(aucun)} — forge.sh facts list"
      jq -r --arg id "$1" '.[] | select(.id == $id)
        | "\(.id)", "  énoncé : \(.statement)", "  statut : \(.status)",
          "  relevé : Claude Code \(.claude_version), \(.date)", "  source : \(.source)",
          (if .values then "  valeurs : \(.values | join(", "))" else empty end),
          (if .probe then
             "  sonde : \(.probe.command) \(.probe.target // "."), sortie \(.probe.expect.exit) attendue"
               + (if .probe.expect.match then ", texte « \(.probe.expect.match) »" else "" end)
               + (if .probe.expect.jq then ", filtre jq « \(.probe.expect.jq) »" else "" end),
             "  fichiers de la sonde : \(.probe.files | keys_unsorted | join(", "))"
           else "  sonde : aucune, le validateur ne voit pas ce fait ; la documentation fait foi" end)' "$file"
      ;;
    confirm)
      [[ $# -gt 0 ]] || die "usage : forge.sh facts confirm <id>... — après avoir relu la source de chaque fait"
      for id in "$@"; do
        facts_has "$id" || die "fait inconnu : $id — forge.sh facts list"
      done
      version=$(claude_version)
      [[ -n $version ]] || die "claude est introuvable dans le PATH : la version à inscrire est inconnue"
      facts_stamp "$file" "$version" "$(today)" "$@"
      say "daté Claude Code $version, $(today) : $*"
      ;;
    *) die "usage : forge.sh facts [list | show <id> | check | confirm <id>...]" ;;
  esac
}

# version_lt <a> <b>: 0 when version a is older than version b.
version_lt() {
  local -a a b
  local i
  IFS=. read -ra a <<<"$1"
  IFS=. read -ra b <<<"$2"
  for i in 0 1 2; do
    ((10#${a[i]:-0} < 10#${b[i]:-0})) && return 0
    ((10#${a[i]:-0} > 10#${b[i]:-0})) && return 1
  done
  return 1
}

# probe_build <facts file> <work dir>: every probe's plugin under <work>/<id>/.
probe_build() {
  local id path content
  while IFS=$'\t' read -r id path content; do
    mkdir -p "$2/$id/$(dirname "$path")"
    base64 -d <<<"$content" >"$2/$id/$path"
    case $path in bin/* | scripts/* | *.sh) chmod +x "$2/$id/$path" ;; esac
  done < <(jq -r '.[] | select(.probe) | .id as $id | .probe.files | to_entries[]
                  | [$id, .key, (.value | @base64)] | @tsv' "$1")
}

# probe_run <work dir> <id> <command> <target>: stdout, stderr and exit code kept under <work>.
probe_run() {
  local dir="$1/$2" name
  case $3 in
    validate) (cd "$dir" && claude plugin validate "$4" --strict) >"$1/$2.out" 2>"$1/$2.err" ;;
    validate-json) (cd "$dir" && claude plugin validate "$4" --strict --json) >"$1/$2.out" 2>"$1/$2.err" ;;
    details)
      name=$(jq -r '.name // empty' "$dir/.claude-plugin/plugin.json" 2>/dev/null)
      (cd "$dir" && claude --plugin-dir . plugin details "$name") >"$1/$2.out" 2>"$1/$2.err"
      ;;
  esac
  echo $? >"$1/$2.rc"
}

cmd_reaudit() {
  local file stamp=0 errors installed work jobs running=0 id command target
  local expected match filter rc output got line known
  local probes=0 gaps=0 recheck=0 kinds_gap=0
  local -a passed=() confirmed=()
  need jq
  case ${1:-} in
    --stamp) stamp=1 ;;
    "") ;;
    *) die "usage : forge.sh reaudit [--stamp]" ;;
  esac
  file=$(facts_file)
  errors=$(facts_form_errors "$file")
  [[ -z $errors ]] || die "base de faits mal formée, aucune sonde lancée : $(head -n 1 <<<"$errors") — forge.sh facts check"
  installed=$(claude_version)
  if [[ -z $installed ]]; then
    warn "bloqué : claude est introuvable dans le PATH ; le ré-audit relance chaque sonde avec claude plugin validate, rien n'est vérifié"
    exit 2
  fi
  say "ré-audit des faits de plateforme — Claude Code $installed, $(today)"

  work=$(mktemp -d) || die "dossier temporaire impossible"
  # shellcheck disable=SC2064
  trap "rm -rf '$work'" EXIT
  probe_build "$file" "$work"
  jobs=${FORGE_JOBS:-$(nproc 2>/dev/null || echo 4)}
  [[ $jobs =~ ^[1-9][0-9]*$ ]] || jobs=4
  while IFS=$'\t' read -r id command target; do
    probe_run "$work" "$id" "$command" "$target" &
    running=$((running + 1))
    if ((running >= jobs)); then
      wait -n
      running=$((running - 1))
    fi
  done < <(jq -r '.[] | select(.probe) | [.id, .probe.command, (.probe.target // ".")] | @tsv' "$file")
  wait

  # The verdicts, in the order of the base.
  while IFS=$'\t' read -r id expected match filter; do
    probes=$((probes + 1))
    # The leading "=" keeps an empty field from vanishing: read merges consecutive tabs.
    match=$(base64 -d <<<"${match#=}")
    filter=$(base64 -d <<<"${filter#=}")
    rc=$(cat "$work/$id.rc" 2>/dev/null)
    output=$(cat "$work/$id.out" "$work/$id.err" 2>/dev/null)
    got=""
    [[ $rc == "$expected" ]] || got="sortie ${rc:-inconnue}"
    if [[ -n $match ]] && ! grep -Eq -- "$match" <<<"$output" 2>/dev/null; then
      got="${got:+$got, }texte « $match » absent"
    fi
    if [[ -n $filter ]] && ! jq -e "$filter" "$work/$id.out" >/dev/null 2>&1; then
      got="${got:+$got, }filtre jq « $filter » faux"
    fi
    if [[ -z $got ]]; then
      say "ok $id"
      passed+=("$id")
    else
      gaps=$((gaps + 1))
      line=$(grep -E 'Validation (passed|failed)|Unexpected error|not found' <<<"$output" | tail -n 1)
      say "ÉCART $id : attendu sortie $expected${match:+ et le texte « $match »}${filter:+ et le filtre jq vrai}, obtenu ${got}${line:+ — ${line:0:200}}"
    fi
  done < <(jq -r '.[] | select(.probe)
                  | [.id, .probe.expect.exit, "=" + (.probe.expect.match // "" | @base64),
                     "=" + (.probe.expect.jq // "" | @base64)]
                  | @tsv' "$file")

  # The kinds of components the validator declares, against the kinds the model covers.
  known=$(jq -c '.[] | select(.id == "validator-provides-keys") | .values' "$file")
  if ! jq -e '.provides | type == "object"' "$work/validator-provides-keys.out" >/dev/null 2>&1; then
    gaps=$((gaps + 1))
    say "ÉCART validator-provides-keys : la sortie --json du validateur ne porte plus d'objet « provides »"
  else
    while IFS= read -r line; do
      [[ -n $line ]] || continue
      gaps=$((gaps + 1))
      kinds_gap=1
      say "ÉCART validator-provides-keys : $line"
    done < <(jq -r --argjson known "$known" '(.provides | keys_unsorted) as $now
        | (($now - $known)[] | "nouvelle sorte de composant « \(.) », que le modèle ne couvre pas"),
          (($known - $now)[] | "le validateur ne déclare plus la sorte « \(.) », que le modèle couvre")' \
      "$work/validator-provides-keys.out")
  fi

  # What no probe can confirm: read the source again.
  while IFS=$'\t' read -r id expected line target; do
    if [[ $expected == to-verify ]]; then
      recheck=$((recheck + 1))
      say "à revérifier $id : $target — non confirmé par la documentation du jour, relevé Claude Code $line"
    elif version_lt "$line" "$installed"; then
      recheck=$((recheck + 1))
      say "à revérifier $id : $target — relevé Claude Code $line, sans sonde"
    fi
  done < <(jq -r '.[] | select(.status == "to-verify" or (has("probe") | not))
                  | [.id, .status, .claude_version, .source] | @tsv' "$file")

  if ((stamp)); then
    # A fact in gap keeps its date: the list of kinds is not confirmed while a kind differs.
    for id in ${passed[@]+"${passed[@]}"}; do
      [[ $id == validator-provides-keys && $kinds_gap == 1 ]] || confirmed+=("$id")
    done
    if ((${#confirmed[@]} > 0)); then
      facts_stamp "$file" "$installed" "$(today)" "${confirmed[@]}"
      say "daté Claude Code $installed, $(today) : ${#confirmed[@]} fait(s) dont la sonde a passé"
    fi
  fi
  say "bilan : $probes sonde(s), ${#passed[@]} ok, $gaps écart(s), $recheck fait(s) à revérifier — Claude Code $installed"
  ((gaps == 0)) || return 1
}
