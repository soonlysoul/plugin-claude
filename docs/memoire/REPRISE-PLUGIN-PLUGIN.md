# Reprise de plugin-plugin

Inventaire du 2026-12-07 : `soonlysoul/plugin-plugin` 1.0.0 (commit `96ab13f`), lu sans rien y écrire, face à la documentation officielle du jour (`code.claude.com/docs`, pages plugins, skills, sub-agents, hooks, mcp, output-styles, plugin-evals) et à Claude Code 2.1.337 (`claude plugin validate`, `claude plugin details`). Pour chaque élément : **garder** tel quel, **adapter**, ou **abandonner**, avec la raison.

## Méthode

| Élément de plugin-plugin | Sort | Raison |
| --- | --- | --- |
| Inventaire sans question (`pp.sh inventory`) | Garder | Ce qui se lit seul ne se demande pas : dossier, git, plugins et skills installés, noms pris dans `soon`. S'y ajoutent la mémoire `docs/memoire/` et les leçons. |
| Une question par appel, seulement celles qui changent le résultat | Garder | `docs/QUESTIONS.md`. La borne passe de 5–8 à 5–10, proposition de générer à la dixième (demande de Soon). |
| `AskUserQuestion` pour un choix, recommandée en tête, texte pour une question ouverte | Garder | Confirmé par la doc du jour : 1 à 4 questions, options à libellé et description. |
| Sources `[dit]` / `[ajouté]` / `[hypothèse]` | Adapter | `[ajouté]` devient `[proposé]` (demande de Soon) ; chaque ligne porte aussi sa date. |
| Un seul accord, « Non » puis « Oui », aucune recommandée, jamais rempli par Claude | Garder | L'accord porte sur le plan (`PLAN.md`) au lieu de la fiche. |
| « ça suffit, génère » : le reste en hypothèses | Garder | — |
| Mode hypothèses sans `AskUserQuestion` : générer, ne rien commiter | Garder | Doc du jour : l'outil est retiré à tout sous-agent, et à `-p` sans hôte de permission. S'y ajoute « ne rien pousser ». |
| Chaque test vu rouge puis vert | Garder | La sortie rouge et la sortie verte vont au journal : commande, code, ligne décisive. |
| Copies faussées (« les tests discriminent ») | Adapter | Gardé pour la garde et l'outil, par une variable `PLUGIN_UNDER_TEST` ; les copies vivent dans un dossier temporaire, jamais dans le dépôt (incident `case.yaml` de la phase 28). |
| Un commit local par étape, sans accord à part | Garder | Un commit local se défait ; il n'est jamais poussé avant la livraison. |
| Blocage : même commande en échec deux fois, prérequis absent | Adapter | S'ajoutent : besoin hors cadrage, geste irréversible hors plan, dépense non prévue. Le blocage n'arrête plus tout : on passe à l'étape indépendante suivante (demande de Soon). |
| Ne jamais pousser, jamais de PR (skill `new`) | Abandonner | Le successeur livre : push sur une branche puis PR, après l'accord unique. Fusion, étiquette et release restent à Soon. |
| Accord à part pour chaque geste sortant (`[outgoing]`) | Abandonner | Le plan liste les gestes sortants ; l'accord unique les couvre. |
| Bilan depuis le disque | Garder | S'y ajoutent la PR et les leçons ajoutées. |

## Modèle (`docs/MODEL.md`)

