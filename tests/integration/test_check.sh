#!/usr/bin/env bash
# forge.sh check: the gaps of a plugin to the model, one line per broken rule, nothing written.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/helpers/forge.sh"
. "$PLUGIN_ROOT/tests/helpers/plugin.sh"
SUITE="contrôle des écarts au modèle"
isolate
base=$TMP/base/plugin-essai
make_plugin "$base"
add_skill "$base" review; add_hook "$base" note; add_agent "$base" lecteur

ok "un plugin du modèle : aucun écart" forge check "$base"
has "aucun écart dit" "$OUT" "aucun écart"
before=$(cd "$base" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)
status=$(git -C "$base" status --porcelain)
forge check "$base" >/dev/null 2>&1
same "check ne modifie rien" "$(cd "$base" && find . -type f -not -path './.git/*' -exec sha256sum {} + | sort | sha256sum)" "$before"
same "check ne touche pas à git" "$(git -C "$base" status --porcelain)" "$status"
ko "dossier sans manifeste : écart" forge check "$TMP"
has "manifeste illisible dit" "$OUT" "[manifeste]"

# gap <label> <expected category and word> <shell snippet run in a fresh copy>
gap() {
  local copy=$TMP/copie/plugin-essai
  rm -rf "$TMP/copie"; mkdir -p "$TMP/copie"; cp -r "$base" "$copy"
  (cd "$copy" && eval "$3") >/dev/null 2>&1
  OUT=$(forge check "$copy" 2>&1); local rc=$?
  if [[ $rc == 1 && $OUT == *"$2"* ]]; then pass "écart relevé : $1"
  else fail "écart relevé : $1" "attendu exit 1 et « $2 », obtenu exit $rc : ${OUT:0:400}"; fi
}
pj=.claude-plugin/plugin.json mj=.claude-plugin/marketplace.json
edit() { jq "$2" "$1" >"$1.tmp" && mv "$1.tmp" "$1"; }
export -f edit

