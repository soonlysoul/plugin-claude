# Le modèle d'un plugin de Soon

Ce que `plugin-forge` produit en mode Créer, et vers quoi il amène un plugin existant en mode Modifier. Chaque règle dit comment elle est contrôlée, pourquoi elle existe et d'où elle vient.

- **Contrôle** : `check` désigne `forge.sh check` (lecture seule, une ligne par écart) ; « suite » désigne `tests/run-all.sh` du plugin.
- **Source** : un identifiant entre accents graves est un fait de `scripts/facts/facts.json`. Chaque fait porte sa page de documentation, la version de Claude Code et la date où il a été relevé — `forge.sh facts show <id>` les donne — et, quand une sonde gratuite peut trancher, sa sonde : `claude plugin validate --strict` ou `claude plugin details`, ou l'une des trois sondes de session, `init-only`, `print-offline` et `help`, qui lancent `claude` sans rien dépenser (adresse d'API locale et fermée, clé factice, dossier personnel à part). `forge.sh reaudit` relance les sondes et liste les faits à revérifier. « Soon » désigne une demande de Soon, consignée dans `docs/memoire/CADRAGE.md` de plugin-forge.
- Un fait marqué « à vérifier » n'est pas acquis : la documentation du jour ne le confirme pas, ou bien elle le dit et aucune sonde gratuite ne le prouve. Un fait à vérifier que la documentation dit porte son secours dans son énoncé, « Fallback: … », et `forge.sh facts check` refuse la base sans lui. La règle qui cite un fait à vérifier le dit et prévoit ce secours.

Une règle ne change que par une décision de Soon. Une leçon qui la contredit est proposée au bilan, jamais appliquée directement.

## Identité

### M1. Nom

Le plugin se nomme `plugin-<domaine>`, en minuscules et tirets. Le nom ne contient ni `claude` ni `anthropic` comme mot entier. Il est libre dans la marketplace `soon` et parmi les plugins installés.

- Contrôle : `check` (`[manifeste] nom`) ; `forge.sh name-check` avant la création.
- Raison : un nom qui se lit comme un plugin d'Anthropic échoue à la validation stricte ; un nom déjà pris masque un autre plugin.
- Source : `manifest-name-anthropic-word-warns`, `manifest-name-reserved-errors`, `manifest-name-kebab-case` ; Soon (`plugin-<domaine>`).

### M2. Dépôt

Chaque plugin vit dans son propre dépôt, `soonlysoul/<nom>`. `homepage` et `repository` valent `https://github.com/soonlysoul/<nom>`. `main` ne reçoit que des pull requests ; le travail part sur une branche.

- Contrôle : `check` (`[manifeste] homepage`, `[manifeste] repository`) ; la garde refuse tout push sur `main`.
- Raison : la marketplace `soon` liste chaque plugin par son dépôt ; un dépôt par plugin garde une histoire et des versions propres.
- Source : `marketplace-github-source`, `manifest-homepage-must-be-url` ; Soon.

### M3. Manifeste

`.claude-plugin/plugin.json` porte `name`, `version` (SemVer), `description`, `author` (`{"name": "Soon"}`, sans e-mail), `license`, `homepage`, `repository`, et au besoin `keywords` et `engines`. Il ne porte aucun champ que la plateforme ignore. Les hooks et les serveurs MCP sont déclarés dans leurs fichiers, pas dans le manifeste.

- Contrôle : `check` (`[manifeste]`) ; validation stricte (M17).
- Raison : un champ absent ou inconnu est un avertissement, donc un échec en strict ; la plateforme ne vérifie pas que la version est SemVer, le modèle le fait ; aucun identifiant personnel dans un fichier publié.
- Source : `manifest-name-only-required`, `manifest-missing-metadata-warns`, `manifest-unknown-key-warns`, `manifest-author-name-required`, `manifest-version-free-string`, `manifest-engines-form`.

### M4. Marketplace locale

`.claude-plugin/marketplace.json` déclare une marketplace du nom du plugin, propriétaire Soon, avec une seule entrée : le plugin, `"source": "./"`, sans version.

- Contrôle : `check` (`[manifeste] marketplace.json`) ; validation stricte de la racine, qui valide les deux manifestes ensemble.
- Raison : le plugin s'installe et se teste depuis son seul dépôt ; la version ne vit que dans `plugin.json`, une seconde copie diverge.
- Source : `marketplace-required-fields`, `marketplace-local-source-root`, `marketplace-root-validates-both`, `marketplace-version-in-plugin-json`.

### M5. Fichiers racine

`LICENSE` (MIT, au nom de Soon), `README.md` complet, `CHANGELOG.md` avec une entrée pour la version de `plugin.json`, `.gitignore`. Pas de `CLAUDE.md` à la racine.

Un plugin venu d'un tiers garde sa licence telle quelle et son attribution : `AUDIT.md` dit `origine : tiers — <auteur>, <source>`, et le README porte une section `## Origine`.

