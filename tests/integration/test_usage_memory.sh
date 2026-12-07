#!/usr/bin/env bash
# forge.sh add usage-memory: the state a generated plugin keeps for its users (acceptance
# criterion e). A throwaway plugin receives it test first — the generated test seen red, then the
# state script — for both scopes: the user's data folder, and .claude/<plugin>/ of the project;
# never the plugin's own folder. The state is bounded in lines and in bytes; its form is checked
# by the script itself and by the shared checker tests/usage-form.sh, which only a plugin that
# keeps a state carries. The plugin then passes the model's check, the strict validation and its
# own suite. Nothing of the machine is read or written: every call gets a temporary home.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/usage-form.sh"
SUITE="mémoire à l'usage d'un plugin généré"
isolate
d=$TMP/plugin-essai
forge scaffold "$d" plugin-essai "Suit un chantier de migration." >/dev/null 2>&1
sed -i -E 's/^(À compléter).*/Demande « reprends le chantier ».\n/' "$d/README.md" 2>/dev/null
forge plan-add "$d" "État du chantier" "tenir l'état d'un chantier" "scripts/etat.sh" "tests/integration/test_usage_etat.sh" "bash tests/run-all.sh" "feat: état du chantier" >/dev/null 2>&1
journal=$d/docs/memoire/JOURNAL.md
present() { local f; for f in "${@:2}"; do [[ -s $d/$f ]] && pass "$1 : $f écrit" || fail "$1 : $f écrit"; done; }
tree() { (cd "$1" && find . -type f -exec sha256sum {} + | sort | sha256sum); }
code() { "$@" >/dev/null 2>&1; echo $?; }
bytes() { printf '%s' "$1" | wc -c; }
# The state scripts under test, each in a home and a project of the test.
user_home=$TMP/user-home data=$TMP/donnees project=$TMP/projet
mkdir -p "$user_home" "$project/src"
st() { env HOME="$user_home" XDG_DATA_HOME="$data" CLAUDE_PROJECT_DIR="$project" USAGE_TODAY=2026-01-15 bash "$d/scripts/etat.sh" "$@"; }
sp() { env HOME="$user_home" XDG_DATA_HOME="$data" CLAUDE_PROJECT_DIR="$project" USAGE_TODAY=2026-01-15 bash "$d/scripts/chantier.sh" "$@"; }

ok "kinds donne la table des sortes" forge kinds
has "kinds nomme usage-memory" $'\n'"$OUT" $'\n'"usage-memory — "

# A refusal writes nothing.
before=$(tree "$d")
ko "refus sans portée" forge add "$d" usage-memory etat
has "le refus nomme --scope" "$OUT" "--scope"
ko "refus d'une portée inconnue" forge add "$d" usage-memory etat --scope equipe
has "le refus nomme les deux portées" "$OUT" "user ou project"
for max in 0 -3 abc 101 040 1000; do
  ko "refus de --max $max" forge add "$d" usage-memory etat --scope user --max "$max"
done
has "le refus de --max dit la limite" "$OUT" "100"
ko "refus d'un nom hors kebab-case" forge add "$d" usage-memory Etat_Chantier --scope user
ko "refus d'une option inconnue" forge add "$d" usage-memory etat --scope user --couleur rouge
ko "refus hors d'un plugin" forge add "$TMP" usage-memory etat --scope user
same "un refus n'écrit rien" "$(tree "$d")" "$before"

# Scope user — the test first, seen red, then the script; with --step both runs go to the journal.
ok "add usage-memory, portée user" forge add "$d" usage-memory etat --scope user --step 1
added=$OUT
has "le test est écrit d'abord et vu rouge" "$added" "rouge : bash tests/integration/test_usage_etat.sh"
has "puis vert, une fois le script écrit" "$added" "vert : bash tests/integration/test_usage_etat.sh"
has "add annonce le coût" "$added" "coût : aucun token"
has "add dit où vit l'état" "$added" 'XDG_DATA_HOME'
steps=$(awk -F ' [|] ' '$2 == 1 { printf "%s ", ($4 == 0 ? "vert" : "rouge") }' "$journal")
same "journal de l'étape 1 : rouge puis vert" "$steps" "rouge vert "
ok "step done accepte l'étape : test vu rouge puis vert" forge step "$d" done 1
present "portée user" scripts/etat.sh tests/integration/test_usage_etat.sh tests/usage-form.sh
ok "le contrôle de forme posé est celui de plugin-forge" cmp -s "$d/tests/usage-form.sh" "$PLUGIN_ROOT/tests/usage-form.sh"
ko "refus d'un nom déjà pris" forge add "$d" usage-memory etat --scope project
ok "add script" forge add "$d" script rapport --description "Prints the report."
ko "refus d'un nom pris par un autre script" forge add "$d" usage-memory rapport --scope user

