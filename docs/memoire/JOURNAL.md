# Journal — plugin-claude

Une ligne par fait : date | étape | commande | code de sortie | ligne décisive. Ajouts seulement ; au-delà de 300 lignes, compacter en un résumé daté.


## Résumé au 2026-12-09
- étape inventaire : 14 faits, 2 en échec, du 2026-12-07 au 2026-12-07 ; dernier : doc sub-agents, workflows, hooks#subagentstart → 0
- étape plan : 2 faits, 0 en échec, du 2026-12-07 au 2026-12-07 ; dernier : forge.sh plan-new → -
- étape accord : 2 faits, 0 en échec, du 2026-12-07 au 2026-12-07 ; dernier : AskUserQuestion « Approuver le plan ? » → 0
- étape 1 : 14 faits, 4 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 2 : 10 faits, 3 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 3 : 11 faits, 3 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 5 : 23 faits, 3 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 8 : 29 faits, 16 en échec, du 2026-12-07 au 2026-12-08 ; dernier : bash tests/integration/test_resume.sh → 0
- étape 7 : 14 faits, 4 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 9 : 5 faits, 2 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 6 : 16 faits, 3 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 4 : 17 faits, 3 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 11 : 7 faits, 3 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 10 : 10 faits, 5 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 12 : 3 faits, 1 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 13 : 5 faits, 2 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 14 : 6 faits, 3 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash tests/run-all.sh → 0
- étape 15 : 3 faits, 1 en échec, du 2026-12-07 au 2026-12-07 ; dernier : bash -c n=$(gh api "repos/soonlysoul/plugin-claude/pulls?head=soonlysoul:ccr-1d15b1e4-uabpsb&state=open" --jq ".[0].number // empty"); [[ -n $n ]] && echo "PR #$n ouverte vers main pour la branche ccr → 0
- étape audit : 1 faits, 0 en échec, du 2026-12-07 au 2026-12-07 ; dernier : forge.sh audit → 0
- étape bascule : 5 faits, 0 en échec, du 2026-12-07 au 2026-12-07 ; dernier : forge.sh handoff → -

