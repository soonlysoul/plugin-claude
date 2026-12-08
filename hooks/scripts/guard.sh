#!/usr/bin/env bash
# guard — PreToolUse hook for Bash, Edit, Write, NotebookEdit and AskUserQuestion.
# In a managed repository (docs/memoire/ at or above the folder a call works in) and in a copy of
# the marketplace soon (.claude-plugin/marketplace.json named "soon"), it refuses the gestures that
# stay Soon's: a merge, a push on main, a forced push or a deleted reference, a rewritten history,
# a tag or a release, a deleted repository, a change of the marketplace outside a publication
# (no .git/plugin-forge-publication marker), and an AskUserQuestion whose answer Claude filled in.
# In a managed repository, an outgoing gesture (a push, a pull request, a repository created) also
# waits for Soon's approval, the line accord.sh writes in docs/memoire/PLAN.md; Claude may not
# write that line itself. Once ETAT.md says the work has begun, a commit waits for it too: a
# session that could not ask works on hypotheses and commits nothing.
# Only what runs is judged: the command is split into the simple commands the shell would run; a
# quoted text, a comment and the body of a heredoc are data; $(…), `…`, <(…), bash -c and eval are
# judged in turn; cd and git -C move the folder that decides the context. A variable is not
# expanded: a push to "$branch" is judged on the current branch.
# Installed for the account, it sees every call of every session: outside its context it is inert,
# on bash builtins alone (no jq, no subprocess). It stops a gesture typed by mistake, not a
# determined bypass: a script that pushes, a heredoc fed to a shell, an alias are not followed.
# Fail-closed in its context: exit 2 blocks, the reason on stderr, on a rule as on an error (jq
# missing, unreadable input); hooks.json sets "onFailure": "block". Without jq, a command that
# leaves a folder outside the context (cd, git -C) is not followed.
LC_ALL=C
IFS= read -r -d '' input || true

