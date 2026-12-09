# shellcheck shell=bash
# Form of the memory files under docs/memoire/. Standalone (bash, grep, sed, awk): every plugin
# of the model carries this file, so its suite checks its memory without plugin-forge.
# memory_form_errors <plugin dir>: one line per error, nothing when the memory is well-formed.

MF_DATE='[0-9]{4}-[0-9]{2}-[0-9]{2}'
# The modes of a memory: a plugin is created, modified, published or re-audited; the catalogue
# soon, which is no plugin, keeps a memory of its own in mode catalogue.
MF_MODES='créer|modifier|publier|réauditer|catalogue'
# Credentials written in clear: a private key, GitHub, Anthropic, OpenAI, AWS and Slack tokens.
MF_SECRETS='-----BEGIN [A-Z ]*PRIVATE KEY-----|gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{32,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}'
MF_EMAIL='[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+'
MF_EMAIL_ALLOWED='@(example\.|[a-z.]*noreply\.|anthropic\.com$)|\.invalid$'

# _mf_title <file> <word>: the first line is « # <word> — <name> ».
_mf_title() {
  [[ $(head -n 1 "$1") == "# $2 — "?* ]] || echo "${1##*/} : première ligne « # $2 — <nom> » attendue"
}
# _mf_key <file> <key> <ERE of the value>
_mf_key() {
  grep -qE "^- $2 : ($3)\$" "$1" || echo "${1##*/} : ligne « - $2 : … » absente ou hors forme"
}
# _mf_sections <file> <section...>: each present, in this order.
_mf_sections() {
  local file=$1 last=0 line section
  shift
  for section in "$@"; do
    line=$(grep -nxF "## $section" "$file" | head -n 1 | cut -d: -f1)
    if [[ -z $line ]]; then echo "${file##*/} : section « ## $section » absente"
    elif ((line < last)); then echo "${file##*/} : section « ## $section » hors de l'ordre attendu"
    else last=$line; fi
  done
}
# _mf_blocks <file> <label> <heading prefix> <key...>: every block opened by the heading carries
# the keys, in this order. With <section>, only headings under « ## <section> » count.
_mf_blocks() {
  local file=$1 label=$2 heading=$3
  shift 3
  awk -v name="${file##*/}" -v label="$label" -v heading="$heading" -v keylist="$*" '
    function close_block() { if (want <= count) printf "%s : %s sans ligne « - %s : … »\n", name, block, keys[want] }
    BEGIN { count = split(keylist, keys, "|"); want = count + 1 }
    index($0, "## ") == 1 && heading != "## " { close_block(); want = count + 1; next }
    index($0, heading) == 1 { close_block(); n++; want = 1; block = label " " n; next }
    /^- / && want <= count {
      if (index($0, "- " keys[want] " : ") != 1) {
        printf "%s : %s, ligne « - %s : … » attendue, trouvé « %s »\n", name, block, keys[want], $0
        want = count + 1
      } else want++
    }
    END { close_block() }
  ' "$file"
}

_mf_etat() {
  local f=$1 n
  [[ -f $f ]] || { echo "ETAT.md absent"; return; }
  _mf_title "$f" État
  n=$(wc -l <"$f")
  ((n <= 40)) || echo "ETAT.md : $n lignes, 40 au plus"
  _mf_key "$f" mode "$MF_MODES"
  _mf_key "$f" phase 'inventaire|interview|plan|accord|travail|bilan|terminé'
  _mf_key "$f" 'étape suivante' '.+'
  _mf_key "$f" 'dernière vérification verte' '.+'
  _mf_key "$f" 'mis à jour' "$MF_DATE"
  _mf_sections "$f" 'Blocages ouverts' 'Hypothèses à confirmer'
}

_mf_cadrage() {
  local f=$1
  [[ -f $f ]] || { echo "CADRAGE.md absent"; return; }
  _mf_title "$f" Cadrage
  _mf_sections "$f" Besoin Utilisateurs Périmètre Hors-périmètre 'Critères de succès' Composants Langue Contraintes
  grep -nE '^- ' "$f" | grep -vE "^[0-9]+:- [^:]+ : (à demander|.+ — \[(dit|proposé|hypothèse)\] $MF_DATE)\$" \
    | sed -E 's/^([0-9]+):.*/CADRAGE.md:\1 : ligne hors forme — « - clé : valeur — [dit|proposé|hypothèse] AAAA-MM-JJ » ou « - clé : à demander »/'
  grep -E '^- ' "$f" | sed -E 's/^- ([^:]+) : .*/\1/' | sort | uniq -d | sed 's/.*/CADRAGE.md : clé en double : &/'
}