# The marker at the head of the script: kind, scope and bound, read back by the tool.
same "marqueur en deuxième ligne du script" "$(sed -n 2p "$d/scripts/etat.sh")" "# usage-memory: scope=user max=40"
same "usage_marker relit la portée et la borne" "$(usage_marker "$d/scripts/etat.sh")" "user 40"
ko "usage_marker échoue sur un script sans marqueur" usage_marker "$d/scripts/rapport.sh"
printf '#!/usr/bin/env bash\n# usage-memory: scope=user max=500\n' >"$TMP/borne.sh"
ko "usage_marker refuse une borne au-delà de 100 lignes" usage_marker "$TMP/borne.sh"
printf '#!/usr/bin/env bash\n# usage-memory: scope=equipe max=5\n' >"$TMP/portee.sh"
ko "usage_marker refuse une portée inconnue" usage_marker "$TMP/portee.sh"
printf '#!/usr/bin/env bash\n\n# usage-memory: scope=user max=5\n' >"$TMP/ligne.sh"
ko "usage_marker ne lit le marqueur qu'en deuxième ligne" usage_marker "$TMP/ligne.sh"

# Where the state lives: the user's data folder, never the plugin's folder.
file=$data/plugin-essai/etat.md
same "path : dans le dossier de données de l'utilisateur" "$(st path)" "$file"
same "path sans XDG_DATA_HOME : sous ~/.local/share" "$(env -u XDG_DATA_HOME HOME="$user_home" bash "$d/scripts/etat.sh" path)" \
  "$user_home/.local/share/plugin-essai/etat.md"
before=$(tree "$d")
ok "show sans état : sortie 0" st show
same "show sans état : rien" "$OUT" ""
ok "check sans état : rien à redire" st check
[[ ! -e $data && ! -e $user_home/.local ]] && pass "path, show et check n'écrivent rien" || fail "path, show et check n'écrivent rien"
ok "set écrit la première clé" st set étape "relire la migration 3"
same "l'état : un titre, une ligne vide, une ligne datée par clé" "$(cat "$file")" $'# plugin-essai — etat\n\n- étape : relire la migration 3 — 2026-01-15'
ok "set, une seconde clé" st set branche feat/migration-3
ok "set remplace une clé déjà là" st set étape "écrire le test de la migration 4"
same "une ligne par clé, la dernière écrite en bas" "$(cat "$file")" \
  $'# plugin-essai — etat\n\n- branche : feat/migration-3 — 2026-01-15\n- étape : écrire le test de la migration 4 — 2026-01-15'
ok "show imprime l'état" st show
same "show : le fichier tel quel" "$OUT" "$(cat "$file")"
ok "set, une valeur en plusieurs mots et sur plusieurs lignes" st set note relire $'le plan\npuis le journal'
has "la valeur tient sur une ligne" "$(cat "$file")" "- note : relire le plan puis le journal — 2026-01-15"
ok "forget retire une clé" st forget note
lacks "la clé oubliée est partie" "$(cat "$file")" "- note : "
has "les autres restent" "$(cat "$file")" "- branche : feat/migration-3"
ok "forget d'une clé absente : rien à faire" st forget inconnue
env -u USAGE_TODAY HOME="$user_home" XDG_DATA_HOME="$data" bash "$d/scripts/etat.sh" set datée aujourd-hui >/dev/null 2>&1
has "sans USAGE_TODAY, la date du jour" "$(cat "$file")" "- datée : aujourd-hui — $(date +%F)"
env USAGE_TODAY=demain HOME="$user_home" XDG_DATA_HOME="$data" bash "$d/scripts/etat.sh" set datée encore >/dev/null 2>&1
has "un USAGE_TODAY qui n'est pas une date est ignoré" "$(cat "$file")" "- datée : encore — $(date +%F)"
ok "l'état reste en forme" st check
st forget datée >/dev/null 2>&1