# json_string <name> <key>: <name> set to the string value of the first "<key>" of the input, by
# bash alone. A quote inside a JSON string is escaped: "<key>" followed by a colon is a key.
json_string() {
  local re="\"$2\"[[:space:]]*:[[:space:]]*\"((\\\\.|[^\"\\\\])*)\"" value
  [[ $input =~ $re ]] || return 1
  value=${BASH_REMATCH[1]//\\\"/\"}
  printf -v "$1" '%b' "${value//\\\//\/}"
}

# context <dir>: CTX set to market (a copy of the marketplace soon), market-open (the same, a
# publication under way) or managed, for the nearest folder at or above <dir> that is one; ROOT
# is that folder.
context() {
  local dir=$1 text
  CTX="" ROOT=""
  [[ $dir == /* ]] || return 1
  while [[ -n $dir ]]; do
    if [[ -f $dir/.claude-plugin/marketplace.json ]]; then
      text=""
      IFS= read -r -d '' text <"$dir/.claude-plugin/marketplace.json" || true
      if [[ $text =~ \"name\"[[:space:]]*:[[:space:]]*\"soon\" ]]; then
        CTX=market ROOT=$dir
        [[ -e $dir/.git/plugin-forge-publication ]] && CTX=market-open
        return 0
      fi
    fi
    [[ -d $dir/docs/memoire ]] && { CTX=managed ROOT=$dir; return 0; }
    dir=${dir%/*}
  done
  return 1
}

# deny <gesture> <reason>
deny() {
  printf 'plugin-forge (garde) : refusé — %s. %s\n' "$1" "$2" >&2
  exit 2
}
SOON="Ce geste reste à Soon."
R_FORCE="Un push forcé ou une référence supprimée réécrit un historique publié. $SOON"
R_MAIN="Rien ne se pousse sur main : le travail part sur une branche, puis une PR. $SOON"
R_TAG="Une étiquette ou une release publie une version. $SOON"
R_MERGE="Fusionner une PR est une décision de Soon. $SOON"
R_DELETE="Un dépôt supprimé ou un historique réécrit ne se rattrape pas. $SOON"
R_MARKET="La marketplace soon ne change que pendant une publication (skill release) ou un travail sur le catalogue (skill marketplace), que Soon demande."
R_UNREAD="Dans son contexte, la garde refuse ce qu'elle ne peut pas lire."
R_ACCORD="Un geste sortant, et tout commit une fois le travail commencé, attend le « Oui » de Soon à « Approuver le plan ? », inscrit dans docs/memoire/PLAN.md pour le cadrage actuel (forge.sh accord)."
R_WRITTEN="La ligne d'accord n'est écrite que par le hook, sur la réponse de Soon — ou par Soon lui-même (forge.sh accord-line)."

# need_accord <gesture>: an outgoing gesture leaves a managed repository only once PLAN.md carries
# Soon's approval of the current CADRAGE.md — the line hooks/scripts/accord.sh writes.
need_accord() {
  local memory=$ROOT/docs/memoire line="" hash
  [[ $CTX == managed ]] || return 0
  hash=$(git hash-object "$memory/CADRAGE.md" 2>/dev/null)
  [[ ! -f $memory/PLAN.md ]] || line=$(awk '/^## / { inside = ($0 == "## Accord") } inside && /^- / { print; exit }' "$memory/PLAN.md")
  [[ -n $hash && $line == "- accord : « Oui » — "*" — cadrage $hash" ]] || deny "$1 sans accord valide" "$R_ACCORD"
}

# written_accord <path>: a file tool may not add an approval line to PLAN.md; a line already there,
# repeated as context, is not an addition.
written_accord() {
  local line
  command -v jq >/dev/null || deny "$tool sur PLAN.md, jq est introuvable dans le PATH" "$R_UNREAD"
  while IFS= read -r line; do
    [[ $line == '- accord : « Oui »'* ]] || continue
    grep -qxF -- "$line" "$1" 2>/dev/null || deny "$tool qui écrit une ligne d'accord dans PLAN.md" "$R_WRITTEN"
  done < <(jq -r '.tool_input | (.new_string // .content // .new_source // "")' <<<"$input" 2>/dev/null)
}

# 1. Fast path, bash builtins only: what no rule could refuse goes through at once.
json_string tool tool_name || exit 0
case $tool in
  Edit | Write | NotebookEdit)
    json_string path file_path || json_string path notebook_path || exit 0
    context "${path%/*}" && [[ $CTX == market ]] && deny "$tool sur ${path##*/} dans une copie de la marketplace soon" "$R_MARKET"
    [[ $path == */docs/memoire/PLAN.md && $input == *'accord : '* ]] && written_accord "$path"
    exit 0
    ;;
  AskUserQuestion)
    [[ $input =~ \"answers\"[[:space:]]*:[[:space:]]*\{[[:space:]]*\" ]] || exit 0
    # The approval question is guarded wherever the session runs: its answer becomes the accord.
    [[ $input == *'Approuver le plan ?'* ]] \
      && deny "« Approuver le plan ? » avec une réponse pré-remplie" "Claude ne remplit jamais lui-même la réponse : seul Soon répond."
    json_string cwd cwd && context "$cwd" && [[ $CTX == managed ]] \
      && deny "AskUserQuestion avec une réponse pré-remplie" "Claude ne remplit jamais lui-même la réponse : seul Soon répond."
    exit 0
    ;;
  Bash) ;;
  *) exit 0 ;;
esac
TRIGGERS='push|tag|merge|release|[Dd][Ee][Ll][Ee][Tt][Ee]|filter-|commit|refs|contents|graphql|claude-plugins|gh[[:space:]]|accord :'
ELSEWHERE='(cd|pushd)[[:space:]]|-C|--git-dir|--work-tree|claude-plugins|plugin[[:space:]]+tag|PLAN\.md'
[[ $input =~ $TRIGGERS ]] || exit 0
json_string cwd cwd || cwd=""
context "$cwd" || [[ $input =~ $ELSEWHERE ]] || exit 0

# 2. Slow path: the command, read properly, then judged.
if ! command -v jq >/dev/null; then
  [[ -z $CTX ]] || deny "commande illisible, jq est introuvable dans le PATH" "$R_UNREAD"
  exit 0
fi
if ! fields=$(jq -r '(.cwd // ""), (.tool_input.command // "")' <<<"$input" 2>/dev/null); then
  [[ -z $CTX ]] || deny "entrée du hook illisible, JSON invalide" "$R_UNREAD"
  exit 0
fi
cwd=${fields%%$'\n'*} command=${fields#*$'\n'}
[[ $command =~ $TRIGGERS ]] || exit 0
# The approval line is never typed by a command, quoted or not.
if [[ $command == *'accord : « Oui »'* ]] && { [[ $CTX == managed ]] || [[ $command == *PLAN.md* ]]; }; then
  deny "commande qui écrit une ligne d'accord" "$R_WRITTEN"
fi

# resolve <path> <base>: RESOLVED, the path made absolute against <base>; the hook's own folder
# moves there, which nothing else reads.
resolve() {
  local path=${1/#\~/$HOME}
  [[ $path == /* ]] || path="$2/$path"
  if cd -P -- "$path" 2>/dev/null; then RESOLVED=$PWD; else RESOLVED=$path; fi
}

# git_push <dir> <args...>: a push from a folder of the context.
git_push() {
  local dir=$1 arg remote="" dest
  local -a refs=()
  shift
  [[ $CTX == market ]] && deny "git push dans une copie de la marketplace soon" "$R_MARKET"
  for arg in "$@"; do
    case $arg in
      --force* | --mirror | --delete | --prune | --all | --branches) deny "git push $arg" "$R_FORCE" ;;
      --tags | --follow-tags | tag) deny "git push $arg" "$R_TAG" ;;
      --*) ;;
      -*[fd]*) deny "git push $arg" "$R_FORCE" ;;
      -*) ;;
      +* | :*) deny "git push $arg" "$R_FORCE" ;;
      *) if [[ -z $remote ]]; then remote=$arg; else refs+=("$arg"); fi ;;
    esac
  done
  # Without a refspec, the push sends the current branch where its configuration says.
  if ((${#refs[@]} == 0)); then
    dest=$(git -C "$dir" rev-parse --abbrev-ref '@{push}' 2>/dev/null)
    refs=(HEAD "${dest#*/}")
  fi
  for arg in "${refs[@]}"; do
    dest=${arg##*:}
    # HEAD, or a name only the shell knows ($branch, $(…)): the current branch stands for it.
    if [[ $dest == HEAD || $dest == *\$* ]]; then
      dest=$(git -C "$dir" symbolic-ref --short HEAD 2>/dev/null) || deny "git push sans branche lisible dans $dir" "$R_UNREAD"
    fi
    case ${dest#refs/heads/} in
      main | master) deny "git push sur ${dest#refs/heads/}" "$R_MAIN" ;;
      refs/tags/*) deny "git push $arg" "$R_TAG" ;;
    esac
  done
  need_accord "git push"
}

# judge_git <args...>: a git command; -C, --git-dir and --work-tree name the folder it works in.
judge_git() {
  local target=$dir sub arg
  while (($#)); do
    case $1 in
      -C) resolve "${2-}" "$target"; target=$RESOLVED; shift ;;
      --git-dir=* | --work-tree=*) arg=${1#*=}; resolve "${arg%/.git}" "$target"; target=$RESOLVED ;;
      -c | --git-dir | --work-tree | --namespace) shift ;;
      -*) ;;
      *) break ;;
    esac
    shift
  done
  context "$target" || return 0
  sub=${1-}
  shift
  case $sub in
    push) git_push "$target" "$@" ;;
    filter-branch | filter-repo) deny "git $sub" "$R_DELETE" ;;
    commit)
      [[ $CTX == market ]] && deny "git commit dans une copie de la marketplace soon" "$R_MARKET"
      # Once the work has begun, a session without approval is one that could not ask: it
      # commits nothing, and reaching the report does not lift the rule.
      if [[ $CTX == managed ]] && grep -qE '^- phase : (travail|bilan|terminé)$' "$ROOT/docs/memoire/ETAT.md" 2>/dev/null; then
        need_accord "git commit une fois le travail commencé"
      fi ;;
    tag)
      for arg in "$@"; do
        case $arg in
          -l | --list | -n* | --contains | --no-contains | --points-at | --merged | --no-merged | --sort* | --format* | -v | --verify) return 0 ;;
        esac
      done
      (($# == 0)) || deny "git tag $*" "$R_TAG"
      ;;
  esac
  return 0
}

# judge_gh <args...>: a gh command, in the folder's context or naming the marketplace on GitHub.
judge_gh() {
  local arg prev="" method="" write=0 branch="" named=0 path all=" $* "
  local -a pos=()
  for arg in "$@"; do
    [[ $arg == *soonlysoul/claude-plugins* ]] && named=1
    case $prev in
      -X | --method) method=$arg ;;
      -f | -F | --field | --raw-field) [[ $arg == branch=* ]] && branch=${arg#branch=} ;;
    esac
    if [[ -n $prev ]]; then prev=""; continue; fi
    case $arg in
      -X?*) method=${arg#-X} ;;
      --method=*) method=${arg#*=} ;;
      -f | -F | --field | --raw-field | --input) write=1 prev=$arg ;;
      -[fF]?* | --field=* | --raw-field=* | --input=*) write=1 ;;
      -X | --method | -R | --repo | -H | --header | --hostname | -q | --jq | -t | --template | --cache | -p | --preview) prev=$arg ;;
      -*) ;;
      *) pos+=("$arg") ;;
    esac
  done
  method=${method^^}
  [[ -n $method ]] && { write=1; [[ $method == GET ]] && write=0; }
  context "$dir"
  ((named)) && [[ $CTX != market-open ]] && CTX=market
  [[ -n $CTX ]] || return 0
  case "${pos[0]-} ${pos[1]-}" in
    'pr merge') deny "gh pr merge" "$R_MERGE" ;;
    'repo delete') deny "gh repo delete" "$R_DELETE" ;;
    'release ' | 'release list' | 'release view' | 'release download') ;;
    'release '*) deny "gh release ${pos[1]-}" "$R_TAG" ;;
    'pr create') [[ $CTX == market ]] && deny "gh pr create sur la marketplace soon" "$R_MARKET"; need_accord "gh pr create" ;;
    'repo create') need_accord "gh repo create" ;;
    'api '*)
      ((write)) || return 0
      path=${pos[1]#https://api.github.com}
      path=/${path#/}
      case $path in
        */pulls/*/merge | */merges | */auto_merge) deny "gh api $method $path" "$R_MERGE" ;;
        */releases* | */git/tags* | */git/refs*) deny "gh api $method $path" "$R_TAG" ;;
        */contents/*) [[ ${branch:-main} == main || $branch == master ]] && deny "gh api $method $path sur ${branch:-la branche par défaut}" "$R_MAIN" ;;
        /graphql) [[ ${all,,} =~ mutation.*(merge|deleterepository|createrelease|createref|updateref|deleteref) ]] \
          && deny "gh api graphql (mutation)" "$R_MERGE" ;;
      esac
      [[ $method == DELETE && $path =~ ^/repos/[^/]+/[^/]+/?$ ]] && deny "gh api DELETE $path" "$R_DELETE"
      [[ $CTX == market ]] && deny "gh api en écriture sur la marketplace soon" "$R_MARKET"
      [[ $path =~ /pulls/?$|^/user/repos/?$|^/orgs/[^/]+/repos/?$ ]] && need_accord "gh api $method $path"
      ;;
  esac
  return 0
}

# judge <words...>: one simple command, run in $dir — the folder of the lex that read it.
judge() {
  local name
  while (($#)); do
    case $1 in
      [A-Za-z_]*=*) ;;
      sudo | command | builtin | env | time | nohup | exec | xargs | if | then | else | elif | do | while | until | '{' | '!')
        while [[ ${2-} == -* ]]; do shift; done ;;
      *) break ;;
    esac
    shift
  done
  (($#)) || return 0
  name=${1##*/}
  shift
  case $name in
    cd | pushd)
      while [[ ${1-} == -* ]]; do shift; done
      [[ -n ${1-} ]] && { resolve "$1" "$dir"; dir=$RESOLVED; }
      ;;
    bash | sh | zsh | dash | ksh)
      while (($#)); do
        [[ $1 == -*c* && $1 != --* ]] && { lex "${2-}" "$dir"; break; }
        shift
      done
      ;;
    eval) lex "$*" "$dir" ;;
    git) judge_git "$@" ;;
    gh) judge_gh "$@" ;;
    claude)
      [[ ${1-} == plugin && ${2-} == tag ]] || return 0
      shift 2
      while [[ ${1-} == -* ]]; do shift; done
      resolve "${1:-.}" "$dir"
      context "$RESOLVED" && deny "claude plugin tag" "$R_TAG"
      ;;
  esac
  return 0
}