_mf_plan() {
  local f=$1 accord numbers
  [[ -f $f ]] || { echo "PLAN.md absent"; return; }
  _mf_title "$f" Plan
  _mf_sections "$f" Accord Étapes 'Hypothèses et risques' 'Gestes sortants' "Écarts après l'accord"
  accord=$(awk '/^## / { inside = ($0 == "## Accord") } inside && /^- / { print; exit }' "$f")
  [[ $accord == '- en attente' ]] || grep -qE "^- accord : « Oui » — ${MF_DATE}T[0-9:]{8}Z — cadrage [0-9a-f]{40}\$" <<<"$accord" \
    || echo "PLAN.md : ligne d'accord hors forme — « - en attente » ou « - accord : « Oui » — <date ISO> — cadrage <empreinte> »"
  numbers=$(grep -E '^### ' "$f" | sed -E 's/^### ([0-9]+)\. .+$/\1/')
  if [[ -n $numbers && $numbers != "$(seq 1 "$(grep -cE '^### ' "$f")")" ]]; then
    echo "PLAN.md : étapes à titrer « ### <n>. <titre> », numérotées de 1 en 1"
  fi
  [[ -n $numbers || $accord == '- en attente' ]] || echo "PLAN.md : accord donné sur un plan sans étape"
  _mf_blocks "$f" étape '### ' 'but|fichiers|test|vérification|commit|statut'
  grep -nE '^- statut : ' "$f" | grep -vE '^[0-9]+:- statut : (à faire|en cours|fait|bloqué — .+)$' \
    | sed -E 's/^([0-9]+):.*/PLAN.md:\1 : statut hors forme — à faire, en cours, fait ou « bloqué — raison »/'
}

_mf_decisions() {
  local f=$1
  [[ -f $f ]] || { echo "DECISIONS.md absent"; return; }
  _mf_title "$f" Décisions
  grep -nE '^## ' "$f" | grep -vE "^[0-9]+:## $MF_DATE — .+" \
    | sed -E 's/^([0-9]+):.*/DECISIONS.md:\1 : titre hors forme — « ## AAAA-MM-JJ — question »/'
  _mf_blocks "$f" décision '## ' 'choix|alternatives écartées|raison|tranché par|révisable'
}

_mf_journal() {
  local f=$1 n
  [[ -f $f ]] || { echo "JOURNAL.md absent"; return; }
  _mf_title "$f" Journal
  n=$(wc -l <"$f")
  ((n <= 300)) || echo "JOURNAL.md : $n lignes, 300 au plus — à compacter en un résumé daté"
  awk -F ' [|] ' '
    /^[0-9]/ {
      if (NF != 5 || $1 !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ || $4 !~ /^(-|[0-9]+)$/)
        printf "JOURNAL.md:%d : fait hors forme — « date | étape | commande | code | ligne décisive »\n", NR
      next
    }
    NR > 4 && $0 != "" && $0 !~ /^(## Résumé au |- )/ { printf "JOURNAL.md:%d : ligne hors forme — un fait, un résumé daté ou sa puce\n", NR }
  ' "$f"
}

_mf_audit() {
  local f=$1
  _mf_title "$f" Audit
  _mf_key "$f" date "$MF_DATE"
  _mf_key "$f" origine 'Soon|tiers — .+'
  _mf_key "$f" "licence d'origine" '.+'
  _mf_sections "$f" 'État trouvé' 'Écarts au modèle' 'Mémoire importée'
}

memory_form_errors() {
  local m=$1/docs/memoire
  [[ -d $m ]] || { echo "docs/memoire/ absent"; return; }
  _mf_etat "$m/ETAT.md"
  _mf_cadrage "$m/CADRAGE.md"
  _mf_plan "$m/PLAN.md"
  _mf_decisions "$m/DECISIONS.md"
  _mf_journal "$m/JOURNAL.md"
  [[ ! -f $m/AUDIT.md ]] || _mf_audit "$m/AUDIT.md"
  # The line number only: a credential is never copied into a report.
  grep -rnIE -- "$MF_SECRETS" "$m" 2>/dev/null | cut -d: -f1,2 | sed "s#^$m/##; s/\$/ : identifiant en clair dans la mémoire/"
  grep -rnIoE -- "$MF_EMAIL" "$m" 2>/dev/null | grep -vE "$MF_EMAIL_ALLOWED" | cut -d: -f1,2 | sort -u \
    | sed "s#^$m/##; s/\$/ : adresse e-mail dans la mémoire/"
}