| Règle | Sort | Raison |
| --- | --- | --- |
| R1 nom `plugin-<domaine>` | Garder | Convention de Soon. Fait nouveau (2.1.337) : le validateur avertit d'un nom où `claude` ou `anthropic` est un mot entier, et `--strict` échoue ; c'est le cas de `plugin-claude` (question posée à Soon). |
| R2 dépôt dédié, plugin à la racine | Adapter | Convention de Soon, appliquée aux plugins de Soon. Un plugin tiers peut vivre dans un sous-dossier d'une marketplace : question posée à Soon. |
| R3 manifeste réduit à sept champs | Adapter | La doc du jour ajoute `displayName`, `defaultEnabled`, `engines`, `dependencies`, `network`, `userConfig`, `channels`, `metadata`, les clés de composants et `experimental`. Un champ que la plateforme connaît n'est plus un écart ; un champ inconnu le reste (avertissement, donc échec strict). |
| R4 marketplace locale `source: "./"` | Garder | La validation de la racine couvre alors marketplace et `plugin.json` (doc : 2.1.289 ou plus). |
| R5 fichiers de la racine (PROGRESS, FICHE, quatre documents de `docs/`) | Adapter | `PROGRESS.md` et `docs/FICHE.md` sont remplacés par `docs/memoire/`. LICENSE, README, CHANGELOG, `.gitignore` restent ; un CLAUDE.md à la racine reste un écart (avertissement du validateur). Les quatre documents de `docs/` deviennent facultatifs : le README porte installation, usage et sécurité tant qu'il suffit. |
| R6 arborescence fermée | Adapter | S'ouvre aux dossiers que la plateforme lit : `commands/`, `monitors/`, `output-styles/`, `themes/`, `workflows/`, `bin/`, `.lsp.json`. Un dossier qui ne sert aucun composant reste un écart. |
| R7 forme des hooks (exec, `timeout`, `onFailure`, fail-open / fail-closed) | Garder | Confirmé par la doc du jour : forme exec avec `args`, `onFailure` depuis 2.1.295, sans effet sur Stop, SubagentStop, TaskCompleted, TeammateIdle. Les types `http`, `mcp_tool`, `prompt` et `agent` deviennent possibles, coût annoncé à l'interview. |
| R8 hook inerte hors de son contexte | Garder | Un hook de plugin se déclenche dans toutes les sessions (doc : « When plugin hooks fire »). |
| R9 scripts (`#!/usr/bin/env bash`, `bash -n`) | Garder | NixOS n'a pas de `/bin/bash`. |
| R10 skills (en-tête, 1 536 caractères, consignes clés en tête, parcours) | Adapter | Limites confirmées : 1 536 caractères, 5 000 tokens rattachés par skill après compaction, 25 000 en tout. Le parcours « Interview puis Fiche » devient « Interview, Cadrage, Plan, Accord ». Les champs d'en-tête que la doc liste sont tous admis (`allowed-tools` compris, signalé par l'audit car il accorde sans restreindre). |
| R11 agents (cinq champs stricts, jamais `Agent`) | Adapter | La doc admet aussi `effort`, `maxTurns`, `autoCompactWindow`, `disallowedTools`, `skills`, `memory`, `background`, `omitClaudeMd`, `isolation`, `experimental.cacheTtl` ; `permissionMode`, `hooks`, `mcpServers` et `initialPrompt` sont ignorés dans un plugin. Un sous-agent peut en lancer d'autres (trois niveaux) : `Agent` n'est plus interdit par la plateforme. `tools` toujours déclaré reste la règle (omis, l'agent hérite de tout). |
| R12 chemins par `${CLAUDE_PLUGIN_ROOT}` | Garder | Substitué dans le corps des skills, commandes et agents, dans les hooks, MCP, LSP et moniteurs. `${CLAUDE_PLUGIN_DATA}` s'y ajoute. |
| R13 déclaration MCP seulement | Adapter | Le code d'un serveur MCP devient possible (exclusion `mcp-code` levée), comme les paquets `.mcpb`. La règle « rien ne s'installe au démarrage, aucun secret en clair » reste. |
| R14 harnais (`tests/run-all.sh`, 0/1/2, sans session) | Garder | S'y ajoute le test de forme de la mémoire. |
| R15 hygiène (parasites, identifiants en clair) | Garder | S'étend à `docs/memoire/` et aux leçons. |
| R16 coût en contexte (1 000 tokens, 150 par composant) | Garder | Mesuré par `claude plugin details` (sondé le 2026-12-07 : compte aussi un skill à `disable-model-invocation: true`, donc une majoration). |
| R17 langues | Garder | La langue d'un plugin généré se choisit à l'interview. |
| R18 style des composants ajoutés | Garder | La description dit le cas d'usage, les phrases de déclenchement et la frontière, sans résumer le déroulé. |
| Exclusions (`mcp-code`, `channel`, `lsp`, `output-style`, `command`, `plugin-option`, `plugin-dependency`) | Abandonner | Le successeur couvre tout ce que la plateforme accepte. La liste devient une table des composants avec, pour chacun, sa forme, son test et son coût. |
| « Écarté du modèle » (hooks à prompt, agent valideur…) | Adapter | Les hooks à prompt et à agent deviennent possibles, coût annoncé. `version` dans l'en-tête d'un skill reste hors plateforme. |
| Refus d'un plugin hors modèle (`add` refuse, `check` conclut « réécriture ») | Abandonner | Le successeur modifie tout plugin et le met au modèle, en commits séparés et premiers. |

## Composants et outils

| Élément | Sort | Raison |
| --- | --- | --- |
| Skill `new` | Adapter | Garde l'inventaire, l'interview et la reprise ; la fiche devient cadrage puis plan ; va jusqu'à la PR. |
| Skill `add` | Adapter | Devient `change` : ajouter un composant n'est qu'un cas de modification, sur tout plugin, avec audit et mise au modèle. |
| Skill `check` | Garder | Lecture seule. Ne conclut plus qu'un plugin est hors d'atteinte. |
| Skill `release` | Adapter | Garde la répétition (version, CHANGELOG, README, entrée de marketplace). Ne publie plus geste par geste : il prépare des PR ; étiquette et fusions restent à Soon, commandes exactes au bilan. |
| Skill `reaudit` | Garder | Sur demande, après une mise à jour de Claude Code. S'y ajoute la comparaison des sortes de composants que le validateur déclare (`provides`). |
| Hook `gesture-guard` (573 lignes, lexeur de shell, annonce consommée une fois) | Adapter | Devient une garde plus courte : elle refuse la liste fermée des gestes interdits, sans annonce ni consommation. Elle garde le test du contexte en builtins, l'inertie ailleurs et le refus d'une réponse pré-remplie. |
| Hook `consent-capture`, `scripts/lib/consent.sh`, `.plugin-plugin/pending`, `consents.log`, `approvals.log`, annonces à 24 heures | Abandonner | Un accord par geste n'a plus d'objet. Remplacé par un hook de quelques lignes qui inscrit lui-même l'accord unique dans `PLAN.md`, lié à l'empreinte du cadrage ; la garde exige cette ligne avant tout geste sortant. Même garantie — rien ne sort sans un « Oui » de Soon que Claude n'écrit pas —, sans état caché ni délai. |
| Hook `doc-status-guard` (document approuvé puis modifié repasse en revue) | Abandonner | L'accord est lié à l'empreinte de `CADRAGE.md` : un cadrage modifié n'a plus d'accord valide, sans hook de plus. Le plan, lui, peut changer après l'accord. |
| Hook `artifact-check` (défaut de forme signalé à l'écriture) | Abandonner | La suite et `check` relèvent les mêmes défauts à chaque étape ; un hook de moins dans toutes les sessions. À rouvrir si des défauts de forme passent entre deux étapes. |
| `scripts/pp.sh` (3 283 lignes) | Adapter | Un outil déterministe reste nécessaire, testé sans session. Il est réécrit plus petit, découpé en bibliothèques ; les commandes de publication geste par geste (`publish`, `mount`) et `rebuild` disparaissent. |
| `scripts/facts/` (140 faits datés, sondes, instantanés) | Adapter | Le format (identifiant, énoncé, version, date, source, façon de revérifier, statut, sonde) est gardé. Les faits sont repris seulement une fois revérifiés le 2026-12-07 par la doc ou une sonde ; les faits propres aux évaluations payantes et à `plugin-dev` ne sont pas repris. |
| `scripts/scaffold/` et `templates/` | Adapter | La charpente d'un plugin généré pose `docs/memoire/` au lieu de `PROGRESS.md` ; les gabarits PRD et ARCHITECTURE ne sont pas repris (le cadrage et le plan en tiennent lieu). |
| `tests/` : `lib.sh`, `run-all.sh`, plugins d'essai fabriqués (`helpers/foreign.sh`) | Garder | La suite ne lit aucun plugin réel (`test_independence`). Le faux plugin tiers s'écrit dans la suite. |
| Durée de la suite (235 à 280 s après la phase 28, 895 s avant) | Adapter | Viser une suite courte : moins de tests d'intégration lourds, suites en parallèle gardées, hooks mesurés seuls. |
| Budget de contexte permanent (1 000 tokens, échec au-delà) | Garder | `release` et `reaudit` gardent `disable-model-invocation: true`. |
| `evals/` (cas par skill, lancés sur demande) | Adapter | Cas écrits et contrôlés sans coût ; lancés seulement si l'interview les retient, sous un plafond (`claude plugin eval --max-cost-usd`, doc du jour). L'estimation compte les sessions : cas × passes × bras (leçon de la phase 28). |
| `.claude/` du dépôt (gabarit de projet, quatre hooks locaux) | Abandonner | Hors du plugin ; la garde du plugin et la suite suffisent. |

## Mémoire

| Élément | Sort | Raison |
| --- | --- | --- |
| `PROGRESS.md` (1 747 lignes, 253 Ko) | Abandonner | Remplacé par `ETAT.md` (40 lignes au plus, réécrit à chaque étape), `JOURNAL.md` (une ligne par fait, compacté au-delà de 300 lignes) et `DECISIONS.md`. Git garde le détail. |
| `docs/FICHE.md` (lignes fixes, point de reprise) | Adapter | Devient `CADRAGE.md` ; le point de reprise est `ETAT.md`, lu en premier. |
| `.plugin-plugin/decisions.md` (décisions déléguées) | Adapter | Devient `DECISIONS.md`, versionné, ajouts seulement, avec alternatives écartées, qui a tranché, révisable ou non. |
| `.plugin-plugin/` ignoré par git | Abandonner | La mémoire est versionnée dans le dépôt ; plus d'état caché. Un plugin qui en porte un est importé (`docs/FICHE.md`, `PROGRESS.md`, `.plugin-plugin/`), sans rien perdre. |
| Point de reprise écrit à chaque étape (`checkpoint`) | Garder | `ETAT.md` et la ligne de statut de l'étape dans `PLAN.md`. |
| Leçons d'une construction à l'autre | Adapter | plugin-plugin les gardait dans son propre `PROGRESS.md`. Elles vont dans `LECONS.md`, partagé entre tous les plugins, hors du cache du plugin. |

## Leçons de plugin-plugin reprises

- Un test a commité dans le dépôt du plugin lui-même (phase 11) : tout test qui lance git travaille dans un dossier temporaire, par `git -C`, jamais par le dossier courant.
- `claude plugin eval` a pris des copies d'essai pour des cas du plugin (phase 28) : aucune copie d'essai ne reste dans le dépôt.
- Une mesure de latence dépend de la charge de la machine (phases 25 et 28) : médiane de plusieurs passages, hooks mesurés seuls, avant les suites en parallèle.
- Le coût annoncé des évaluations était faux d'un facteur cinq (phase 28) : compter les sessions avant d'annoncer un prix.
- La garde a bloqué une commande qui ne faisait que citer un mot gardé (phase 25) : seules les commandes exécutées sont jugées, pas le texte entre guillemets.
- Un skill à `disable-model-invocation: true` ne se lance pas par l'outil Skill (phase 28) : `release` et `reaudit` se tapent, Claude ne les enchaîne pas.