# Usage and refusals of the script: exit 2, nothing written.
kept=$(cat "$file")
ok "--help donne l'usage" st --help
has "l'usage nomme les commandes" "$OUT" "set"
same "sans commande : sortie 2" "$(code st)" "2"
same "commande inconnue : sortie 2" "$(code st efface)" "2"
same "set sans valeur : sortie 2" "$(code st set étape)" "2"
same "valeur vide : sortie 2" "$(code st set étape "  ")" "2"
same "clé avec deux-points : sortie 2" "$(code st set "a:b" valeur)" "2"
same "clé vide : sortie 2" "$(code st set "" valeur)" "2"
same "clé de plus de 60 octets : sortie 2" "$(code st set "$(printf 'k%.0s' {1..61})" valeur)" "2"
ko "le refus d'une clé hors forme" st set "a:b" valeur
has "le script d'un plugin en français parle français" "$OUT" "clé"
same "un refus du script n'écrit rien" "$(cat "$file")" "$kept"

# Bash alone: reading needs no other program, writing only mkdir and mv.
mkdir -p "$TMP/outils" "$TMP/aucun-outil"
ln -s "$(command -v mkdir)" "$TMP/outils/mkdir"; ln -s "$(command -v mv)" "$TMP/outils/mv"
bare() { env PATH="$1" HOME="$user_home" XDG_DATA_HOME="$TMP/donnees-nues" USAGE_TODAY=2026-01-15 "$BASH" "$d/scripts/etat.sh" "${@:2}"; }
ok "set avec mkdir et mv pour seuls programmes" bare "$TMP/outils" set étape "sans autre outil"
ok "show sans aucun programme" bare "$TMP/aucun-outil" show
same "show sans aucun programme : l'état" "$OUT" $'# plugin-essai — etat\n\n- étape : sans autre outil — 2026-01-15'
ok "check sans aucun programme" bare "$TMP/aucun-outil" check
ok "path sans aucun programme" bare "$TMP/aucun-outil" path

# The bound in lines: more keys than the bound, never more lines; the oldest write goes first.
rm -f "$file"
for i in $(seq 1 45); do st set "clé-$i" "valeur $i" 2>>"$TMP/retirees"; done
same "borne en lignes : 40 lignes d'état après 45 clés" "$(grep -c '^- ' "$file")" "40"
lacks "la ligne la plus ancienne est partie" "$(cat "$file")" "- clé-5 : "
has "la suivante est restée" "$(cat "$file")" "- clé-6 : "
has "la plus récente est là" "$(cat "$file")" "- clé-45 : "
same "chaque ligne retirée est dite sur stderr" "$(grep -c 'clé-' "$TMP/retirees")" "5"
has "stderr nomme la ligne retirée" "$(cat "$TMP/retirees")" "- clé-1 : valeur 1"
st set clé-6 "réécrite" 2>/dev/null; st set clé-46 "valeur 46" 2>/dev/null
has "une clé réécrite devient la plus récente : elle reste" "$(cat "$file")" "- clé-6 : réécrite"
lacks "c'est la suivante qui part" "$(cat "$file")" "- clé-7 : "
same "toujours 40 lignes" "$(grep -c '^- ' "$file")" "40"

# The bound in bytes: a long value is cut between two characters; the whole file stays bounded.
long=$(printf 'é%.0s' {1..300})
ok "set d'une valeur de 600 octets" st set longue "$long"
line=$(grep '^- longue : ' "$file")
(($(bytes "$line") <= 200)) && pass "borne en octets : la ligne tient en 200 octets" || fail "borne en octets : la ligne tient en 200 octets" "$(bytes "$line") octets"
(($(bytes "$line") >= 190)) && pass "la valeur garde ce qui tient" || fail "la valeur garde ce qui tient" "$(bytes "$line") octets"
has "la coupe se dit par des points de suspension" "$line" "… — 2026-01-15"
same "la valeur est coupée entre deux caractères" "$(jq -Rr . <"$file")" "$(cat "$file")"
for i in $(seq 1 45); do st set "longue-$i" "$long" 2>/dev/null; done
size=$(wc -c <"$file")
((size <= 8000)) && pass "borne du tout : l'état tient en 8 000 octets" || fail "borne du tout : l'état tient en 8 000 octets" "$size octets"
((size >= 7800)) && pass "le tout garde ce qui tient" || fail "le tout garde ce qui tient" "$size octets"
(($(grep -c '^- ' "$file") <= 40)) && pass "et en 40 lignes" || fail "et en 40 lignes"
has "la dernière clé écrite est là" "$(cat "$file")" "- longue-45 : "
ok "check : l'état écrit par le script est en forme" st check
same "contrôle de forme partagé : rien à redire" "$(usage_form_errors "$file" 40)" ""
same "rien n'est écrit dans le dossier du plugin" "$(tree "$d")" "$before"