- Contrôle : `check` (`[racine]`).
- Raison : retirer la licence ou l'attribution d'un tiers n'est pas permis ; un `CLAUDE.md` à la racine d'un plugin n'est pas chargé et fait échouer le strict ; un README « À compléter » n'est pas un README.
- Source : `manifest-claude-md-at-root-warns`, `marketplace-readme-install-advice` ; Soon (« tout le modèle », licence et attribution d'origine conservées).

## Mémoire et arborescence

### M6. Mémoire

`docs/memoire/` est versionné et porte `ETAT.md` (40 lignes au plus, lu en premier), `CADRAGE.md` (chaque ligne avec sa source et sa date), `PLAN.md` (étapes, statuts, ligne d'accord), `DECISIONS.md` (ajouts seulement), `JOURNAL.md` (une ligne par fait, compacté au-delà de 300 lignes) et, pour un plugin modifié, `AUDIT.md`. Aucun secret ni identifiant.

- Contrôle : `check` (`[mémoire]`) ; `tests/static/test_memory.sh` dans la suite de chaque plugin, par `tests/memory-form.sh`.
- Raison : après une compaction ou une coupure, le disque fait foi ; une mémoire bornée se relit en entier, une mémoire sans forme ne se reprend pas.
- Source : `skill-compaction-reattach` ; Soon (section « Mémoire en fichiers Markdown »).

### M7. Arborescence

À la racine : les dossiers de composants de la plateforme (`skills`, `commands`, `agents`, `hooks`, `output-styles`, `themes`, `monitors`, `workflows`, `evals`), `scripts`, `servers`, `tests`, `docs`, `assets`, les fichiers de M5 et les fichiers cachés de configuration. Rien d'autre : ni copie d'essai, ni dossier de build.

- Contrôle : `check` (`[arborescence]`).
- Raison : la plateforme ramasse ce qu'elle trouve — une copie d'essai laissée dans le dépôt a déjà été évaluée et facturée à la place du plugin.
- Source : `manifest-key-default-combination`, `cli-validate-targets` ; leçon de plugin-plugin (évaluations lancées sur des copies sous `build/`).

## Composants

### M8. Hooks : forme

Les hooks vivent dans `hooks/hooks.json`, sous la clé `hooks`. Un hook à script est en forme exec : `"command": "bash"` et le script seul dans `args`, `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/<nom>.sh`. Il déclare `timeout` et `onFailure` : `block` pour un hook fail-closed, `continue` pour un hook fail-open. Le script dit en tête `# Fail-closed` ou `# Fail-open`. Sur `SessionStart`, un hook est toujours fail-open (M25). Les autres types (`http`, `mcp_tool`, `prompt`, `agent`) sont permis ; leur coût est annoncé à l'interview.

Un hook d'arrière-plan — un hook à script dont l'entrée porte `"async": true` ou `"asyncRewake": true` — garde cette forme : il déclare `timeout` et `onFailure` comme tout hook, bien que `onFailure` y soit sans effet. Avec `asyncRewake`, la plateforme lui applique son `timeout`, et son code de sortie 2 ne bloque rien : il réveille la session (M25). Sur `Stop`, à l'inverse, le code de sortie 2 empêche l'arrêt, et `onFailure` est sans effet là aussi : un hook fail-open n'y sort que par 0.

- Contrôle : `check` (`[hooks]`), par `tests/components-form.sh`, pour un hook d'arrière-plan comme pour tout autre ; ce que fait chaque sortie d'un hook : son test (M16).
- Raison : la forme exec ne passe par aucun shell, donc aucun guillemet à échapper ; sans `onFailure`, un hook qui plante laisse passer ce qu'il devait arrêter ; le validateur ne vérifie pas que le script existe ; il connaît `asyncRewake` et ne dit rien de ce que le hook réveille, et un hook sans `timeout` déclaré garde celui de la plateforme, 600 secondes — une seule forme fait lire tous les hooks de la même façon.
- Source : `hook-file-wrapper`, `hook-exec-form`, `hook-shell-form-quoting`, `hook-on-failure`, `hook-types`, `hook-exit-codes`, `hook-exit-2-per-event`, `hook-async-rewake-field`, `hook-async-rewake-timeout` ; `hook-async-rewake-wakes` (à vérifier : dit par la documentation du jour, et sa sonde prouve seulement que ce code 2 ne bloque rien, le réveil lui-même étant un tour de modèle qu'aucune sonde gratuite ne donne — secours : une session qui n'est pas réveillée reste au repos avec son point de reprise, et un mot de l'utilisateur suffit).

### M9. Hooks : portée

Un hook décide d'abord s'il est concerné, et sort 0 en silence sinon. Ce chemin hors périmètre tient en moins de 10 ms, mesuré par le test du hook. Un hook d'arrière-plan n'y échappe pas : hors périmètre, un hook à réveil (M25) sort 0 sans rien écrire.

- Contrôle : le test du hook (`tests/hooks/test_<nom>.sh`), médiane de plusieurs passages.
- Raison : les hooks d'un plugin s'exécutent dans toute session, pas seulement quand un de ses skills sert ; un hook à réveil tourne à chaque démarrage de session, et sa sortie 2 hors périmètre réveillerait une session qui ne lui demande rien.
- Source : `hook-plugin-fires-every-session`, `hook-input-fields`, `hook-env-variables`, `hook-async-rewake-sessionstart`.

### M10. Scripts

Les scripts sont en bash, commencent par `#!/usr/bin/env bash`, passent `bash -n`, et ne dépendent que de bash, git, jq, gh et des outils de base. Aucun chemin d'interpréteur fixe, aucun chemin personnel. Toute autre dépendance est signalée dans le README, jamais installée.

- Contrôle : `check` (`[scripts]`, `[chemins]`).
- Raison : le poste de Soon est sous NixOS, où `/bin/bash` n'existe pas et où rien ne s'installe à la main.
- Source : Soon (dépendances) ; `data-plugin-root-changes`.

### M11. Skills

Un skill est `skills/<nom>/SKILL.md`. Son en-tête porte `name` (le nom du dossier) et `description` : les phrases qui le déclenchent, citées, puis sa frontière (« Not for … »), le tout sous 1 536 caractères avec `when_to_use`. Son corps commence par `## Key rules`. Les fichiers qu'il cite par `${CLAUDE_PLUGIN_ROOT}/…` existent. Un skill lancé sur demande seulement porte `disable-model-invocation: true`.

- Contrôle : `check` (`[skills]`, `[chemins]`) ; `forge.sh triggers` (M19).
- Raison : au-delà de 1 536 caractères la description est tronquée ; après une compaction seuls les 5 000 premiers tokens d'un skill reviennent, donc les règles clés sont en tête ; le validateur ne vérifie ni le nom, ni la longueur, ni un dossier sans `SKILL.md`.
- Source : `skill-location-and-frontmatter`, `skill-frontmatter-fields`, `skill-description-cap`, `skill-compaction-reattach`, `skill-disable-model-invocation`, `skill-plugin-root-substitution`, `skill-command-name`.

### M12. Commandes

Une commande, `commands/<nom>.md`, est la forme ancienne d'un skill. Elle est acceptée dans un plugin modifié, avec une `description` ; le travail neuf écrit des skills.

- Contrôle : `check` (`[commandes]`).
- Raison : la plateforme accepte les deux ; les skills portent des fichiers de référence et un contrôle des déclencheurs.
- Source : `command-location`.

### M13. Agents

Un agent est `agents/<nom>.md`, avec `name` (le nom du fichier), `description` et `tools` déclaré. Il ne porte aucun champ que la plateforme ignore dans un agent de plugin (`permissionMode`, `hooks`, `mcpServers`, `initialPrompt`). Il ne pose pas de question : il prend les valeurs recommandées comme hypothèses.

- Contrôle : `check` (`[agents]`).
- Raison : sans `tools`, un agent hérite de tous les outils ; un champ ignoré donne une fausse assurance, et le validateur ne le signale pas ; `AskUserQuestion` n'existe pas pour un sous-agent.
- Source : `agent-location-and-frontmatter`, `agent-plugin-ignored-fields`, `agent-plugin-supported-fields`, `agent-tools-inherit`, `askuserquestion-availability`.

### M14. Serveurs MCP

Les serveurs MCP sont déclarés dans `.mcp.json`. Un lanceur du plugin est cité par `${CLAUDE_PLUGIN_ROOT}/…` et existe ; une URL est en `https`. Aucun identifiant en clair : une option `userConfig` sensible ou une variable d'environnement. Un serveur écrit pour le plugin (`servers/<nom>.sh`) a son test de protocole.

- Contrôle : `check` (`[MCP]`, `[harnais]`).
- Raison : un lanceur absent ne se voit qu'au démarrage d'une session ; un identifiant commité est publié.
- Source : `mcp-file-form`, `mcp-insecure-url-warns`, `mcp-user-config-declared`, `mcp-names`, `mcp-bundles`.

### M15. Autres composants

Le modèle couvre toutes les sortes que la plateforme accepte. `forge.sh add <sorte>` écrit chacune avec son test ; `forge.sh kinds` dit quand la proposer et ce qu'elle coûte. Deux sortes sont propres au modèle, non à la plateforme : `usage-memory`, la mémoire à l'usage (M24), et `resume`, le hook qui la rend avec la règle de bascule (M25, M26).

| Sorte | Emplacement | Clé de `provides` | Ce que le validateur ne vérifie pas |
|---|---|---|---|
| Module de hooks | `"modules"` dans `hooks/hooks.json` | `modules` | — (fichier absent : erreur) |
| Serveur LSP | `.lsp.json` | `lspServers` | tout le fichier |
| Style de sortie | `output-styles/<nom>.md` | `outputStyles` | l'en-tête |
| Thème | `themes/<nom>.json` | `themes` | le contenu |
| Moniteur | `monitors/monitors.json` | `monitors` | tout le fichier |
| Workflow | `workflows/<nom>.js` | `workflows` | le corps du script |
| Exécutable | `bin/<nom>` | `bin` | — (avertissement : voir ci-dessous) |
| Channel | `channels` du manifeste | — | que `server` nomme un serveur du plugin |
| Option | `userConfig` du manifeste | — | — |
| Dépendance | `dependencies` du manifeste | — | — |
| Cas d'évaluation | `evals/<cas>/` | — | — |

Les clés `hooks`, `mcpServers`, `skills`, `commands` et `agents` de `provides` sont couvertes par M8 à M14.

`bin/` est accepté par Claude Code mais fait échouer la validation stricte, parce que claude.ai et Cowork refusent un plugin qui en porte un. Le modèle range donc un exécutable dans `scripts/` ; `forge.sh add bin` le refuse et le dit.

- Contrôle : `check` (`[composants]`), par `tests/components-form.sh`, qui tient la forme que le validateur ne vérifie pas ; `forge.sh reaudit` signale toute clé de `provides` que cette table ne connaît pas.
- Raison : Soon veut tous les composants de la plateforme, pas une liste d'exclusions ; là où le validateur se tait, un défaut ne se verrait qu'en session.
- Source : `validator-provides-keys`, `hook-modules`, `lsp-file-form`, `validator-skips-lsp-file`, `output-style-form`, `theme-form`, `monitor-form`, `workflow-form`, `validator-skips-workflow-content`, `bin-warns-in-strict`, `channel-form`, `manifest-userconfig-strict`, `manifest-dependencies-forms`, `manifest-experimental-container`, `evals-case-layout`.

## Vérification

### M16. Harnais

Chaque plugin porte `tests/run-all.sh` (sortie 0, 1, ou 2 quand un prérequis manque), `tests/lib.sh`, `tests/memory-form.sh`, `tests/components-form.sh` et des tests sous `tests/static/`. Chaque script de hook a `tests/hooks/test_<nom>.sh`, sur entrées simulées, sans session. Chaque skill déclenché par des phrases a `tests/triggers/<nom>.txt`. Chaque script d'état d'une mémoire à l'usage (M24) a `tests/integration/test_usage_<nom>.sh`, et le plugin porte alors `tests/usage-form.sh`. Un test fabrique ce dont il a besoin dans un dossier temporaire : il ne lit aucun plugin réel et ne lance jamais git dans le dépôt du plugin.

- Contrôle : `check` (`[harnais]`) ; `forge.sh step … done` refuse une étape dont le journal ne montre pas un test rouge puis vert.
- Raison : un test jamais vu rouge ne prouve rien ; un test qui lance git dans le dépôt du plugin a déjà commité à sa place.
- Source : Soon (« chaque test rouge puis vert », « des tests qui fabriquent leurs propres plugins d'essai ») ; leçons de plugin-plugin (phases 25 à 28).

### M17. Validation stricte

`claude plugin validate --strict` est vert sur la racine, sur `.claude-plugin/plugin.json`, sur `skills` et sur `agents`.

- Contrôle : la suite du plugin.
- Raison : un fait de plateforme n'est acquis que si la documentation du jour et le validateur le confirment ; le validateur ne contrôle que ce que sa cible nomme.
- Source : `cli-validate-exit-codes`, `cli-validate-targets`, `cli-validate-json-report`.

### M18. Coût en contexte

Le coût permanent d'un plugin reste sous 1 000 tokens : la suite de plugin-forge échoue au-delà, celle d'un plugin généré alerte. Un composant au-delà de 150 tokens permanents, ou de 5 000 tokens à l'appel, est signalé.

- Contrôle : la suite du plugin ; `forge.sh cost`.
- Raison : ce coût est payé par chaque session, que le plugin serve ou non.
- Source : `cli-details-always-on`, `cli-details-counts-disabled-skill`, `skill-compaction-reattach` ; Soon (seuil de 1 000 tokens).

### M19. Déclencheurs

Pour chaque skill, `tests/triggers/<nom>.txt` liste les phrases attendues (`+ phrase`) et les phrases proches qui ne doivent pas le déclencher (`- phrase`). La description cite chaque phrase attendue et aucune phrase proche ; aucun autre skill, du plugin ou installé, ne cite la même.

- Contrôle : `forge.sh triggers` ; le test du skill dans la suite du plugin.
- Raison : ce contrôle est gratuit et écarte les défauts visibles ; il ne prouve pas le déclenchement, que seule une évaluation payante mesure.
- Source : `skill-description-cap`, `skill-disable-model-invocation` ; Soon (« contrôle statique et gratuit des déclencheurs »).

### M20. Évaluations payantes

Les cas d'évaluation sont écrits sous `evals/` et contrôlés sans coût. Ils ne sont lancés que si Soon l'a choisi à l'interview, après une estimation du coût, et sous un plafond (`--max-cost-usd`).

- Contrôle : `check` (`[composants]` pour la forme des cas) ; le cadrage porte la ligne « évals payantes ».
- Raison : une suite coûte cas × exécutions × bras ; une dépense non prévue est un blocage, pas une initiative.
- Source : `evals-case-layout`, `evals-cost-model`, `cli-eval-max-cost`.

### M21. Hygiène

Aucun fichier parasite (`node_modules`, `.DS_Store`…), aucun identifiant en clair, aucun chemin personnel ou de store.

- Contrôle : `check` (`[hygiène]`, `[chemins]`) ; le rapport donne le fichier et la ligne, jamais l'identifiant.
- Raison : un dépôt publié ne se rattrape pas.
- Source : Soon (« aucun secret ni identifiant ») ; `mcp-insecure-url-warns`.

## Conduite

### M22. Langues

Avec Soon : le français — README, messages des outils, mémoire, bilan. Dans le plugin : identifiants, commentaires et consignes internes (corps des skills, prompts des agents) en anglais. La langue d'un plugin généré se choisit à l'interview.

- Contrôle : relecture ; le cadrage porte la ligne « langue du plugin ».
- Raison : Soon lit en français ; les consignes internes sont lues par le modèle.
- Source : Soon (section « Langue »).

### M23. Gestes

Restent à Soon : fusionner, pousser sur `main`, pousser en force, réécrire un historique publié, poser une étiquette ou créer une release, supprimer un dépôt, modifier la marketplace `soon` hors d'une publication ou d'un travail sur le catalogue. La marketplace `soon` ne change que pendant une publication, par `/plugin-forge:release`, ou un travail sur le catalogue (M27), par `/plugin-forge:marketplace`, chacun ouvert par sa commande — `forge.sh release-open`, `forge.sh market-open` — après l'accord de Soon sur son plan, et refermé ensuite. Un geste sortant — push d'une branche, pull request, création de dépôt — attend l'accord : le « Oui » sans note de Soon à « Approuver le plan ? », inscrit dans `PLAN.md` par le hook, lié à l'empreinte de `CADRAGE.md`. Claude ne remplit jamais la réponse et n'écrit jamais la ligne.

- Contrôle : les hooks `guard.sh` et `accord.sh` de plugin-forge, testés sur entrées simulées (`tests/hooks/`) ; `tests/integration/test_release.sh` et `tests/integration/test_market.sh` : `release-open` et `market-open` refusent sans l'accord de Soon sur le plan.
- Raison : un seul accord, donné par Soon et par lui seul ; la garde arrête un geste tapé par erreur, pas un contournement délibéré.
- Source : `hook-pretooluse-decision`, `hook-posttooluse-input`, `askuserquestion-answers-not-set-by-claude`, `cli-plugin-tag` ; `askuserquestion-posttooluse-response` et `askuserquestion-prefill-visible` (à vérifier : relevés par plugin-plugin sur Claude Code 2.1.316, absents de la documentation du jour — secours : `forge.sh accord-line`, que Soon colle lui-même).

## Contexte

### M24. Mémoire à l'usage

Un plugin peut tenir un état pour ses utilisateurs, d'une session à l'autre : sa mémoire à l'usage. Ce n'est pas `docs/memoire/`, la mémoire de sa fabrication (M6). C'est un choix de l'interview, consigné à la ligne « mémoire à l'usage » du cadrage : un plugin à geste unique n'en porte pas.

`forge.sh add <dir> usage-memory <nom> --scope <user|project>` pose le script d'état `scripts/<nom>.sh`, en bash seul (`path`, `show`, `set`, `forget`, `check`). Sa deuxième ligne est le marqueur `# usage-memory: scope=<user|project> max=<n>`. L'état est un fichier Markdown : un titre, puis une ligne datée par clé, `- <clé> : <valeur> — <AAAA-MM-JJ>`.

Portée `user` : l'état vit sur le poste de l'utilisateur, dans `${XDG_DATA_HOME:-~/.local/share}/<plugin>/<nom>.md`. Portée `project` : dans le projet, sous `.claude/<plugin>/<nom>.md` ; l'ignorer ou le versionner est le choix du projet, le README le dit. Jamais dans le dossier du plugin, jamais sous `${CLAUDE_PLUGIN_DATA}`. En portée `project`, le skill passe le dossier du projet au script : `CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/<nom>.sh"`.

L'état est borné : `<n>` lignes d'état — 100 au plus, 40 par défaut —, 200 octets par ligne et 8 000 octets pour le fichier. Une valeur trop longue est coupée entre deux caractères ; au-delà d'une borne, la ligne la plus anciennement écrite sort, et le script la nomme. Aucun secret ni identifiant n'y est consigné : le fichier est en clair, et le hook de reprise le rend tel quel au contexte.

Chaque script d'état a son test, `tests/integration/test_usage_<nom>.sh`, qui écrit, borne et fausse un état dans un dossier temporaire, avec le contrôle de forme partagé `tests/usage-form.sh`.

- Contrôle : `check` — `[mémoire à l'usage]` : le marqueur, sa portée et sa borne, la ligne du script qui dit où vit l'état, les bornes que le script tient ; `[harnais]` : le test de l'état et `tests/usage-form.sh` ; le test de l'état, dans la suite du plugin ; l'absence de secret : relecture.
- Raison : le dossier du plugin change à chaque mise à jour et celui de `${CLAUDE_PLUGIN_DATA}` disparaît à la désinstallation — un état qui y vivrait serait perdu ; au-delà de 10 000 caractères, ce qu'un hook ajoute au contexte est remplacé par un aperçu, donc un état borné est rendu en entier ; le hook reçoit le dossier du projet, pas une commande lancée par l'outil Bash — sans ce dossier passé par le skill, l'un lirait ailleurs que là où l'autre écrit.
- Source : `data-plugin-root-changes`, `data-dir-lifecycle`, `hook-additional-context-cap`, `hook-env-project-dir` ; `data-path-variables-not-in-bash-tool` et `skill-project-dir-substitution` (à vérifier : dits par la documentation du jour, aucune sonde gratuite ne les prouve — secours : le skill passe lui-même le dossier du projet au script et, si la référence n'est pas substituée, le script retombe sur le dossier courant) ; Soon (« mémoire à l'usage d'un plugin généré » : la portée, la forme, la borne et le test).

### M25. Hook de reprise

Un hook de reprise rend à une session qui démarre ce que le disque sait : dans un plugin généré, l'état d'une mémoire à l'usage (M24) ; dans plugin-forge, le point de reprise lu dans `docs/memoire/` (M6). C'est un choix de l'interview : une mémoire à l'usage sans hook de reprise n'est pas un écart.

Il est câblé sur `SessionStart` pour toutes les sources, traitées de la même façon : `startup|resume|clear|compact|fork`. Sans rien à rendre il n'imprime rien, sur les seuls builtins de bash, en moins de 10 ms. Il est fail-open : `"onFailure": "continue"` dans `hooks/hooks.json`, `# Fail-open` en tête du script, et il sort toujours 0 — au pire il n'imprime rien. Tout hook sur `SessionStart` est fail-open, de reprise ou non. Ce qu'il imprime est du texte simple, que la plateforme ajoute au contexte, borné sous les 10 000 caractères qu'elle garde : 9 700 octets au plus pour le hook d'un plugin généré, en-tête compris ; 4 000 octets et 60 lignes pour celui de plugin-forge. Il n'écrit rien, nulle part. Il a son test sur entrées simulées, sans session (`tests/hooks/test_<nom>.sh`).

`forge.sh add <dir> resume <nom> --skill <skill>` pose le hook d'un plugin généré, son entrée, son test et la règle de bascule (M26). Sa deuxième ligne est le marqueur `# usage-resume: memory=<état> skill=<skill>` ; il lit l'état là où le script d'état l'écrit ; il y a un seul hook de reprise par état.

Un hook à réveil n'est pas un hook de reprise : il ne rend rien au contexte, il remet au travail une session qui démarre. C'est un hook à script sur `SessionStart` dont l'entrée porte `"asyncRewake": true` : il tourne en arrière-plan chaque fois que l'événement se produit, et son code de sortie 2 réveille la session, même au repos, à qui la plateforme montre ce qu'il a écrit sur stderr. Ce code 2 ne bloque rien, pas plus qu'ailleurs sur `SessionStart` : c'est un signal, sa seule sortie autre que 0. Le hook reste fail-open — `# Fail-open` en tête du script, `"onFailure": "continue"` dans `hooks/hooks.json`, déclaré comme pour tout hook bien que le champ soit sans effet sur un hook d'arrière-plan — et un échec ne sort jamais 2 : au pire le hook sort 0 et ne réveille rien. Il déclare `timeout`, que la plateforme lui applique. Son texte énonce des faits que la session peut vérifier, jamais un ordre, et ne parle jamais au nom de l'utilisateur. Hors périmètre il est muet comme tout hook (M9), et il a son test sur entrées simulées. La règle « il sort toujours 0 » vaut pour les hooks de reprise, et son contrôle, « aucune sortie autre que 0 », pour ceux que leur marqueur désigne : un hook à réveil n'en est pas un. `forge.sh add` ne pose aucun hook à réveil dans un plugin généré : celui de plugin-forge sert la relève de ses sessions (M26).

- Contrôle : `check` — `[hooks]` : sur `SessionStart`, une entrée `block` ou un script qui se dit fail-closed ; `[harnais]` : le test du hook ; `[reprise]` : le marqueur, l'état et le skill qu'il nomme, la ligne qui dit où il lit, le câblage sur `SessionStart` pour toutes les sources, un seul hook par état, aucune sortie autre que 0 ; le test du hook mesure le chemin muet et prouve la borne, la sortie 0 et l'absence d'écriture. Un hook à réveil : `[hooks]` et `[harnais]` comme tout hook sur `SessionStart` — `timeout` et `onFailure` déclarés, jamais `block`, jamais fail-closed, son test — ; ce test prouve le chemin muet, la sortie 2 du seul réveil et la sortie 0 de tout échec ; son texte : relecture.
- Raison : une session neuve, reprise, vidée ou sortie d'une compaction ne sait que ce qu'on lui rend ; un hook de plugin s'exécute dans toute session, d'où le chemin muet ; ni le code 2 ni `block` n'arrêtent une session à son démarrage, donc un hook qui s'y dit fail-closed promet ce que la plateforme ne tient pas ; au-delà de 10 000 caractères, elle ne donne plus qu'un aperçu ; un hook à réveil qui sortirait 2 sur un échec réveillerait une session pour rien, et celui qui dépasse son délai est coupé ; une session neuve suit des faits qu'elle peut vérifier et refuse un ordre qui se donne pour celui de son utilisateur.
- Source : `hook-sessionstart-sources`, `hook-sessionstart-context`, `hook-additional-context-cap`, `hook-sessionstart-exit-2-proceeds`, `hook-on-failure`, `hook-plugin-fires-every-session`, `hook-async-rewake-field`, `hook-async-rewake-timeout`, `hook-async-rewake-sessionstart` ; `hook-sessionstart-clear-compact` (à vérifier : dit par la documentation du jour, aucune sonde gratuite ne lance `/clear` ni une compaction — secours : le hook traite toute source de la même façon) ; `hook-async-rewake-wakes` et `hook-wake-text-facts-not-order` (à vérifier : le réveil est dit par la documentation du jour sans qu'une sonde gratuite donne le tour de modèle qu'il déclenche, et la conduite d'une session devant le texte, vue sur ce poste, n'est pas documentée — secours : une session qui n'est pas réveillée, ou qui ne suit pas le texte, reste au repos avec son point de reprise, et un mot de l'utilisateur suffit) ; Soon (« mécanismes de contexte dans un plugin généré », « besoin changement de session »).

### M26. Bascule

Dans un travail long, l'état sur le disque fait foi et un contexte ne fait qu'une unité de travail : l'unité finie, l'état est écrit, et l'unité suivante part d'un contexte neuf — un sous-agent, ou une session neuve — qui commence par relire l'état. Le seuil de la bascule est une frontière lue sur le disque, la fin d'une unité. Aucune règle ne dépend d'une mesure du remplissage du contexte, et rien ne lit le transcript. Rien, depuis l'intérieur d'une session, ne vide ni ne compacte son contexte : `/clear` et `/compact` restent des gestes de l'utilisateur, et ce qui change de session à sa place le fait du dehors.

Dans plugin-forge, l'unité est l'étape du plan. À la frontière d'étape, `forge.sh handoff` donne la consigne bornée de l'étape suivante, pour un contexte neuf, et refuse tant qu'une étape est en cours. Ce contexte neuf est d'ordinaire un sous-agent, une étape à la fois : le travail autonome ne s'arrête jamais pour demander `/clear`. `forge.sh relay` enchaîne une session `claude -p` neuve par étape : une dépense, sur demande de Soon seulement et sous plafond, que la ligne « relais payant » du cadrage autorise.

Une session neuve prend aussi la relève : après un `/clear` de Soon, à tout moment, étape en cours comprise, ou ouverte par le lanceur. Le hook à réveil (`hooks/scripts/wake.sh`, M25) la réveille là où le disque dit qu'un travail autonome est en cours — un dépôt géré, en phase travail, sous un accord valide — et là seulement : jamais à l'ouverture ordinaire de `claude`, ni dans un sous-agent, une session `claude -p` ou une session du relais, et trois fois au plus pour un même état. Son texte énonce des faits lus sur le disque — le plugin, sa phase, la ligne d'accord mot pour mot, l'étape suivante — et nomme `forge.sh takeover`. Cette commande recontrôle la phase et l'accord : sans eux elle refuse, et rien ne démarre seul ; sinon elle donne la consigne de l'étape en cours, reprise, ou de la suivante, à la session, qui la fait elle-même, la marque faite et la commite. Sans réveil, la session reste au repos avec son point de reprise (M25), et un mot de Soon suffit.

Sous le lanceur — `scripts/atelier.sh`, que `forge.sh atelier-install` pose sur le poste et que Soon lance depuis un terminal, à la place de `claude` —, une session fait une étape. `forge.sh step … done` note la frontière atteinte ; le hook `Stop` (`hooks/scripts/yield.sh`) pose la marque quand cette session s'arrête à la frontière, l'étape commitée, sans tâche d'arrière-plan en cours ; le lanceur ferme alors la session — SIGTERM, puis SIGKILL après un délai — et en ouvre une neuve, que le réveil met au travail. Le hook `Stop` ne bloque jamais un arrêt et ne dit rien à la session : il sort 0 et n'imprime rien. Rien n'est câblé sur `SessionEnd` : une session qui se termine n'a rien à sauver, l'état est déjà sur le disque. Le lanceur refuse de partir depuis l'intérieur de Claude, plafonne ses relances, et s'arrête quand Soon quitte Claude.

Dans un plugin généré, c'est la règle de bascule que `forge.sh add <dir> resume` ajoute aux règles clés du skill nommé : elle nomme la commande de l'état et le hook qui le rend. Le réveil et le lanceur sont ceux de plugin-forge : ils servent ses sessions, donc tout plugin en cours de création ou de modification.

- Contrôle : dans un plugin généré, `check` (`[reprise]` : la règle de bascule du skill que le hook nomme) ; dans plugin-forge, la suite : `tests/integration/test_handoff.sh` et `tests/integration/test_relay.sh` pour la consigne et le relais, `tests/hooks/test_wake.sh` pour le réveil — son périmètre, son texte, son plafond —, `tests/integration/test_takeover.sh` pour la relève — ses refus, sa consigne, sa trace —, `tests/hooks/test_yield.sh` pour la marque, jamais posée au milieu d'une étape ni au prix d'un arrêt bloqué, et `tests/integration/test_atelier.sh` pour le lanceur, devant un faux `claude` ; qu'un contexte neuf soit bien pris à chaque unité, et qu'une session réveillée suive le texte : relecture et essai en session réelle, l'outil ne le refuse pas.
- Raison : rien ne donne à un hook le remplissage du contexte, et le transcript ne se lit pas ; une compaction résume ce que le contexte portait, pas ce que le disque porte ; ni Claude, ni un hook, ni un skill ne vide ou ne compacte le contexte, d'où le `/clear` de Soon, qui ouvre une session neuve, et un lanceur qui ferme et rouvre `claude` du dehors ; l'accord de Soon sur le plan couvre le travail autonome quelle que soit la session, et une session neuve suit des faits qu'elle peut vérifier là où elle refuse un ordre, d'où un texte de faits et une commande qui les recontrôle ; ouvrir `claude` pour autre chose ne doit rien lancer ; une session en pause sur une tâche d'arrière-plan n'est pas finie et une étape non commitée n'est pas une frontière, d'où une marque posée seulement quand l'entrée du hook et le disque le disent.
- Source : `context-fill-no-hook-measure`, `hook-env-session-id`, `hook-env-claudecode`, `hook-exit-2-per-event` ; `context-fill-exceptions`, `context-transcript-format-internal`, `context-clear-compact-not-scriptable`, `agent-fresh-context` et `agent-shares-session-id` (à vérifier : dits par la documentation du jour, aucune sonde gratuite ne les prouve — secours : le seuil est la frontière lue sur le disque et rien ne lit le transcript, un contexte neuf est un sous-agent par unité ou une session neuve, et la règle tient par la consigne des skills et par le relais, non par un refus de l'outil) ; `hook-async-rewake-wakes`, `context-clear-starts-new-session`, `hook-wake-text-facts-not-order` et `hook-sessionstart-not-in-subagent` (à vérifier : le réveil et `/clear` sont dits par la documentation du jour sans sonde gratuite qui les prouve, la conduite d'une session réveillée et l'absence de `SessionStart` dans un sous-agent ne sont pas documentées, c'est ce qui a été vu sur ce poste — secours : une session qui n'est pas réveillée, ou qui ne suit pas le texte, reste au repos avec son point de reprise, et un mot de Soon suffit, `forge.sh takeover` relisant tout sur le disque, et le hook à réveil se tait de lui-même devant une entrée qui porte `agent_id`) ; `hook-stop-input`, `hook-sessionend-reasons`, `context-bash-tool-session-env`, `hook-env-entrypoint` et `cli-sigterm-ends-session` (à vérifier : l'entrée du hook `Stop`, les raisons de `SessionEnd` et l'environnement de l'outil Bash sont dits par la documentation du jour sans sonde gratuite qui les prouve en entier, `CLAUDE_CODE_ENTRYPOINT` et l'effet de SIGTERM ne sont pas documentés, la sonde ou ce qui a été vu sur ce poste en tient lieu — secours : sans `background_tasks` dans l'entrée d'un hook `Stop` rien ne dit qu'une tâche tourne, le lanceur reste le choix de Soon et un `/clear` demeure, rien n'est câblé sur `SessionEnd`, une frontière notée sans la session qui s'arrête ne pose aucune marque, sans `CLAUDE_CODE_ENTRYPOINT` le relais marque ses propres sessions par `PLUGIN_FORGE_RELAY`, et un `claude` que SIGTERM ne ferme pas reçoit SIGKILL après le délai, l'état étant sur le disque) ; Soon (« mécanismes de contexte dans un plugin généré », « chaîne claude -p », « besoin changement de session », « lanceur »).

## Catalogue

### M27. Catalogue soon

La marketplace `soon` est le dépôt `soonlysoul/claude-plugins`. Un travail sur ce catalogue se fait dans une copie complète du dépôt, jamais dans celle que Claude Code tient à jour sous `~/.claude/plugins/` ; par défaut `$(forge.sh market-home)/claude-plugins`. Elle est ouverte par `forge.sh market-open` sous l'accord valide de Soon sur un plan de catalogue, et refermée par `forge.sh market-close`. Ce plan et sa mémoire vivent sur le poste, en mode « catalogue », sous `${XDG_DATA_HOME:-~/.local/share}/plugin-forge/marketplace/docs/memoire/` (`forge.sh market-home`) ; le plan et le bilan partent aussi dans le corps de la pull request. Un plan, une branche et une pull request : tous ses changements partent ensemble.

Une entrée liste un plugin par son dépôt, du même nom : `{"source": "github", "repo": "<propriétaire>/<nom>"}`, sans version — elle ne vit que dans `plugin.json` (M4) —, avec la description de son `plugin.json`, jamais écrite à la main (`forge.sh market-add`, `forge.sh market-sync`).

Retirer un plugin, c'est retirer son entrée et renvoyer son nom, dans `renames`, vers null ou vers son successeur déjà au catalogue (`forge.sh market-remove`). `renames` est un historique en ajout seul : une clé s'ajoute, aucune ne change, et un successeur n'est pas lui-même une clé de `renames`. `forceRemoveDeletedPlugins` se pose au choix de Soon (`--force-remove`).

Restent à Soon les fusions, la suppression des branches fusionnées, l'archivage des dépôts retirés et les désinstallations sur ses postes : `forge.sh market-commands` les donne au bilan, dans l'ordre, et n'en exécute aucune.

- Contrôle : la suite — `tests/integration/test_market.sh` (ouverture sous l'accord, refus de la copie de Claude Code, forme d'une entrée, retrait, chaînes de `renames`, commandes de Soon) et `tests/hooks/test_guard.sh` (une copie fermée ne se modifie pas) ; `forge.sh market-status <copie>`, en lecture seule, sortie 1 sur un écart ; `claude plugin validate <copie> --strict`.
- Raison : le catalogue public reste sans fichier de travail, et une copie supprimée n'emporte pas la mémoire ; la copie de Claude Code est écrasée à chaque mise à jour ; des pull requests parallèles touchent des lignes voisines et se mettent en conflit ; une version dans l'entrée diverge de celle de `plugin.json`, qui l'emporte ; une description écrite à la main dérive ; un nom retiré sans `renames` laisse sur chaque poste un plugin introuvable, et Claude Code suit `renames` depuis le nom le plus ancien, par ses clés avant les entrées — une clé réécrite rompt la migration ; ce que la mise à jour du catalogue fait sur un poste n'est pas prouvé, d'où les désinstallations de secours.
- Source : `marketplace-github-source`, `marketplace-version-in-plugin-json`, `marketplace-renames`, `marketplace-renames-chain-keys-first`, `marketplace-renames-entry-mapped-null`, `marketplace-force-remove-deleted`, `marketplace-force-remove-boolean` ; `marketplace-force-remove-effect` et `marketplace-renames-effect` (à vérifier : dits par la documentation du jour, seule une vraie mise à jour du catalogue sur un poste les prouve — secours : `forge.sh market-commands` donne les désinstallations, et l'installation d'un successeur, que Soon lance sur chaque poste après `claude plugin marketplace update soon`) ; Soon (« mode marketplace », « retrait d'un plugin », « dépôts retirés », 2026-12-08, et l'emplacement de la mémoire du catalogue, dans le plan qu'il a approuvé le 2026-12-08).