2026-12-08 | 8 | bash tests/hooks/test_resume.sh | 0 | hook de reprise : 141 réussis, 0 échoués, 1 sautés
2026-12-08 | 8 | bash tests/integration/test_check.sh | 1 | contrôle des écarts au modèle : 106 réussis, 6 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_check.sh | 1 | contrôle des écarts au modèle : 79 réussis, 33 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_model.sh | 0 | modèle docs/MODELE.md : 110 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_check.sh | 0 | contrôle des écarts au modèle : 112 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_memory.sh | 0 | mémoire docs/memoire/ : 126 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 78 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash scripts/forge.sh reaudit | 0 | bilan : 79 sonde(s), 79 ok, 0 écart(s), 49 fait(s) à revérifier — Claude Code 2.1.339
2026-12-08 | 8 | bash tests/run-all.sh | 1 | suite rouge : 33 réussies, 1 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 8 | bash tests/static/test_parcours.sh | 1 | règles du parcours : gestes sous accord valide, un contexte par étape : 39 réussis, 2 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_parcours.sh | 0 | règles du parcours : gestes sous accord valide, un contexte par étape : 42 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 9 donnée à un contexte neuf : Documentation et vérifications finales
2026-12-08 | 9 | bash tests/integration/test_self.sh | 1 | plugin-forge suit son propre modèle : 49 réussis, 98 échoués, 0 sautés
2026-12-08 | 9 | bash tests/integration/test_self.sh | 0 | plugin-forge suit son propre modèle : 147 réussis, 0 échoués, 0 sautés
2026-12-08 | 9 | bash tests/integration/test_self.sh | 0 | plugin-forge suit son propre modèle : 147 réussis, 0 échoués, 0 sautés
2026-12-08 | 9 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 9 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-08 | 9 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-08 | 9 | bash scripts/forge.sh triggers . | 0 | ok release : skill manuel, aucune phrase ne le déclenche
2026-12-08 | 9 | bash scripts/forge.sh cost . --alert | 0 | change : 140 en permanence, 2400 à l'appel
2026-12-08 | 9 | bash scripts/forge.sh memory-check . | 0 | mémoire en forme
2026-12-08 | 9 | bash scripts/forge.sh reaudit | 0 | bilan : 79 sonde(s), 79 ok, 0 écart(s), 49 fait(s) à revérifier — Claude Code 2.1.339
2026-12-08 | 9 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 9 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 10 | forge.sh lessons add (11 fois) | 0 | leçons ajoutées : 4 faits de plateforme, 6 pièges, 1 préférence — LECONS.md vit hors du dépôt, le corps de la PR les reprend
2026-12-08 | 10 | gh api repos/soonlysoul/plugin-claude/pulls -X POST | 0 | PR #2 ouverte : feat/contexte-bascule → ccr-1d15b1e4-uabpsb
2026-12-08 | fusion | gh api -X PUT repos/soonlysoul/plugin-claude/pulls/{2,1}/merge -f merge_method=merge | 0 | PR #2 puis PR #1 fusionnées sur le « Oui » de Soon — main = 9f16d42, même arbre que 9cefb08
2026-12-08 | plan | forge.sh plan-new | - | nouveau plan en mode modifier ; l'ancien, 10 étape(s), est gardé dans docs/memoire/plans/PLAN-2026-12-08.md
2026-12-08 | audit | forge.sh audit | 0 | origine : Soon ; 0 écart(s) au modèle
2026-12-08 | 0 | bash tests/run-all.sh | 1 | suite rouge : 32 réussies, 2 échouées — test_release.sh, ordre de sort sous fr_FR.UTF-8 (état de départ, avant tout changement)
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 1 donnée à un contexte neuf : Suite indépendante de la langue du poste
2026-12-08 | 1 | bash tests/integration/test_release.sh | 1 | préparer une publication : 81 réussis, 1 échoués, 0 sautés
2026-12-08 | 1 | bash tests/integration/test_release.sh | 0 | préparer une publication : 82 réussis, 0 échoués, 0 sautés
2026-12-08 | 1 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 2 donnée à un contexte neuf : Mémoire et ouverture d'un travail sur le catalogue
2026-12-08 | 2 | bash tests/integration/test_market.sh | 1 | travail sur le catalogue : 32 réussis, 42 échoués, 0 sautés
2026-12-08 | 2 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 74 réussis, 0 échoués, 0 sautés
2026-12-08 | 2 | bash tests/hooks/test_guard.sh | 0 | garde des gestes interdits : 375 réussis, 0 échoués, 0 sautés
2026-12-08 | 2 | bash tests/integration/test_release.sh | 0 | préparer une publication : 82 réussis, 0 échoués, 0 sautés
2026-12-08 | 2 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 2 | bash tests/integration/test_market.sh | 1 | travail sur le catalogue : 78 réussis, 10 échoués, 0 sautés
2026-12-08 | 2 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 88 réussis, 0 échoués, 0 sautés
2026-12-08 | 2 | bash tests/hooks/test_guard.sh | 0 | garde des gestes interdits : 375 réussis, 0 échoués, 0 sautés
2026-12-08 | 2 | bash tests/integration/test_release.sh | 0 | préparer une publication : 82 réussis, 0 échoués, 0 sautés
2026-12-08 | 2 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 3 donnée à un contexte neuf : État du catalogue, en lecture seule
2026-12-08 | 3 | bash tests/integration/test_market.sh | 1 | travail sur le catalogue : 117 réussis, 31 échoués, 0 sautés
2026-12-08 | 3 | PLUGIN_UNDER_TEST=<copie au release.sh d'avant l'étape> bash tests/integration/test_release.sh | 1 | préparer une publication : 86 réussis, 7 échoués, 0 sautés — les 7 assertions des PR du catalogue, rouges avant release-check
2026-12-08 | 3 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 148 réussis, 0 échoués, 0 sautés
2026-12-08 | 3 | bash tests/integration/test_release.sh | 0 | préparer une publication : 93 réussis, 0 échoués, 0 sautés
2026-12-08 | 3 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 3 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 148 réussis, 0 échoués, 0 sautés
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 4 donnée à un contexte neuf : Ajouter un plugin et aligner les descriptions
2026-12-08 | 4 | bash tests/integration/test_market.sh | 1 | travail sur le catalogue : 185 réussis, 53 échoués, 0 sautés
2026-12-08 | 4 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 238 réussis, 0 échoués, 0 sautés
2026-12-08 | 4 | bash tests/integration/test_release.sh | 0 | préparer une publication : 93 réussis, 0 échoués, 0 sautés
2026-12-08 | 4 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 4 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 238 réussis, 0 échoués, 0 sautés
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 5 donnée à un contexte neuf : Retirer ou renommer un plugin, et les commandes de Soon
2026-12-08 | 5 | bash tests/integration/test_market.sh | 1 | travail sur le catalogue : 299 réussis, 67 échoués, 0 sautés
2026-12-08 | 5 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 372 réussis, 0 échoués, 0 sautés
2026-12-08 | 5 | bash tests/integration/test_release.sh | 0 | préparer une publication : 93 réussis, 0 échoués, 0 sautés
2026-12-08 | 5 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 5 | claude plugin validate --strict (sonde, 2.1.339) | 0 | forceRemoveDeletedPlugins: true accepté, une chaîne de caractères refusée (expected boolean) ; renames suivi par ses clés avant plugins : cycle, cible absente et valeur non chaîne refusés (chain does 
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 6 donnée à un contexte neuf : Skill marketplace
2026-12-08 | 6 | bash tests/static/test_skills.sh | 1 | skills : 112 réussis, 1 échoués, 0 sautés
2026-12-08 | 6 | bash tests/hooks/test_guard.sh | 1 | garde des gestes interdits : 376 réussis, 1 échoués, 0 sautés
2026-12-08 | 6 | bash tests/static/test_skills.sh | 0 | skills : 142 réussis, 0 échoués, 0 sautés
2026-12-08 | 6 | bash tests/hooks/test_guard.sh | 0 | garde des gestes interdits : 377 réussis, 0 échoués, 0 sautés
2026-12-08 | 6 | bash scripts/forge.sh cost . | 0 | reaudit : 100 en permanence, 870 à l'appel
2026-12-08 | 6 | claude plugin validate . --strict | 0 | ✔ Validation passed
2026-12-08 | 6 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 6 | bash tests/static/test_skills.sh | 0 | skills : 142 réussis, 0 échoués, 0 sautés
2026-12-08 | 6 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 6 | bash scripts/forge.sh cost . | 0 | reaudit : 100 en permanence, 870 à l'appel
2026-12-08 | 6 | claude plugin validate . --strict | 0 | ✔ Validation passed
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 7 donnée à un contexte neuf : Modèle, faits et documentation
2026-12-08 | 7 | bash tests/static/test_model.sh | 1 | modèle docs/MODELE.md : 109 réussis, 28 échoués, 0 sautés
2026-12-08 | 7 | bash tests/static/test_facts.sh | 1 | base de faits : forme : 82 réussis, 11 échoués, 0 sautés
2026-12-08 | 7 | bash scripts/forge.sh reaudit | 0 | bilan : 83 sonde(s), 83 ok, 0 écart(s), 51 fait(s) à revérifier — Claude Code 2.1.339
2026-12-08 | 7 | bash tests/static/test_model.sh | 0 | modèle docs/MODELE.md : 137 réussis, 0 échoués, 0 sautés
2026-12-08 | 7 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 93 réussis, 0 échoués, 0 sautés
2026-12-08 | 7 | bash scripts/forge.sh facts check | 0 | base de faits bien formée : 127 faits, 83 sondes
2026-12-08 | 7 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 7 | claude plugin validate . --strict | 0 | ✔ Validation passed
2026-12-08 | 7 | bash scripts/forge.sh cost . | 0 | reaudit : 100 en permanence, 870 à l'appel
2026-12-08 | bascule | forge.sh handoff | - | consigne de l'étape 8 donnée à un contexte neuf : Préparer plugin-forge 0.1.0
2026-12-08 | 8 | bash tests/integration/test_self.sh | 1 | plugin-forge suit son propre modèle : 166 réussis, 2 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_components.sh | 0 | forme des composants : 1 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash /home/soon/Documents/plugins/plugin-forge/scripts/forge.sh release-check /home/soon/Documents/plugins/plugin-forge | 1 | pas prêt : la suite du plugin n'est pas verte (bash tests/run-all.sh)
2026-12-08 | publication | forge.sh release-prepare | 0 | entrée 0.1.0 du CHANGELOG datée
2026-12-08 | 8 | bash tests/integration/test_self.sh | 0 | plugin-forge suit son propre modèle : 168 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_components.sh | 0 | forme des composants : 1 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | claude plugin validate /home/soon/Documents/plugins/plugin-forge --strict | 0 | ✔ Validation passed
2026-12-08 | 8 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-08 | 8 | bash /home/soon/Documents/plugins/plugin-forge/scripts/forge.sh release-check /home/soon/Documents/plugins/plugin-forge | 1 | pas prêt : arbre de travail non propre : 5 fichier(s) à commiter ou à écarter
2026-12-08 | livraison | gh pr create --repo soonlysoul/plugin-claude | 0 | PR #4 ouverte : feat/marketplace → main
2026-12-09 | livraison | gh pr merge 4 -R soonlysoul/plugin-claude --merge | 0 | PR #4 fusionnée sur la demande de Soon — main = ad89757
2026-12-09 | livraison | gh repo rename plugin-forge | 0 | dépôt renommé : soonlysoul/plugin-claude → soonlysoul/plugin-forge
2026-12-09 | livraison | claude plugin tag . --push | 0 | étiquette plugin-forge--v0.1.0 posée et poussée
2026-12-09 | livraison | gh pr merge 10 -R soonlysoul/claude-plugins | 0 | plugin-forge 0.1.0 entré au catalogue soon (PR #10), remplace plugin-plugin
2026-12-09 | plan | forge.sh plan-new | - | nouveau plan en mode modifier ; l'ancien, 8 étape(s), est gardé dans docs/memoire/plans/PLAN-2026-12-09.md
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 1 donnée à un contexte neuf : Ligne d'installation dans le bloc d'installation
2026-12-09 | 1 | bash tests/integration/test_market.sh | 1 | travail sur le catalogue : 390 réussis, 17 échoués, 0 sautés
2026-12-09 | 1 | bash tests/integration/test_market.sh | 0 | travail sur le catalogue : 407 réussis, 0 échoués, 0 sautés
2026-12-09 | 1 | bash tests/integration/test_release.sh | 0 | préparer une publication : 93 réussis, 0 échoués, 0 sautés
2026-12-09 | 1 | bash tests/run-all.sh | 0 | suite verte : 35 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 1 | market_remove_readme sur le README d'essai à second bloc | - | market-remove retire aussi la ligne du tableau et la ligne d'installation de la section « Depuis … », sans les nommer à relire ; laissé tel quel, aucun test ne prouve un défaut
2026-12-09 | livraison | gh pr create --repo soonlysoul/plugin-forge | 0 | PR #6 ouverte : fix/market-install-block → main
2026-12-09 | livraison | gh pr view 6 -R soonlysoul/plugin-forge | 0 | PR #6 fusionnée par Soon — main = 4228b24
2026-12-09 | plan | forge.sh plan-new | - | nouveau plan en mode modifier ; l'ancien, 1 étape(s), est gardé dans docs/memoire/plans/PLAN-2026-12-09-2.md
2026-12-09 | audit | forge.sh audit | 0 | origine : Soon ; 0 écart(s) au modèle
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 1 donnée à un contexte neuf : Relève : la commande d'une session neuve
2026-12-09 | 1 | bash tests/integration/test_takeover.sh | 1 | relève d'une session neuve : 57 réussis, 168 échoués, 0 sautés
2026-12-09 | 1 | bash tests/integration/test_takeover.sh | 0 | relève d'une session neuve : 225 réussis, 0 échoués, 0 sautés
2026-12-09 | 1 | bash tests/run-all.sh | 1 | suite rouge : 35 réussies, 1 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 1 | bash tests/integration/test_takeover.sh | 0 | relève d'une session neuve : 225 réussis, 0 échoués, 0 sautés
2026-12-09 | 1 | bash tests/static/test_independence.sh | 0 | indépendance de la suite : 46 réussis, 0 échoués, 0 sautés
2026-12-09 | 1 | mutations de takeover.sh et handoff.sh sur une copie (PLUGIN_UNDER_TEST), test_takeover.sh | - | 12 mutations, 11 attrapées d'emblée ; la douzième (titre non coupé au journal) l'est depuis l'assertion ajoutée
2026-12-09 | 1 | consigne de relève démesurée, dossier de 179 octets | - | 11 497 octets, 40 lignes au pire mesuré ; 11 820 au plus avec un chemin d'outil de 180 octets : sous la borne de 12 000
2026-12-09 | 1 | bash tests/integration/test_takeover.sh | 0 | relève d'une session neuve : 226 réussis, 0 échoués, 0 sautés
2026-12-09 | 1 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 181 réussis, 0 échoués, 0 sautés
2026-12-09 | 1 | bash tests/run-all.sh | 0 | suite verte : 36 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 1 | bash tests/run-all.sh | 0 | suite verte : 36 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 2 donnée à un contexte neuf : Hook de réveil après /clear ou par le lanceur
2026-12-09 | 2 | bash tests/hooks/test_wake.sh | 1 | hook de réveil : 65 réussis, 234 échoués, 0 sautés
2026-12-09 | 2 | bash tests/hooks/test_wake.sh | 1 | hook de réveil : 303 réussis, 1 échoués, 0 sautés
2026-12-09 | 2 | bash tests/hooks/test_wake.sh | 0 | hook de réveil : 304 réussis, 0 échoués, 0 sautés
2026-12-09 | 2 | tests/hooks/test_wake.sh, passage à 303 réussis, 1 échoué | - | seul échec : médiane du chemin muet à 11 ms pendant que la suite d'un autre plugin chargeait le poste (charge 13,9) ; rejoué poste calme : 3 ms, 304 réussis
2026-12-09 | 2 | bash tests/run-all.sh | 0 | suite verte : 37 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 2 | bash tests/hooks/test_wake.sh | 0 | hook de réveil : 307 réussis, 0 échoués, 0 sautés
2026-12-09 | 2 | bash tests/run-all.sh | 0 | suite verte : 37 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 2 | bash tests/run-all.sh | 0 | suite verte : 37 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 3 donnée à un contexte neuf : Frontière d'étape sous le lanceur : la session cède la place
2026-12-09 | 3 | bash tests/hooks/test_yield.sh | 1 | hook de relève : 50 réussis, 176 échoués, 0 sautés
2026-12-09 | 3 | bash tests/hooks/test_yield.sh | 0 | hook de relève : 230 réussis, 0 échoués, 0 sautés
2026-12-09 | 3 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 226 réussis, 0 échoués, 0 sautés
2026-12-09 | 3 | bash tests/run-all.sh | 0 | suite verte : 38 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 3 | bash tests/hooks/test_yield.sh | 0 | hook de relève : 241 réussis, 0 échoués, 0 sautés
2026-12-09 | 3 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 226 réussis, 0 échoués, 0 sautés
2026-12-09 | 3 | bash tests/run-all.sh | 0 | suite verte : 38 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 3 | bash tests/run-all.sh | 0 | suite verte : 38 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 4 donnée à un contexte neuf : Lanceur atelier
2026-12-09 | 4 | bash tests/integration/test_atelier.sh | 1 | lanceur atelier : 0 réussis, 1 échoués, 0 sautés
2026-12-09 | 4 | bash tests/integration/test_atelier.sh | 0 | lanceur atelier : 204 réussis, 0 échoués, 0 sautés
2026-12-09 | 4 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 4 | bash tests/integration/test_atelier.sh | 0 | lanceur atelier : 204 réussis, 0 échoués, 0 sautés
2026-12-09 | 4 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 4 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 5 donnée à un contexte neuf : Modèle et faits de plateforme du changement de session
2026-12-09 | 5 | bash tests/static/test_model.sh | 1 | modèle docs/MODELE.md : 163 réussis, 103 échoués, 0 sautés
2026-12-09 | 5 | bash tests/static/test_facts.sh | 1 | base de faits : forme : 101 réussis, 34 échoués, 0 sautés
2026-12-09 | 5 | bash tests/integration/test_check.sh | 0 | contrôle des écarts au modèle : 129 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/static/test_model.sh | 1 | modèle docs/MODELE.md : 249 réussis, 17 échoués, 0 sautés
2026-12-09 | 5 | bash tests/static/test_model.sh | 0 | modèle docs/MODELE.md : 266 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 135 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/static/test_model.sh | 0 | modèle docs/MODELE.md : 266 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 135 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/integration/test_check.sh | 0 | contrôle des écarts au modèle : 129 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash scripts/forge.sh facts check | 0 | base de faits bien formée : 140 faits, 91 sondes
2026-12-09 | 5 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-09 | 5 | bash scripts/forge.sh reaudit | 0 | bilan : 91 sonde(s), 91 ok, 0 écart(s), 60 fait(s) à revérifier — Claude Code 2.1.340
2026-12-09 | 5 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 5 | sonde d'essai hors base, claude -p hors ligne (Claude Code 2.1.340) | - | vu : un hook SessionStart asyncRewake est attendu avant l'envoi du premier message d'une session claude -p, et sa sortie 2 y est rapportée comme celle de tout hook (hook_non_blocking_error), sans seco
2026-12-09 | 5 | bash tests/static/test_model.sh | 0 | modèle docs/MODELE.md : 266 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 135 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/integration/test_check.sh | 0 | contrôle des écarts au modèle : 129 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash scripts/forge.sh facts check | 0 | base de faits bien formée : 140 faits, 91 sondes
2026-12-09 | 5 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-09 | 5 | bash tests/run-all.sh | 1 | suite rouge : 38 réussies, 1 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 5 | bash tests/hooks/test_yield.sh | 0 | hook de relève : 241 réussis, 0 échoués, 0 sautés
2026-12-09 | 5 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 5 | lecture de la suite rouge | - | les 4 échecs sont des mesures de latence de tests/hooks/test_yield.sh, 10 à 13 ms pour 10 ms, sous la charge d'une autre suite lancée sur le poste (charge moyenne 15 sur 8 cœurs) ; relancé seul : 4 à 
2026-12-09 | 5 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 6 donnée à un contexte neuf : Parcours et skills : /clear reprend seul, le lanceur enchaîne
2026-12-09 | 6 | bash tests/static/test_parcours.sh | 1 | règles du parcours : gestes sous accord valide, un contexte par étape, changement de session : 54 réussis, 40 échoués, 0 sautés
2026-12-09 | 6 | bash tests/static/test_skills.sh | 1 | skills : 143 réussis, 13 échoués, 0 sautés
2026-12-09 | 6 | bash tests/hooks/test_resume.sh | 1 | hook de reprise : 148 réussis, 13 échoués, 0 sautés
2026-12-09 | 6 | bash tests/static/test_parcours.sh | 0 | règles du parcours : gestes sous accord valide, un contexte par étape, changement de session : 94 réussis, 0 échoués, 0 sautés
2026-12-09 | 6 | bash tests/static/test_skills.sh | 0 | skills : 156 réussis, 0 échoués, 0 sautés
2026-12-09 | 6 | bash tests/hooks/test_resume.sh | 0 | hook de reprise : 161 réussis, 0 échoués, 0 sautés
2026-12-09 | 6 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 6 | claude plugin validate . --strict | 0 | ✔ Validation passed
2026-12-09 | 6 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-09 | 6 | bash scripts/forge.sh cost . | 0 | coût permanent : 743 tokens (seuil 1000), inchangé — 743 avant l'étape ; à l'appel : new 2200 → 2500, change 2400 → 2700, sous l'alerte de 5000
2026-12-09 | 6 | lecture de bash scripts/forge.sh triggers . | - | sortie 1 avant comme après l'étape, même texte : les écarts viennent de skills installés sur le poste (~/.claude/plugins/cache) qui citent les mêmes phrases ; sans eux (PLUGIN_FORGE_SKILL_DIRS vide, c
2026-12-09 | 6 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 9 | bash tests/integration/test_takeover.sh | 1 | relève d'une session neuve : 296 réussis, 31 échoués, 0 sautés
2026-12-09 | 9 | bash tests/integration/test_takeover.sh | 0 | relève d'une session neuve : 327 réussis, 0 échoués, 0 sautés
2026-12-09 | 9 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 226 réussis, 0 échoués, 0 sautés
2026-12-09 | 9 | bash tests/integration/test_relay.sh | 0 | relais de sessions claude -p : 271 réussis, 0 échoués, 0 sautés
2026-12-09 | 9 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 9 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 7 donnée à un contexte neuf : Essai réel du changement de session
2026-12-09 | 7 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 7 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 7 | bash scripts/forge.sh facts check | 0 | base de faits bien formée : 140 faits, 91 sondes
2026-12-09 | bascule | forge.sh handoff | - | consigne de l'étape 8 donnée à un contexte neuf : Documentation et vérifications finales
2026-12-09 | 8 | bash tests/integration/test_self.sh | 1 | plugin-forge suit son propre modèle : 194 réussis, 86 échoués, 0 sautés
2026-12-09 | 8 | bash tests/integration/test_self.sh | 1 | plugin-forge suit son propre modèle : 195 réussis, 88 échoués, 0 sautés
2026-12-09 | 8 | bash tests/integration/test_self.sh | 0 | plugin-forge suit son propre modèle : 283 réussis, 0 échoués, 0 sautés
2026-12-09 | 8 | bash tests/run-all.sh | 1 | suite rouge : 36 réussies, 3 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | 8 | uptime, pendant bash tests/run-all.sh | 0 | charge 12,5 sur 8 cœurs : la suite de tests d'un autre dépôt tournait sur le poste, lancée par une autre session — les 9 échecs de la suite sont tous des médianes de latence de hooks (10 à 15 ms mesur
2026-12-09 | 8 | claude plugin validate . --strict | 0 | ✔ Validation passed
2026-12-09 | 8 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-09 | 8 | bash scripts/forge.sh triggers . | 1 | ok release : skill manuel, aucune phrase ne le déclenche
2026-12-09 | 8 | env PLUGIN_FORGE_SKILL_DIRS= bash scripts/forge.sh triggers . | 0 | ok release : skill manuel, aucune phrase ne le déclenche
2026-12-09 | 8 | bash scripts/forge.sh cost . | 0 | reaudit : 100 en permanence, 860 à l'appel
2026-12-09 | 8 | bash scripts/forge.sh memory-check . | 0 | mémoire en forme
2026-12-09 | 8 | bash tests/run-all.sh | 0 | suite verte : 39 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-09 | livraison | gh pr create --repo soonlysoul/plugin-forge | 0 | PR #7 ouverte : feat/releve-session → main
