# Journal — plugin-claude

Une ligne par fait : date | étape | commande | code de sortie | ligne décisive. Ajouts seulement ; au-delà de 300 lignes, compacter en un résumé daté.

2026-12-07 | inventaire | claude --version | 0 | 2.1.337 (Claude Code)
2026-12-07 | inventaire | curl https://code.claude.com/docs/llms.txt | 0 | 307 lignes ; 53 pages lues en Markdown (plugins, skills, sub-agents, hooks, mcp, output-styles, plugin-evals)
2026-12-07 | inventaire | claude plugin validate --strict (sonde : nom plugin-claude) | 1 | Plugin name "plugin-claude" reads as one of Anthropic's own
2026-12-07 | inventaire | claude plugin validate --strict (sondes : plugin-forge, plugin-builder, plugin-atelier) | 0 | success=true, aucun avertissement
2026-12-07 | inventaire | claude --plugin-dir . plugin details plugin-essai (sonde) | 0 | Always-on: ~68 tok ; un skill à disable-model-invocation est compté
2026-12-07 | inventaire | lecture de soonlysoul/plugin-plugin 96ab13f | 0 | REPRISE-PLUGIN-PLUGIN.md écrit
2026-12-07 | plan | écriture de docs/memoire/PLAN.md | 0 | 15 étapes, accord en attente
2026-12-07 | accord | AskUserQuestion « Approuver le plan ? » | 0 | « Oui », sans note
2026-12-07 | 1 | bash tests/static/test_manifest.sh (rouge) | 1 | manifestes et fichiers racine : 2 réussis, 11 échoués, 0 sautés
2026-12-07 | 1 | bash tests/static/test_manifest.sh (vert) | 0 | manifestes et fichiers racine : 13 réussis, 0 échoués, 0 sautés
2026-12-07 | 1 | bash tests/run-all.sh | 0 | réussies : 4, échouées : 0 ; validation stricte verte ; coût permanent 0 token
2026-12-07 | 2 | bash tests/integration/test_memory.sh (rouge, avant scripts/lib/memory.sh) | 1 | mémoire docs/memoire/ : 16 réussis, 68 échoués, 0 sautés
2026-12-07 | 2 | bash tests/run-all.sh | 0 | alertes : 0
2026-12-07 | 2 | bash tests/run-all.sh | 0 | suite verte : 6 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 3 | bash tests/integration/test_lessons.sh (rouge, avant scripts/lib/lessons.sh) | 1 | leçons transverses : 9 réussis, 19 échoués, 0 sautés
2026-12-07 | 3 | bash tests/integration/test_lessons.sh | 0 | leçons transverses : 28 réussis, 0 échoués, 0 sautés
2026-12-07 | 3 | bash tests/run-all.sh | 0 | suite verte : 7 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