# The lexer. lex <text> <dir> judges, in order, each simple command the shell would run from <text>.
# scan reads one level of it — the text itself, a subshell, a substitution — and shares with its
# helpers i, the position, w, the word being read, and words, the command being read.
end_word() {
  ((have)) || return 0
  if ((drop)); then drop=0; else words+=("$w"); fi
  w="" have=0
}
end_command() {
  end_word
  drop=0
  ((${#words[@]})) && judge "${words[@]}"
  words=()
}
# heredocs: after a newline, the bodies of the heredocs opened on the line are skipped — data.
# A body without its closing line is not one (1 << 2): it is read as commands.
heredocs() {
  local doc line body rest=${text:i}
  for doc in "${docs[@]}"; do
    body=$rest line=""
    while [[ -n $body && $line != "${doc:1}" ]]; do
      line=${body%%$'\n'*}
      if [[ $body == *$'\n'* ]]; then body=${body#*$'\n'}; else body=""; fi
      while [[ ${doc:0:1} == - && $line == $'\t'* ]]; do line=${line#?}; done
    done
    [[ $line == "${doc:1}" ]] && rest=$body
  done
  docs=()
  i=$((n - ${#rest}))
}
# scan <closer>: up to the <closer> that ends this level — ")", "`", or "" for the end of the text.
# A level has its own folder: a cd in a subshell or a substitution does not leave it.
scan() {
  local closer=$1 dir=$dir c w="" have=0 drop=0
  local -a words=() docs=()
  while ((i < n)); do
    c=${text:i:1}
    ((i++))
    case $c in
      "$closer") break ;;
      ' ' | $'\t' | $'\r') end_word ;;
      $'\n') end_command; ((${#docs[@]})) && heredocs ;;
      \; | \| | \)) end_command ;;
      \() end_command; scan \) ;;
      \&) if [[ ${text:i:1} == \> ]]; then end_word; drop=1; ((i++)); else end_command; fi ;;
      \\) [[ ${text:i:1} == $'\n' ]] || { w+=${text:i:1}; have=1; }; ((i++)) ;;
      \') c=${text:i}; c=${c%%\'*}; w+=$c have=1; ((i += ${#c} + 1)) ;;
      \")
        # Between double quotes, a run of plain text at a time: only \, ` and $ are read.
        have=1
        while ((i < n)); do
          c=${text:i}
          c=${c%%[\"\\\`\$]*}
          w+=$c
          ((i += ${#c} + 1))
          case ${text:i-1:1} in
            \") break ;;
            \\) w+=${text:i:1}; ((i++)) ;;
            \`) scan \`; w+='$()' ;;
            \$) if [[ ${text:i:1} == \( ]]; then ((i++)); scan \); w+='$()'; else w+=\$; fi ;;
          esac
        done
        ;;
      \`) scan \`; w+='$()' have=1 ;;
      \$)
        if [[ ${text:i:1} == \( ]]; then ((i++)); scan \); w+='$()'
        elif [[ ${text:i:1} == \' ]]; then
          # $'…': a backslash escapes the quote.
          while ((++i < n)) && [[ ${text:i:1} != \' ]]; do [[ ${text:i:1} == \\ ]] && ((i++)); w+=${text:i:1}; done
          ((i++))
        else w+=\$; fi
        have=1
        ;;
      \< | \>)
        if [[ ${text:i:1} == \( ]]; then
          ((i++)); scan \); w+='$()' have=1
        elif [[ $c${text:i:2} == '<<<' ]]; then
          end_word; drop=1; ((i += 2))
        elif [[ $c${text:i:1} == '<<' && ${text:i+1} =~ $HEREDOC ]]; then
          # A heredoc: its delimiter, quotes removed; "-" strips the tabs before it.
          end_word
          ((i += 1 + ${#BASH_REMATCH[0]}))
          docs+=("${BASH_REMATCH[1]:-+}${BASH_REMATCH[2]//[\'\"\\]/}")
        else
          # A word of digits before a redirection is a file descriptor; the word after, its target.
          [[ $w =~ ^[0-9]+$ ]] && w="" have=0
          end_word
          drop=1
          while [[ ${text:i:1} == [\<\>\&\|] ]]; do ((i++)); done
        fi
        ;;
      '#') if ((have)); then w+=$c; else while ((i < n)) && [[ ${text:i:1} != $'\n' ]]; do ((i++)); done; fi ;;
      *)
        # A run of plain text at a time: a substring of a long text is slow, character by character.
        c=${text:i-1}
        c=${c%%["$SPECIAL"]*}
        w+=$c have=1
        ((i += ${#c} - 1))
        ;;
    esac
  done
  end_command
}
HEREDOC='^(-?)[[:blank:]]*([^[:space:];|&<>()]+)'
SPECIAL=$' \t\r\n\'"\\$`;&|<>()'
lex() {
  local text=$1 dir=$2 i=0 n=${#1}
  ((LEX_DEPTH < 6)) || return 0
  LEX_DEPTH=$((LEX_DEPTH + 1))
  scan ""
  LEX_DEPTH=$((LEX_DEPTH - 1))
}

LEX_DEPTH=0
lex "$command" "$cwd"
exit 0