# A falsified state is refused: by the script's check, by the shared checker, and by set, which
# writes nothing into it.
good=$TMP/bon-etat.md
rm -f "$file"; st set étape "écrire le test" 2>/dev/null; st set branche essai 2>/dev/null; cp "$file" "$good"
falsified() { # <label> <word of the shared checker> <shell snippet that falsifies $file>
  local errors
  cp "$good" "$file"
  eval "$3"
  cp "$file" "$TMP/faux.md"
  if OUT=$(st check 2>&1); then fail "check refuse : $1" "sortie 0"
  elif [[ -n $OUT ]]; then pass "check refuse : $1"
  else fail "check refuse : $1" "aucun écart dit"; fi
  errors=$(usage_form_errors "$file" 40)
  if [[ $errors == *"$2"* ]]; then pass "contrôle de forme partagé : $1"; else fail "contrôle de forme partagé : $1" "attendu « $2 », obtenu : ${errors:0:300}"; fi
  same "set : sortie 1 sur un état hors forme ($1)" "$(code st set autre valeur)" "1"
  ok "set n'y écrit rien ($1)" cmp -s "$file" "$TMP/faux.md"
}
falsified "titre absent" "titre" 'tail -n +2 "$good" >"$file"'
falsified "titre remplacé par du texte" "titre" '{ echo "état du chantier"; tail -n +2 "$good"; } >"$file"'
falsified "ligne hors forme" "hors forme" 'echo "note libre" >>"$file"'
falsified "ligne sans date" "hors forme" 'echo "- clé : valeur" >>"$file"'
falsified "clé en double" "en double" 'echo "- étape : autre — 2026-01-15" >>"$file"'
falsified "ligne de plus de 200 octets" "200 au plus" 'printf -- "- longue : %s — 2026-01-15\n" "$(printf "x%.0s" {1..250})" >>"$file"'
falsified "plus de lignes que la borne" "40 au plus" 'for i in $(seq 1 40); do echo "- k$i : v — 2026-01-15"; done >>"$file"'
falsified "état de plus de 8 000 octets" "8000 au plus" '{ printf "# plugin-essai — etat\n\n"; for i in $(seq 10 49); do printf -- "- k%s : %s — 2026-01-15\n" "$i" "$(printf "x%.0s" {1..176})"; done; } >"$file"'
falsified "fichier vide" "titre" ': >"$file"'
has "état absent : le contrôle partagé le dit" "$(usage_form_errors "$TMP/absent.md" 40)" "absent"
cp "$good" "$file"
ok "l'état remis en forme repasse check" st check

# Scope project, with its own bound — a second state in the same plugin: under .claude/<plugin>/
# of the project, never under the user's data folder nor in the plugin.
ok "add usage-memory, portée project, --max 3" forge add "$d" usage-memory chantier --scope project --max 3
has "add dit où vit l'état du projet" "$OUT" ".claude/plugin-essai/"
present "portée project" scripts/chantier.sh tests/integration/test_usage_chantier.sh tests/usage-form.sh
same "marqueur : portée project, borne 3" "$(usage_marker "$d/scripts/chantier.sh")" "project 3"
readme=$(<"$d/README.md")
has "README : l'état du projet est écrit sous .claude/<plugin>/" "$readme" ".claude/plugin-essai/chantier.md"
has "README : l'ignorer ou le versionner est le choix du projet" "$readme" "choix du projet"
has "README : l'état de l'utilisateur, hors du dossier du plugin" "$readme" "/plugin-essai/etat.md"
has "README : la note est rangée sous Sécurité" "$(awk '/^## /{ inside = ($0 == "## Sécurité") } inside' "$d/README.md")" ".claude/plugin-essai/chantier.md"
has "README : les sections du modèle restent" "$readme" $'\n## Dépannage\n'
before=$(tree "$d"); data_before=$(cd "$data" && find . | sort)
pfile=$project/.claude/plugin-essai/chantier.md
same "path : sous .claude/<plugin>/ du projet" "$(sp path)" "$pfile"
same "path sans CLAUDE_PROJECT_DIR : sous le dossier courant" \
  "$(cd "$project/src" && env -u CLAUDE_PROJECT_DIR bash "$d/scripts/chantier.sh" path)" "$project/src/.claude/plugin-essai/chantier.md"