gap "nom hors plugin-<domaine>" "[manifeste] nom" "edit $pj '.name = \"essai\"'"
gap "nom qui se lit comme un plugin d'Anthropic" "[manifeste] nom" "edit $pj '.name = \"plugin-claude\"'"
gap "version hors SemVer" "[manifeste] version" "edit $pj '.version = \"1.0\"'"
gap "description absente" "[manifeste] description" "edit $pj 'del(.description)'"
gap "auteur avec e-mail" "[manifeste] author" "edit $pj '.author.email = \"a@b.fr\"'"
gap "licence autre que MIT" "[manifeste] license" "edit $pj '.license = \"GPL-3.0\"'"
gap "repository hors du dépôt dédié" "[manifeste] repository" "edit $pj '.repository = \"https://github.com/autre/x\"'"
gap "marketplace locale absente" "[manifeste] .claude-plugin/marketplace.json" "rm $mj"
gap "entrée de marketplace qui répète la version" "[manifeste] marketplace.json" "edit $mj '.plugins[0].version = \"0.1.0\"'"
gap "source de l'entrée autre que ./" "[manifeste] marketplace.json" "edit $mj '.plugins[0].source = \"./plugin\"'"
gap "LICENSE absente" "[racine] LICENSE" "rm LICENSE"
gap "README absent" "[racine] README.md" "rm README.md"
gap "CHANGELOG sans la version" "[racine] CHANGELOG.md" "edit $pj '.version = \"0.2.0\"'"
gap ".gitignore absent" "[racine] .gitignore" "rm .gitignore"
gap "CLAUDE.md à la racine" "[racine] CLAUDE.md" "echo x > CLAUDE.md"
gap "dossier hors modèle" "[arborescence] build" "mkdir build && echo x > build/copie.txt"
gap "mémoire absente" "[mémoire] docs/memoire/ absent" "rm -rf docs/memoire"
gap "mémoire hors forme" "[mémoire] ETAT.md" "sed -i 's/^- phase : .*/- phase : sieste/' docs/memoire/ETAT.md"
gap "hook en forme shell" "[hooks]" "edit hooks/hooks.json '.hooks.PostToolUse[0].hooks[0] |= (del(.args) | .command = \"bash \${CLAUDE_PLUGIN_ROOT}/hooks/scripts/note.sh\")'"
gap "hook sans timeout" "[hooks]" "edit hooks/hooks.json 'del(.hooks.PostToolUse[0].hooks[0].timeout)'"
gap "hook sans onFailure" "[hooks]" "edit hooks/hooks.json 'del(.hooks.PostToolUse[0].hooks[0].onFailure)'"
gap "hook fail-open déclaré block" "[hooks]" "edit hooks/hooks.json '.hooks.PostToolUse[0].hooks[0].onFailure = \"block\"'"
gap "script de hook absent" "[hooks]" "rm hooks/scripts/note.sh"
gap "script de hook non câblé" "[hooks] non câblé" "cp hooks/scripts/note.sh hooks/scripts/autre.sh; cp tests/hooks/test_note.sh tests/hooks/test_autre.sh"
gap "hook sans son test" "[harnais] hooks/scripts/note.sh" "rm tests/hooks/test_note.sh"
gap "hooks.json illisible" "[hooks]" "echo '{' > hooks/hooks.json"
gap "script qui ne passe pas bash -n" "[scripts]" "echo 'if then' >> hooks/scripts/note.sh"
gap "interpréteur à chemin fixe" "[scripts]" "sed -i '1s|.*|#!/bin/bash|' hooks/scripts/note.sh"
gap "chemin personnel" "[chemins]" "echo '# /home/soon/secret/x' >> hooks/scripts/note.sh"
gap "skill sans SKILL.md" "[skills]" "mkdir skills/vide"
gap "skill sans description" "[skills]" "sed -i '/^description:/d' skills/review/SKILL.md"
gap "skill dont le nom diffère du dossier" "[skills]" "sed -i 's/^name: review/name: autre/' skills/review/SKILL.md"
gap "skill sans frontière" "[skills]" "sed -i 's/ Not for writing a migration\\.//' skills/review/SKILL.md"
gap "skill sans règles clés en tête" "[skills]" "sed -i 's/^## Key rules/## Steps/' skills/review/SKILL.md"
gap "skill sans fichier de déclencheurs" "[harnais] skills/review" "rm tests/triggers/review.txt"
gap "chemin cité absent" "[chemins]" "echo 'Read \${CLAUDE_PLUGIN_ROOT}/skills/review/absent.md' >> skills/review/SKILL.md"
gap "agent sans outils déclarés" "[agents]" "sed -i '/^tools:/d' agents/lecteur.md"
gap "agent avec un champ que la plateforme ignore" "[agents]" "sed -i 's/^tools:/permissionMode: acceptEdits\\ntools:/' agents/lecteur.md"
gap "agent dont le nom diffère du fichier" "[agents]" "sed -i 's/^name: lecteur/name: autre/' agents/lecteur.md"
gap ".mcp.json illisible" "[MCP]" "echo '[' > .mcp.json"
gap "serveur MCP dont le lanceur manque" "[MCP]" "echo '{\"mcpServers\": {\"x\": {\"command\": \"bash\", \"args\": [\"\${CLAUDE_PLUGIN_ROOT}/servers/x.sh\"]}}}' > .mcp.json"
gap "harnais sans run-all.sh" "[harnais] tests/run-all.sh" "rm tests/run-all.sh"
gap "harnais sans contrôle de la mémoire" "[harnais] tests/memory-form.sh" "rm tests/memory-form.sh"
gap "fichier parasite" "[hygiène]" "mkdir -p scripts && touch scripts/.DS_Store"
gap "identifiant en clair" "[hygiène] identifiant" "mkdir -p scripts && printf 'TOKEN=gh%s_%s\n' p \"\$(printf 'C%.0s' \$(seq 1 40))\" > scripts/env.sh"
lacks "l'identifiant n'est pas recopié" "$OUT" "CCCC"

# An adopted third-party plugin keeps its licence and its attribution.
adopted=$TMP/adopte/plugin-essai
mkdir -p "$TMP/adopte"; cp -r "$base" "$adopted"
printf 'Apache License 2.0\nCopyright 2025 Alice\n' >"$adopted/LICENSE"
jq '.license = "Apache-2.0"' "$adopted/$pj" >"$adopted/$pj.tmp" && mv "$adopted/$pj.tmp" "$adopted/$pj"
ko "licence d'un tiers sans audit : écart" forge check "$adopted"
printf '# Audit — plugin-essai\n\n- date : 2026-12-07\n- origine : tiers — Alice, https://example.org/outil\n- licence d'"'"'origine : Apache-2.0\n\n## État trouvé\n\n- un plugin\n\n## Écarts au modèle\n\n- aucun\n\n## Mémoire importée\n\n- aucune\n' >"$adopted/docs/memoire/AUDIT.md"
ko "plugin adopté sans section Origine : écart" forge check "$adopted"
has "attribution demandée" "$OUT" "Origine"
printf '\n## Origine\n\nD’après l’outil d’Alice, https://example.org/outil, sous licence Apache-2.0.\n' >>"$adopted/README.md"
ok "plugin adopté, licence et attribution d'origine gardées : aucun écart" forge check "$adopted"
finish
