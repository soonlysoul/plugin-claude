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
2026-12-07 | 5 | bash tests/integration/test_check.sh (rouge, avant scripts/lib/check.sh) | 1 | contrôle des écarts au modèle : 5 réussis, 51 échoués, 0 sautés
2026-12-07 | 8 | bash tests/integration/test_scaffold.sh (rouge, avant scripts/lib/scaffold.sh) | 1 | charpente d'un plugin généré : 8 réussis, 26 échoués, 0 sautés
2026-12-07 | 7 | bash tests/hooks/test_accord.sh (rouge, avant hooks/scripts/accord.sh) | 1 | hook accord : 11 réussis, 16 échoués, 0 sautés
2026-12-07 | 9 | bash tests/integration/test_triggers.sh (rouge, avant scripts/lib/triggers.sh) | 1 | déclencheurs des skills : 2 réussis, 16 échoués, 0 sautés
2026-12-07 | 9 | bash tests/integration/test_cost.sh (rouge, avant scripts/lib/cost.sh) | 1 | coût en contexte : 3 réussis, 16 échoués, 0 sautés
2026-12-07 | 6 | bash tests/hooks/test_guard.sh (rouge, avant hooks/scripts/guard.sh ; sous-agent, copie de travail) | 1 | garde des gestes interdits : 5 réussis, 266 échoués, 0 sautés
2026-12-07 | 6 | bash tests/hooks/test_guard.sh | 0 | garde des gestes interdits : 306 réussis, 0 échoués, 0 sautés
2026-12-07 | 6 | bash tests/run-all.sh | 1 | suite rouge : 13 réussies, 1 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 6 | bash tests/run-all.sh | 0 | suite verte : 13 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 7 | bash tests/hooks/test_guard.sh (rouge : la garde exige l'accord, les jeux d'essai n'en ont pas) | 1 | garde des gestes interdits : 290 réussis, 16 échoués, 0 sautés
2026-12-07 | 4 | bash tests/static/test_facts.sh (rouge, avant facts.json ; sous-agent, copie de travail) | 1 | base de faits : forme : 2 réussis, 18 échoués, 0 sautés
2026-12-07 | 4 | bash tests/integration/test_reaudit.sh (rouge, avant scripts/lib/facts.sh ; sous-agent) | 1 | ré-audit des faits de plateforme : 4 réussis, 19 échoués, 0 sautés
2026-12-07 | 4 | bash scripts/forge.sh reaudit | 0 | bilan : 61 sonde(s), 61 ok, 0 écart(s), 8 fait(s) à revérifier — Claude Code 2.1.337
2026-12-07 | 4 | bash tests/run-all.sh | 0 | suite verte : 16 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 7 | bash tests/hooks/test_guard.sh | 0 | garde des gestes interdits : 366 réussis, 0 échoués, 0 sautés
2026-12-07 | 7 | bash tests/hooks/test_accord.sh | 0 | hook accord : 27 réussis, 0 échoués, 0 sautés
2026-12-07 | 7 | bash tests/run-all.sh | 0 | suite verte : 16 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 5 | bash tests/static/test_model.sh (rouge, avant docs/MODELE.md) | 1 | modèle docs/MODELE.md : 4 réussis, 7 échoués, 0 sautés
2026-12-07 | 5 | bash tests/integration/test_check.sh | 0 | contrôle des écarts au modèle : 56 réussis, 0 échoués, 0 sautés
2026-12-07 | 5 | bash tests/run-all.sh | 0 | suite verte : 17 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 9 | bash tests/integration/test_triggers.sh | 0 | déclencheurs des skills : 18 réussis, 0 échoués, 0 sautés
2026-12-07 | 9 | bash tests/integration/test_cost.sh | 0 | coût en contexte : 19 réussis, 0 échoués, 0 sautés
2026-12-07 | 9 | bash tests/run-all.sh | 0 | suite verte : 17 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 11 | bash tests/integration/test_import.sh (rouge, avant audit.sh, import.sh, conform.sh) | 1 | import d'une mémoire au format de plugin-plugin : 7 réussis, 29 échoués, 0 sautés
2026-12-07 | 11 | bash tests/integration/test_change.sh (rouge, avant audit.sh, import.sh, conform.sh) | 1 | modifier un plugin tiers : audit et mise au modèle : 12 réussis, 27 échoués, 0 sautés
2026-12-07 | 11 | bash tests/integration/test_replan.sh (rouge, avant plan-new) | 1 | nouveau plan sur un plugin déjà géré : 3 réussis, 16 échoués, 0 sautés
2026-12-07 | 8 | bash tests/integration/test_components.sh (rouge, avant scripts/lib/components.sh — copie de travail du sous-agent) | 1 | composants d'un plugin généré : 31 réussis, 142 échoués, 0 sautés
2026-12-07 | 8 | bash tests/integration/test_components.sh | 0 | composants d'un plugin généré : 189 réussis, 0 échoués, 0 sautés
2026-12-07 | 8 | bash tests/integration/test_scaffold.sh | 0 | charpente d'un plugin généré : 34 réussis, 0 échoués, 0 sautés
2026-12-07 | 11 | bash tests/integration/test_change.sh | 0 | modifier un plugin tiers : audit et mise au modèle : 41 réussis, 0 échoués, 0 sautés
2026-12-07 | 11 | bash tests/integration/test_import.sh | 0 | import d'une mémoire au format de plugin-plugin : 36 réussis, 0 échoués, 0 sautés
2026-12-07 | 11 | bash tests/integration/test_replan.sh | 0 | nouveau plan sur un plugin déjà géré : 19 réussis, 0 échoués, 0 sautés
2026-12-07 | 8 | bash tests/run-all.sh | 0 | suite verte : 21 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 11 | bash tests/run-all.sh | 0 | suite verte : 21 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 10 | bash tests/integration/test_create.sh (rouge, avant inventory.sh et la reprise depuis le plan) | 1 | créer un plugin de bout en bout, en mode hypothèses : 36 réussis, 9 échoués, 0 sautés
2026-12-07 | 10 | bash tests/integration/test_resume.sh (rouge, avant inventory.sh et la reprise depuis le plan) | 1 | reprendre après une coupure : 23 réussis, 4 échoués, 0 sautés
2026-12-07 | 10 | bash tests/hooks/test_guard.sh (rouge, avant la règle du commit sans accord) | 1 | garde des gestes interdits : 368 réussis, 4 échoués, 0 sautés
2026-12-07 | 10 | bash tests/integration/test_create.sh | 0 | créer un plugin de bout en bout, en mode hypothèses : 45 réussis, 0 échoués, 0 sautés
2026-12-07 | 10 | bash tests/integration/test_resume.sh | 0 | reprendre après une coupure : 27 réussis, 0 échoués, 0 sautés
2026-12-07 | 10 | bash tests/hooks/test_guard.sh | 0 | garde des gestes interdits : 372 réussis, 0 échoués, 0 sautés
2026-12-07 | 10 | bash tests/integration/test_change.sh (rouge, avant l'accord exigé par conform --commit) | 1 | modifier un plugin tiers : audit et mise au modèle : 43 réussis, 3 échoués, 0 sautés
2026-12-07 | 10 | bash tests/integration/test_change.sh | 1 | modifier un plugin tiers : audit et mise au modèle : 45 réussis, 1 échoués, 0 sautés
2026-12-07 | 10 | bash tests/integration/test_change.sh | 0 | modifier un plugin tiers : audit et mise au modèle : 46 réussis, 0 échoués, 0 sautés
2026-12-07 | 10 | bash tests/run-all.sh | 0 | suite verte : 23 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 12 | bash tests/integration/test_release.sh (rouge, avant scripts/lib/release.sh) | 1 | préparer une publication : 29 réussis, 53 échoués, 0 sautés
2026-12-07 | 12 | bash tests/integration/test_release.sh | 0 | préparer une publication : 82 réussis, 0 échoués, 0 sautés
2026-12-07 | 12 | bash tests/run-all.sh | 0 | suite verte : 24 réussies, 0 échouées, 2 sautées, 0 bloquées, 0 alertes
2026-12-07 | 13 | bash tests/static/test_skills.sh (rouge, avant les skills) | 1 | skills : 2 réussis, 8 échoués, 0 sautés
2026-12-07 | 13 | bash tests/hooks/test_guard.sh (rouge, avant la règle du commit au bilan) | 1 | garde des gestes interdits : 373 réussis, 2 échoués, 0 sautés
2026-12-07 | 13 | bash tests/hooks/test_guard.sh | 0 | garde des gestes interdits : 375 réussis, 0 échoués, 0 sautés
2026-12-07 | 13 | bash tests/static/test_skills.sh | 0 | skills : 109 réussis, 0 échoués, 0 sautés
2026-12-07 | 13 | bash tests/run-all.sh | 0 | suite verte : 26 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 14 | bash tests/integration/test_self.sh (rouge, avant le README et le CHANGELOG) | 1 | plugin-forge suit son propre modèle : 9 réussis, 27 échoués, 0 sautés
2026-12-07 | 14 | bash tests/static/test_independence.sh (rouge : test_create lisait les skills installés du poste) | 1 | indépendance de la suite : 30 réussis, 2 échoués, 0 sautés
2026-12-07 | 14 | bash tests/integration/test_self.sh | 1 | plugin-forge suit son propre modèle : 35 réussis, 1 échoués, 0 sautés
2026-12-07 | 14 | bash tests/integration/test_self.sh | 0 | plugin-forge suit son propre modèle : 36 réussis, 0 échoués, 0 sautés
2026-12-07 | 14 | bash tests/static/test_independence.sh | 0 | indépendance de la suite : 32 réussis, 0 échoués, 0 sautés
2026-12-07 | 14 | bash tests/run-all.sh | 0 | suite verte : 28 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 15 | bash -c gh api "repos/soonlysoul/plugin-claude/pulls?head=soonlysoul:ccr-1d15b1e4-uabpsb&state=open" --jq ".[0].number // empty" ¦ grep -q . && echo "PR ouverte" || { echo "aucune PR ouverte pour la  | 1 | aucune PR ouverte pour la branche ccr-1d15b1e4-uabpsb (rouge, avant la livraison)
2026-12-07 | 15 | forge.sh lessons add (10 leçons) | 0 | faits de plateforme : 4, pièges : 5, préférences : 1, contre le modèle : 0
2026-12-07 | 15 | bash -c n=$(gh api "repos/soonlysoul/plugin-claude/pulls?head=soonlysoul:ccr-1d15b1e4-uabpsb&state=open" --jq ".[0].number // empty"); [[ -n $n ]] && echo "PR #$n ouverte vers main pour la branche ccr | 0 | PR #1 ouverte vers main pour la branche ccr-1d15b1e4-uabpsb
2026-12-07 | plan | forge.sh plan-new | - | nouveau plan en mode modifier ; l'ancien, 15 étape(s), est gardé dans docs/memoire/plans/PLAN-2026-12-07.md
2026-12-07 | audit | forge.sh audit | 0 | origine : Soon ; 0 écart(s) au modèle
2026-12-07 | inventaire | bash tests/run-all.sh | 0 | ligne de base : suite verte, 28 réussies ; coût 606 tokens ; 0 écart ; garde hors contexte 1 ms
2026-12-07 | inventaire | doc hooks#sessionstart + claude --init-only --plugin-dir <sonde> | 0 | SessionStart reçoit session_id, transcript_path, cwd, source ; sources startup, resume, clear, compact, fork ; rend additionalContext, initialUserMessage (-p), sessionTitle
2026-12-07 | inventaire | claude -p vers 127.0.0.1:9, total_cost_usd 0 | 1 | en -p le hook SessionStart d'un plugin joue ; initialUserMessage devient le premier tour ; --continue donne source resume (même session), --resume --fork-session donne source fork
2026-12-07 | inventaire | doc hooks#precompact, #postcompact ; claude plugin validate --strict | 0 | PreCompact (manual|auto) peut bloquer, sa sortie guide le résumé ; PostCompact reçoit compact_summary ; puis SessionStart source compact ; le validateur accepte ces événements
2026-12-07 | inventaire | doc hooks#common-input-fields, statusline, sessions#where-transcripts-are-stored | 0 | aucun hook ne reçoit le remplissage du contexte (sauf context_tokens à la reprise) ; la transcription porte message.usage mais son format est interne et peut changer
2026-12-07 | inventaire | doc skills (ligne 905), commands | 0 | ni Claude, ni un hook, ni un skill ne peut lancer /clear ou /compact ; la compaction automatique est décidée par la plateforme
2026-12-07 | inventaire | doc headless, cli-reference | 0 | claude -p part en mode Manuel depuis 2.1.302 : --permission-mode ou --allowedTools requis ; --max-budget-usd et --max-turns ; AskUserQuestion absent sans hôte de permission ; --bg : aperçu, worktree
2026-12-07 | inventaire | doc sub-agents, workflows, hooks#subagentstart | 0 | un sous-agent a un contexte neuf, rend un résumé, ne peut pas questionner ; SubagentStart peut lui injecter un contexte ; un workflow de plugin tient la boucle hors du contexte
2026-12-07 | accord | AskUserQuestion « Approuver le plan ? » | 0 | Soon : « Oui », sans note ; ligne d'accord recopiée par Claude depuis accord-line, le hook n'étant pas chargé
2026-12-07 | 1 | bash tests/static/test_facts.sh | 1 | base de faits : forme : 24 réussis, 50 échoués, 0 sautés
2026-12-07 | 1 | bash tests/integration/test_reaudit.sh | 1 | ré-audit des faits de plateforme : 27 réussis, 20 échoués, 0 sautés
2026-12-07 | 1 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 74 réussis, 0 échoués, 0 sautés
2026-12-07 | 1 | bash tests/integration/test_reaudit.sh | 0 | ré-audit des faits de plateforme : 47 réussis, 0 échoués, 0 sautés
2026-12-07 | 1 | bash scripts/forge.sh reaudit | 0 | bilan : 77 sonde(s), 77 ok, 0 écart(s), 20 fait(s) à revérifier — Claude Code 2.1.337
2026-12-07 | 1 | bash tests/run-all.sh | 1 | suite rouge : 24 réussies, 4 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 1 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 74 réussis, 0 échoués, 0 sautés
2026-12-07 | 1 | bash tests/integration/test_reaudit.sh | 0 | ré-audit des faits de plateforme : 47 réussis, 0 échoués, 0 sautés
2026-12-07 | 1 | bash scripts/forge.sh reaudit | 0 | bilan : 77 sonde(s), 77 ok, 0 écart(s), 20 fait(s) à revérifier — Claude Code 2.1.337
2026-12-07 | 1 | bash tests/run-all.sh | 0 | suite verte : 28 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 1 | bash tests/run-all.sh | 0 | suite verte : 28 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 2 | bash tests/hooks/test_resume.sh | 2 | tests/hooks/test_resume.sh: line 330: unexpected EOF while looking for matching `''
2026-12-07 | 2 | bash tests/hooks/test_resume.sh | 1 | hook de reprise : 12 réussis, 128 échoués, 1 sautés
2026-12-07 | 2 | bash tests/hooks/test_resume.sh | 0 | hook de reprise : 140 réussis, 0 échoués, 1 sautés
2026-12-07 | 2 | bash tests/run-all.sh | 0 | suite verte : 29 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 2 | bash tests/hooks/test_resume.sh | 0 | hook de reprise : 141 réussis, 0 échoués, 1 sautés
2026-12-07 | 2 | bash tests/run-all.sh | 0 | suite verte : 29 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 2 | bash tests/run-all.sh | 0 | suite verte : 29 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 3 | bash tests/integration/test_handoff.sh | 1 | bascule à la frontière d'étape : 55 réussis, 118 échoués, 0 sautés
2026-12-07 | 3 | bash tests/integration/test_handoff.sh | 1 | bascule à la frontière d'étape : 171 réussis, 2 échoués, 0 sautés
2026-12-07 | 3 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 175 réussis, 0 échoués, 0 sautés
2026-12-07 | 3 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 181 réussis, 0 échoués, 0 sautés
2026-12-07 | 3 | bash tests/run-all.sh | 0 | suite verte : 30 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 3 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 181 réussis, 0 échoués, 0 sautés
2026-12-07 | 3 | bash tests/run-all.sh | 0 | suite verte : 30 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 3 | bash tests/run-all.sh | 0 | suite verte : 30 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | bascule | forge.sh handoff | - | consigne de l'étape 4 donnée à un contexte neuf : Chaîne de sessions claude -p
2026-12-07 | 4 | bash tests/integration/test_relay.sh | 1 | relais de sessions claude -p : 72 réussis, 169 échoués, 0 sautés
2026-12-07 | 4 | bash tests/integration/test_relay.sh | 0 | relais de sessions claude -p : 241 réussis, 0 échoués, 0 sautés
2026-12-07 | 4 | bash tests/integration/test_relay.sh | 0 | relais de sessions claude -p : 257 réussis, 0 échoués, 0 sautés
2026-12-07 | 4 | bash tests/run-all.sh | 0 | suite verte : 31 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 4 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-07 | 4 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-07 | 4 | bash tests/integration/test_relay.sh | 0 | relais de sessions claude -p : 257 réussis, 0 échoués, 0 sautés
2026-12-07 | 4 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 181 réussis, 0 échoués, 0 sautés
2026-12-07 | 4 | bash tests/integration/test_relay.sh | 0 | relais de sessions claude -p : 260 réussis, 0 échoués, 0 sautés
2026-12-07 | 4 | bash tests/run-all.sh | 0 | suite verte : 31 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 4 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-07 | 4 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-07 | 4 | bash tests/run-all.sh | 0 | suite verte : 31 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | bascule | forge.sh handoff | - | consigne de l'étape 5 donnée à un contexte neuf : Règles des skills : gestes sous accord valide, un contexte par étape
2026-12-07 | 5 | bash tests/static/test_parcours.sh | 1 | règles du parcours : gestes sous accord valide, un contexte par étape : 17 réussis, 24 échoués, 0 sautés
2026-12-07 | 5 | bash tests/static/test_parcours.sh | 0 | règles du parcours : gestes sous accord valide, un contexte par étape : 41 réussis, 0 échoués, 0 sautés
2026-12-07 | 5 | bash tests/static/test_skills.sh | 0 | skills : 112 réussis, 0 échoués, 0 sautés
2026-12-07 | 5 | bash tests/run-all.sh | 0 | suite verte : 32 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 5 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-07 | 5 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-07 | 5 | bash scripts/forge.sh cost . --alert | 0 | change : 150 en permanence, 2400 à l'appel
2026-12-07 | 5 | bash tests/static/test_parcours.sh | 0 | règles du parcours : gestes sous accord valide, un contexte par étape : 41 réussis, 0 échoués, 0 sautés
2026-12-07 | 5 | bash tests/run-all.sh | 0 | suite verte : 32 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 5 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-07 | 5 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-07 | 5 | bash scripts/forge.sh cost . --alert | 0 | change : 150 en permanence, 2400 à l'appel
2026-12-07 | 5 | bash scripts/forge.sh triggers . | 0 | ok release : skill manuel, aucune phrase ne le déclenche
2026-12-07 | 5 | bash tests/static/test_parcours.sh | 0 | règles du parcours : gestes sous accord valide, un contexte par étape : 41 réussis, 0 échoués, 0 sautés
2026-12-07 | 5 | bash tests/run-all.sh | 0 | suite verte : 32 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 5 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-07 | 5 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-07 | 5 | bash scripts/forge.sh cost . --alert | 0 | change : 150 en permanence, 2400 à l'appel
2026-12-07 | 5 | bash tests/run-all.sh | 0 | suite verte : 32 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | bascule | forge.sh handoff | - | consigne de l'étape 6 donnée à un contexte neuf : Mémoire à l'usage d'un plugin généré
2026-12-07 | 6 | bash tests/integration/test_usage_memory.sh | 1 | mémoire à l'usage d'un plugin généré : 59 réussis, 124 échoués, 0 sautés
2026-12-07 | 6 | bash tests/integration/test_usage_memory.sh | 0 | mémoire à l'usage d'un plugin généré : 188 réussis, 0 échoués, 0 sautés
2026-12-07 | 6 | bash tests/integration/test_usage_memory.sh | 0 | mémoire à l'usage d'un plugin généré : 195 réussis, 0 échoués, 0 sautés
2026-12-07 | 6 | bash tests/run-all.sh | 0 | suite verte : 33 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 6 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-07 | 6 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-07 | 6 | bash scripts/forge.sh cost . --alert | 0 | change : 150 en permanence, 2400 à l'appel
2026-12-07 | 6 | bash tests/run-all.sh | 0 | suite verte : 33 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 6 | claude plugin validate . --strict | 0 | √ Validation passed
2026-12-07 | 6 | bash scripts/forge.sh check . | 0 | aucun écart au modèle
2026-12-07 | 6 | bash scripts/forge.sh cost . --alert | 0 | change : 150 en permanence, 2400 à l'appel
2026-12-07 | 6 | bash tests/run-all.sh | 0 | suite verte : 33 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | bascule | forge.sh handoff | - | consigne de l'étape 7 donnée à un contexte neuf : Reprise et bascule dans un plugin généré
2026-12-07 | 7 | bash tests/integration/test_context_plugin.sh | 1 | reprise et bascule dans un plugin généré : 90 réussis, 135 échoués, 1 sautés
2026-12-07 | 7 | bash tests/static/test_independence.sh | 1 | indépendance de la suite : 42 réussis, 1 échoués, 0 sautés
2026-12-07 | 7 | bash tests/integration/test_context_plugin.sh | 0 | reprise et bascule dans un plugin généré : 228 réussis, 0 échoués, 1 sautés
2026-12-07 | 7 | bash tests/static/test_independence.sh | 0 | indépendance de la suite : 43 réussis, 0 échoués, 0 sautés
2026-12-07 | 7 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 7 | bash tests/integration/test_context_plugin.sh | 0 | reprise et bascule dans un plugin généré : 231 réussis, 0 échoués, 1 sautés
2026-12-07 | 7 | bash tests/static/test_independence.sh | 0 | indépendance de la suite : 43 réussis, 0 échoués, 0 sautés
2026-12-07 | 7 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | 7 | bash tests/run-all.sh | 0 | suite verte : 34 réussies, 0 échouées, 1 sautées, 0 bloquées, 0 alertes
2026-12-07 | bascule | forge.sh handoff | - | consigne de l'étape 8 donnée à un contexte neuf : Modèle, interview et contrôle des écarts
2026-12-07 | 8 | bash tests/static/test_model.sh | 1 | modèle docs/MODELE.md : 20 réussis, 79 échoués, 0 sautés
2026-12-07 | 8 | bash tests/integration/test_check.sh | 1 | contrôle des écarts au modèle : 70 réussis, 28 échoués, 0 sautés
2026-12-07 | 8 | bash tests/integration/test_memory.sh | 1 | mémoire docs/memoire/ : 101 réussis, 20 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_model.sh | 1 | modèle docs/MODELE.md : 22 réussis, 88 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_check.sh | 1 | contrôle des écarts au modèle : 70 réussis, 34 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_memory.sh | 1 | mémoire docs/memoire/ : 101 réussis, 24 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_facts.sh | 1 | base de faits : forme : 74 réussis, 4 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_reaudit.sh | 1 | ré-audit des faits de plateforme : 47 réussis, 2 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_facts.sh | 0 | base de faits : forme : 78 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_reaudit.sh | 0 | ré-audit des faits de plateforme : 49 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_check.sh | 1 | contrôle des écarts au modèle : 70 réussis, 35 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_check.sh | 0 | contrôle des écarts au modèle : 105 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_model.sh | 1 | modèle docs/MODELE.md : 109 réussis, 1 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_model.sh | 0 | modèle docs/MODELE.md : 110 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_memory.sh | 0 | mémoire docs/memoire/ : 126 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_parcours.sh | 1 | règles du parcours : gestes sous accord valide, un contexte par étape : 39 réussis, 2 échoués, 0 sautés
2026-12-08 | 8 | bash tests/static/test_skills.sh | 0 | skills : 112 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_handoff.sh | 1 | bascule à la frontière d'étape : 177 réussis, 4 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_resume.sh | 1 | reprendre après une coupure : 25 réussis, 2 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_create.sh | 0 | créer un plugin de bout en bout, en mode hypothèses : 45 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_import.sh | 0 | import d'une mémoire au format de plugin-plugin : 36 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/hooks/test_resume.sh | 1 | hook de reprise : 140 réussis, 1 échoués, 1 sautés
2026-12-08 | 8 | bash tests/integration/test_handoff.sh | 0 | bascule à la frontière d'étape : 181 réussis, 0 échoués, 0 sautés
2026-12-08 | 8 | bash tests/integration/test_resume.sh | 0 | reprendre après une coupure : 27 réussis, 0 échoués, 0 sautés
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