(cd "$project/src" && sp set étape "un" 2>/dev/null)
same "set depuis un sous-dossier : l'état va au projet" "$(cat "$pfile" 2>/dev/null)" $'# plugin-essai — chantier\n\n- étape : un — 2026-01-15'
[[ ! -e $project/src/.claude ]] && pass "rien sous le sous-dossier" || fail "rien sous le sous-dossier"
for i in 1 2 3 4 5; do sp set "clé-$i" "valeur $i" 2>/dev/null; done
same "borne de 3 lignes tenue" "$(grep '^- ' "$pfile")" $'- clé-3 : valeur 3 — 2026-01-15\n- clé-4 : valeur 4 — 2026-01-15\n- clé-5 : valeur 5 — 2026-01-15'
ok "check de l'état du projet" sp check
same "contrôle de forme partagé, borne 3" "$(usage_form_errors "$pfile" 3)" ""
has "le même état dépasse une borne de 2" "$(usage_form_errors "$pfile" 2)" "2 au plus"
same "portée project : rien de plus sous le dossier de données de l'utilisateur" "$(cd "$data" && find . | sort)" "$data_before"
same "portée project : rien n'est écrit dans le dossier du plugin" "$(tree "$d")" "$before"

# The generated tests isolate themselves: run from any machine, they are green and touch nothing.
mkdir -p "$TMP/piege/user-home" "$TMP/piege/projet"
for name in etat chantier; do
  ok "le test généré de $name est vert, lancé d'un poste quelconque" env HOME="$TMP/piege/user-home" XDG_DATA_HOME="$TMP/piege/donnees" \
    CLAUDE_PROJECT_DIR="$TMP/piege/projet" bash "$d/tests/integration/test_usage_$name.sh"
done
same "les tests générés n'écrivent rien sur ce poste" "$(cd "$TMP/piege" && find . | sort)" $'.\n./projet\n./user-home'

# The generated test proves something: it turns red on a falsified script.
mutant() { # <label> <sed program applied to the copy of scripts/chantier.sh>
  rm -rf "$TMP/mutant"; cp -r "$d" "$TMP/mutant"
  sed -i -E "$2" "$TMP/mutant/scripts/chantier.sh"
  if PLUGIN_UNDER_TEST="$TMP/mutant" bash "$d/tests/integration/test_usage_chantier.sh" >/dev/null 2>&1; then fail "test généré rouge : $1"
  else pass "test généré rouge : $1"; fi
}
mutant "script sans borne en lignes" 's/ MAX_LINES=3 / MAX_LINES=30 /'
mutant "script qui ne coupe plus une valeur trop longue" 's/ MAX_LINE_BYTES=200 / MAX_LINE_BYTES=2000 /'
mutant "marqueur qui ment sur la portée" '2s/scope=project/scope=user/'
mutant "marqueur qui ment sur la borne" '2s/max=3/max=30/'
mutant "état rangé ailleurs que sous .claude/<plugin>/" 's#/\.claude/\$PLUGIN/#/.etat/$PLUGIN/#'

# The whole plugin: no gap, strict validation, its own suite.
ok "aucun écart au modèle" forge check "$d"
ok "mémoire du plugin en forme" forge memory-check "$d"
if command -v claude >/dev/null 2>&1; then
  ok "validation stricte du plugin" claude plugin validate "$d" --strict
  OUT=$(bash "$d/tests/run-all.sh" 2>&1); rc=$?
  same "la suite du plugin sort 0" "$rc" "0"
  has "verdict de la suite" "$(tail -n 1 <<<"$OUT")" "suite verte"
  has "la suite lance le test de l'état de l'utilisateur" "$OUT" "== tests/integration/test_usage_etat.sh"
  has "la suite lance le test de l'état du projet" "$OUT" "== tests/integration/test_usage_chantier.sh"
else
  skip "validation stricte et suite du plugin" "claude introuvable"
fi

# A plugin in English: the messages of its state script and its README note follow.
e=$TMP/plugin-notes
forge scaffold "$e" plugin-notes "Keeps the notes of a review." --lang anglais >/dev/null 2>&1
forge cadrage-set "$e" "langue du plugin" dit anglais >/dev/null 2>&1
ok "add usage-memory dans un plugin en anglais" forge add "$e" usage-memory notes --scope project
has "README en anglais : où l'état est écrit" "$(cat "$e/README.md")" ".claude/plugin-notes/notes.md"
has "README en anglais : le choix du projet" "$(cat "$e/README.md")" "the project's choice"
has "README en anglais : la note est rangée sous Security" "$(awk '/^## /{ inside = ($0 == "## Security") } inside' "$e/README.md")" ".claude/plugin-notes/notes.md"
ko "le refus d'une clé hors forme, en anglais" env CLAUDE_PROJECT_DIR="$project" bash "$e/scripts/notes.sh" set "a:b" value
has "le script d'un plugin en anglais parle anglais" "$OUT" "key"
lacks "… et pas français" "$OUT" "clé"
ok "son test généré est vert" bash "$e/tests/integration/test_usage_notes.sh"
# Without a language in the cadrage, the README the scaffold wrote tells it. A README without a
# security section gets one at its end; the next note joins it there.
f=$TMP/plugin-carnet
forge scaffold "$f" plugin-carnet "Keeps a notebook." --lang anglais >/dev/null 2>&1
awk '/^## / { skip = ($0 == "## Security") } !skip' "$f/README.md" >"$TMP/readme.md" && cat "$TMP/readme.md" >"$f/README.md"
kept=$(cat "$f/README.md")
ok "add usage-memory, langue lue au README faute de cadrage" forge add "$f" usage-memory carnet --scope user --max 5
has "le script suit la langue du README" "$(bash "$f/scripts/carnet.sh" --help)" "<key>"
same "README sans section Security : le reste est gardé tel quel" "$(head -n "$(grep -c '' <<<"$kept")" "$f/README.md")" "$kept"
same "… la section est ajoutée à la fin" "$(tail -n 3 "$f/README.md" | head -n 1)" "## Security"
same "… une ligne vide sous son titre" "$(tail -n 2 "$f/README.md" | head -n 1)" ""
has "… avec la note de l'état de l'utilisateur" "$(tail -n 1 "$f/README.md")" "/plugin-carnet/carnet.md"
ok "add usage-memory, un second état dans le même plugin" forge add "$f" usage-memory journal --scope project
same "README : une seule section Security" "$(grep -c '^## Security$' "$f/README.md")" "1"
same "… la seconde note suit la première, une ligne vide entre elles" "$(tail -n 3 "$f/README.md" | sed -E 's/^`scripts\/([a-z]+)\.sh`.*/\1/')" $'carnet\n\njournal'
ok "les tests générés des deux états sont verts" bash -c 'bash "$1/tests/integration/test_usage_carnet.sh" && bash "$1/tests/integration/test_usage_journal.sh"' _ "$f"

# The checker a plugin lost comes back with the harness; a plugin without usage memory carries
# none of these files.
c=$TMP/copie/plugin-essai
mkdir -p "$TMP/copie"; cp -r "$d" "$c"; rm "$c/tests/usage-form.sh"
forge conform "$c" >"$TMP/conform.out" 2>&1
has "conform repose le contrôle de forme perdu" "$(cat "$TMP/conform.out")" "tests/usage-form.sh posé"
ok "le contrôle reposé est celui de plugin-forge" cmp -s "$c/tests/usage-form.sh" "$PLUGIN_ROOT/tests/usage-form.sh"
s=$TMP/plugin-simple
forge scaffold "$s" plugin-simple "Un geste unique." >/dev/null 2>&1
ok "un plugin à geste unique : add script" forge add "$s" script rapport --description "Prints the report."
forge conform "$s" >/dev/null 2>&1
same "sans mémoire à l'usage : ni contrôle de forme, ni test, ni marqueur" \
  "$(cd "$s" && { find . -name 'usage-form.sh' -o -name 'test_usage_*'; grep -rlE '^# usage-memory:' scripts; } | sort)" ""
lacks "sans mémoire à l'usage : le README n'en dit rien" "$(cat "$s/README.md")" ".claude/plugin-simple"
[[ ! -d $d/.git ]] && pass "add ne crée pas de dépôt et ne commite rien" || fail "add ne crée pas de dépôt et ne commite rien"
finish
