# Cadrage — plugin-claude

Tiré du prompt de mission de Soon du 2026-12-07, qui tient lieu de cadrage initial. Chaque ligne porte sa source — `[dit]` Soon l'a dit, `[proposé]` Claude l'a proposé, `[hypothèse]` valeur prise sans Soon, à confirmer — et sa date. `à demander` : question encore ouverte.

## Besoin

- besoin : un plugin Claude Code qui crée de nouveaux plugins Claude Code et modifie des plugins existants, du cadrage à la pull request — [dit] 2026-12-07
- succession : succède à plugin-plugin dans la marketplace soon ; remplacement décidé par Soon le 2026-12-08, fait dans ce plan — [dit] 2026-12-08
- méthode : inventaire sans question, interview, cadrage, plan, un seul accord, puis travail autonome jusqu'à la PR, puis bilan — [dit] 2026-12-07
- mémoire : en fichiers Markdown, bornée et compactée, sous `docs/memoire/` de chaque plugin, plus des leçons transverses `LECONS.md` — [dit] 2026-12-07
- besoin contexte : plugin-forge surveille le remplissage de la session et décide quand il faut un contexte neuf, pour lui-même et pour les plugins qu'il crée — [dit] 2026-12-07
- besoin bascule : un travail long passe seul à un contexte neuf, sans rien perdre et sans rien redemander ; la reprise manuelle (ouvrir une session, relancer le skill) ne suffit plus — [dit] 2026-12-07
- besoin mémoire à l'usage : quand le besoin d'un plugin l'exige, l'interview propose un état que le plugin tient pour ses utilisateurs ; le modèle dit où il vit, comment il est borné et comment il est testé — [dit] 2026-12-07
- besoin marketplace : un skill qui gère la marketplace soon dans son ensemble : état du catalogue lu sur GitHub, ajout d'un plugin (même non géré par plugin-forge), mise à jour des entrées et des descriptions, retrait ou renommage d'un plugin, le catalogue lui-même (README, description) — [dit] 2026-12-08
- correctif market-add : la ligne d'installation d'un plugin ajouté va dans le bloc d'installation du README du catalogue, pas après la dernière ligne « claude plugin install » du fichier (défaut vu au tri du 2026-12-09) ; correction dans une PR sur soonlysoul/plugin-forge — [dit] 2026-12-09
- besoin changement de session : le changement de session de plugin-appforge, dans plugin-forge, pour repartir d'un contexte neuf : il suffit de taper /clear et le travail continue seul dans la session neuve ; encore mieux, sans avoir à taper /clear — [dit] 2026-12-09

## Utilisateurs

- utilisateur : Soon, seul, sur un poste NixOS sans installation manuelle ; aussi en session cloud — [dit] 2026-12-07
- sans interlocuteur : sans accord valide sur le disque, un sous-agent ou claude -p sans AskUserQuestion prend les valeurs recommandées comme hypothèses, génère, ne commite et ne pousse rien ; sous accord valide, la ligne « gestes sans AskUserQuestion sous accord valide » s'applique — [proposé] 2026-12-07

## Périmètre

- mode créer : un plugin neuf, dans son propre dépôt, nommé `plugin-<domaine>` — [dit] 2026-12-07
- mode modifier : n'importe quel plugin existant (de Soon, d'un tiers, de forme ancienne) ; audit d'abord (`AUDIT.md`), mise au modèle en commits séparés et premiers, mémoire d'un autre format importée dans `docs/memoire/` sans rien perdre — [dit] 2026-12-07
- mode reprendre : depuis `docs/memoire/ETAT.md`, sans redemander ce qui est consigné ; fait partie de créer et de modifier — [dit] 2026-12-07
- mode vérifier : en lecture seule, les écarts d'un plugin au modèle — [dit] 2026-12-07
- mode publier : sur demande explicite seulement ; prépare dans des PR la version (numéro, CHANGELOG, README) et l'entrée de la marketplace `soon` ; étiquette et fusions restent à Soon, le bilan donne les commandes exactes — [dit] 2026-12-07
- mode ré-auditer : sur demande ; revérifie les faits de plateforme du modèle après une mise à jour de Claude Code — [dit] 2026-12-07
- interview : une question par appel, 5 à 10 au total, seulement celles dont la réponse change le résultat ; `AskUserQuestion` pour un choix (2 à 4 options, la recommandée en tête, « (Recommandé) » et sa raison), texte libre pour une question ouverte ; « ça suffit, génère » arrête l'interview — [dit] 2026-12-07
- accord : un seul, « Approuver le plan ? », options « Non » puis « Oui », aucune recommandée ; seul un « Oui » sans note vaut accord ; jamais rempli par Claude ; recopié mot pour mot et daté dans `PLAN.md` ; un nouvel accord seulement si un changement touche le cadrage — [dit] 2026-12-07
- travail autonome : charpente ou mise au modèle d'abord, puis chaque étape rouge, vert, un commit ; blocage consigné dans `ETAT.md`, étape indépendante suivante, sinon bilan ; jamais de test contourné — [dit] 2026-12-07
- livraison : push sur une branche, PR dont le corps reprend le plan et le bilan ; pour un plugin neuf, dépôt GitHub créé d'abord avec un README seul sur `main` — [dit] 2026-12-07
- bilan : en français, depuis le disque : fait (commits, PR), sorties rouges puis vertes, hypothèses, blocages, prochaine étape, leçons ajoutées — [dit] 2026-12-07
- modèle : `docs/MODELE.md`, chaque règle avec sa raison et sa source (documentation datée ou sonde de la base de faits) ; `docs/memoire/` en fait partie — [dit] 2026-12-07
- découpage en skills : `new`, `change`, `check`, `release`, `reaudit` ; la reprise dans `new` et `change` — [proposé] 2026-12-07
- pistes de bascule : hook SessionStart qui injecte le point de reprise (démarrage, reprise, /clear, compaction) et consigne de résumé avant compaction ; au seuil, l'étape suivante va à un sous-agent au contexte neuf ; plus une commande qui enchaîne des claude -p, sur demande et sous plafond — [proposé] 2026-12-07
- seuil de bascule : à chaque étape : un contexte ne fait qu'une étape du plan, sous-agent neuf ou session claude -p neuve à chaque frontière ; lu sur le disque, sans mesure du remplissage — [proposé] 2026-12-07
- gestes sans AskUserQuestion sous accord valide : commit, push de branche et PR : un accord valide sur le disque autorise les gestes que le plan liste, quelle que soit la session ; les skills prennent la règle de la garde ; sans accord valide, mode hypothèses inchangé ; les gestes interdits restent refusés — [proposé] 2026-12-07
- mémoire à l'usage d'un plugin généré : dans le périmètre ; la portée se choisit à l'interview du plugin : par utilisateur sous ${XDG_DATA_HOME:-~/.local/share}/<plugin>/, ou par projet sous .claude/<plugin>/ du projet ; le modèle fixe la forme, la borne et le test — [proposé] 2026-12-07
- mécanismes de contexte dans un plugin généré : sur choix à l'interview : proposés quand le besoin montre un travail long ou un état à tenir ; forge.sh add pose alors la mémoire à l'usage, le hook SessionStart qui la réinjecte, la règle de bascule du skill et leurs tests ; un plugin à geste unique n'en porte aucun — [proposé] 2026-12-07
- mode marketplace : sur demande explicite, skill /plugin-forge:marketplace ; même discipline que publier : plan, un seul accord, branche et pull request dans une copie de soonlysoul/claude-plugins ; jamais de fusion, d'étiquette ni de push sur main ; le bilan donne les commandes à Soon — [dit] 2026-12-08
- tri du catalogue : garder plugin-forge, plugin-nixos et plugin-appforge ; retirer plugin-plugin (son nom renvoie vers plugin-forge), plugin-orchestrator, plugin-flutter et plugin-motion ; plugin-mobile n'entre pas au catalogue — [dit] 2026-12-08
- dépôts retirés : archivés sur GitHub (gh repo archive), par Soon lui-même ; le bilan donne les commandes — [dit] 2026-12-08
- publication de plugin-forge : dans ce plan : version 0.1.0, entrée au catalogue qui remplace plugin-plugin ; le renommage du dépôt plugin-claude en plugin-forge, les fusions et l'étiquette restent à Soon — [proposé] 2026-12-08
- PR ouvertes du catalogue : #8 (description de plugin-motion) devient sans objet et se ferme ; #9 (plugin-appforge) est gardée, à fusionner par Soon avant la PR du tri — [proposé] 2026-12-08
- retrait d'un plugin : entrée retirée, son nom renvoyé vers null (ou vers son successeur) dans renames ; le catalogue porte forceRemoveDeletedPlugins : true, les postes désinstallent le plugin retiré ; le bilan donne les commandes de désinstallation en secours — [dit] 2026-12-08
- réveil : dans un dépôt géré en phase travail sous accord valide, un hook SessionStart à réveil (asyncRewake, code de sortie 2) met la session neuve au travail après un /clear de Soon, ou à l'ouverture par le lanceur ; son texte ne dit que des faits lus sur le disque et ne se fait jamais passer pour Soon ; jamais dans un sous-agent, une session claude -p ou une session du relais ; trois réveils au plus pour un même état ; à l'ouverture ordinaire de claude rien ne démarre seul, le point de reprise suffit — [proposé] 2026-12-09
- relève : forge.sh takeover <dir>, la commande que lance la session réveillée : elle contrôle elle-même la phase et l'accord, dit où reprendre et donne la consigne de l'étape à une session neuve, qui fait cette étape elle-même, la marque faite et la commite sous l'accord ; hors phase travail ou sans accord valide elle ne lance rien et le dit — [proposé] 2026-12-09
- changement de session sans lanceur : le travail autonome ne s'arrête jamais pour demander /clear : il continue une étape par sous-agent, comme aujourd'hui ; un /clear tapé par Soon à tout moment reprend seul, étape en cours comprise — [proposé] 2026-12-09
- changement de session sous le lanceur : une session par étape : à la frontière d'étape, l'étape commitée, la session finit son tour ; un hook Stop pose la marque que le lanceur lit, jamais au milieu d'une étape ni tant qu'une tâche d'arrière-plan tourne ; le lanceur ferme la session (SIGTERM) et en ouvre une neuve dans le dossier du plugin, que le réveil met au travail ; il passe ses options à claude, retire les clés d'API payantes de l'environnement des sessions, s'arrête quand Soon quitte Claude, plafonne ses relances par heure et refuse de se lancer depuis l'intérieur de Claude — [proposé] 2026-12-09
- seuil du changement de session : la frontière d'étape lue sur le disque, comme la bascule : aucune mesure du remplissage, le transcript n'est pas lu — [proposé] 2026-12-09

## Hors-périmètre

- gestes interdits : fusionner, pousser sur main, pousser en force, réécrire un historique publié, poser une étiquette ou créer une release, supprimer un dépôt, modifier la marketplace soon hors du mode publier et du mode marketplace — [dit] 2026-12-08
- installation : aucune dépendance installée par le plugin ; toute dépendance hors bash, git, jq et gh est signalée — [dit] 2026-12-07
- secrets : aucun secret ni identifiant dans la mémoire — [dit] 2026-12-07
- leçon contre le modèle : proposée au bilan comme évolution de `plugin-claude`, jamais appliquée directement — [dit] 2026-12-07
- plugin-plugin : lu seulement, jamais modifié ; retiré de la marketplace soon dans ce plan, son nom renvoyé vers plugin-forge par renames ; son dépôt archivé par Soon — [dit] 2026-12-08
- changement de session des plugins générés : hors de ce plan : le réveil et le lanceur servent les sessions de plugin-forge, donc tout plugin en cours de création ou de modification ; les donner aux plugins générés (sorte resume) serait un autre plan — [proposé] 2026-12-09
- alias du lanceur : l'alias du lanceur dans la config NixOS reste le geste de Soon ; le bilan donne la ligne ; plugin-forge n'écrit rien dans la config du système — [proposé] 2026-12-09

## Critères de succès

- critère a : un plugin d'essai est créé de bout en bout en mode hypothèses dans un dossier temporaire ; il passe la validation stricte et sa propre suite — [dit] 2026-12-07
- critère b : un faux plugin tiers non conforme est modifié et mis au modèle, avec des commits de mise au modèle séparés — [dit] 2026-12-07
- critère c : une mémoire au format de plugin-plugin est importée — [dit] 2026-12-07
- critère d : après une coupure simulée, le travail reprend depuis `ETAT.md`, sans question répétée — [dit] 2026-12-07
- critère e : la garde refuse chaque geste interdit et laisse passer les gestes permis — [dit] 2026-12-07
- critère f : `claude plugin validate --strict` est vert, et le coût en contexte permanent reste sous 1 000 tokens — [dit] 2026-12-07
- critère g : la suite ne lit aucun plugin réel ; elle fabrique ses propres plugins d'essai — [dit] 2026-12-07
- critère h : chaque test est vu rouge puis vert ; un commit local par étape — [dit] 2026-12-07
- critère i : le README dit que `plugin-claude` succède à `plugin-plugin` — [dit] 2026-12-07
- critère contexte a : dans un dépôt géré, une session neuve reçoit le point de reprise sans question ; ailleurs, rien — [dit] 2026-12-07
- critère contexte b : après une bascule simulée à une frontière d'étape, le travail reprend depuis le disque : aucune question répétée, aucun fait perdu — [dit] 2026-12-07
- critère contexte c : la bascule se déclenche au seuil fixé, et pas avant — [dit] 2026-12-07
- critère contexte d : un plugin d'essai généré reçoit les mêmes mécanismes, passe la validation stricte et sa propre suite — [dit] 2026-12-07
- critère contexte e : si la mémoire à l'usage est retenue : un plugin d'essai la reçoit, bornée, avec le test de sa forme — [dit] 2026-12-07
- critère contexte f : bash tests/run-all.sh vert, claude plugin validate . --strict vert, forge.sh check . sans écart, coût sous le budget, latence de la garde inchangée — [dit] 2026-12-07
- critère relève a : tests/hooks/test_wake.sh : dans un dépôt géré en phase travail sous accord valide, SessionStart de source clear sort en code 2, le texte de réveil sur stderr ; hors dépôt géré, autre phase, accord absent ou périmé, sous-agent, claude -p, ouverture ordinaire : silence, sortie 0, chemin muet sous 10 ms — [proposé] 2026-12-09
- critère relève b : tests/integration/test_atelier.sh, avec un faux claude : à la marque du hook Stop le lanceur ferme la session et en ouvre une neuve dans le dossier du plugin ; sans marque, quitter Claude arrête le lanceur — [proposé] 2026-12-09
- critère relève c : essai réel : après /clear, puis sous le lanceur, une session neuve reprend seule l'étape suivante d'un plugin jetable, sans message de Soon ; compte rendu gardé sous docs/essais/ — [proposé] 2026-12-09
- critère relève d : bash tests/run-all.sh vert, claude plugin validate . --strict vert, forge.sh check . sans écart, coût permanent sous 1 000 tokens, chemin muet de chaque nouveau hook sous 10 ms — [proposé] 2026-12-09

## Composants

- couverture : tous les composants que la plateforme accepte au moment du travail, listés depuis la documentation du jour ; un composant coûteux ou difficile à tester reste possible, l'interview en annonce le coût — [dit] 2026-12-07
- skills : `new`, `change`, `check`, `release`, `reaudit`, les règles clés en tête de chacun — [proposé] 2026-12-07
- garde : un hook `PreToolUse` testé, qui refuse les gestes interdits dans un dépôt géré (qui contient `docs/memoire/`) et dans une copie de la marketplace `soon` ; inerte ailleurs, en moins de 10 ms — [dit] 2026-12-07
- accord allégé : un hook `PostToolUse` sur `AskUserQuestion` inscrit lui-même l'accord dans `PLAN.md` ; il remplace `consent-capture`, les annonces et `approvals.log` de plugin-plugin — [proposé] 2026-12-07
- outil : un script déterministe appelé par les skills, testé sans session — [proposé] 2026-12-07
- base de faits : datée, avec sondes, revérifiée par `reaudit` — [dit] 2026-12-07
- vérifications : test de chaque hook et script sur entrées simulées, validation stricte de chaque cible, contrôle statique et gratuit des déclencheurs de chaque skill, mesure du coût en contexte (échec au-delà de 1 000 tokens pour `plugin-claude`, alerte pour un plugin généré), test statique de la forme de chaque fichier de mémoire — [dit] 2026-12-07
- évals payantes de plugin-claude : « Non », valeur par défaut ; cas d'évaluation écrits et contrôlés sans coût, non lancés — [hypothèse] 2026-12-07
- hook de reprise : un seul script hooks/scripts/resume.sh sur SessionStart (toutes sources) et PreCompact ; dans un dépôt géré (docs/memoire/ETAT.md au-dessus du dossier de la session) il imprime le point de reprise, lu sur le disque sans rien écrire, borné ; silencieux ailleurs et en phase terminé ; fail-open — [proposé] 2026-12-07
- hook resume, à attraper : SessionStart dans un dépôt géré : le point de reprise sort (mode, phase, étape suivante, accord, à demander, blocages, dernier fait) — [proposé] 2026-12-07
- hook resume, à laisser passer : SessionStart hors d'un dépôt géré : silence, sortie 0, moins de 10 ms — [proposé] 2026-12-07
- bascule : forge.sh handoff décide sur le disque, à la frontière d'étape : étape en cours, il refuse (pas de bascule au milieu d'une étape) ; étape finie, il donne la consigne de l'étape suivante pour un contexte neuf et la journalise ; step done annonce la frontière ; la session principale confie chaque étape à un sous-agent neuf, relit, lance la suite et commite ; l'outil ne distingue pas un sous-agent de sa session (même identifiant de session) : la règle « un contexte, une étape » tient par la consigne des skills et par la construction de relay, pas par un refus — [proposé] 2026-12-07
- chaîne claude -p : forge.sh relay lance une session claude -p neuve par étape ; refusée sans accord valide, sans la ligne « relais payant » du cadrage du plugin visé et sans plafond --budget ; deux sessions sans avancer bloquent l'étape ; les options de permission viennent de Soon, passées telles quelles ; testée avec un faux claude, jamais lancée en vrai ici — [proposé] 2026-12-07
- composants de contexte d'un plugin généré : deux sortes de forge.sh add : usage-memory (l'état du plugin pour ses utilisateurs, portée utilisateur ou projet, borné, avec le test de sa forme) et resume (hook SessionStart qui réinjecte cet état, son test, la règle de bascule du skill) — [proposé] 2026-12-07
- sondes de session : trois sortes de sondes de plus dans la base de faits : init-only (claude --init-only, aucune conversation), print-offline (claude -p vers une adresse locale fermée, clé factice, HOME isolé : aucune dépense possible) et help ; un fait sans sonde gratuite entre « à vérifier », avec son secours — [proposé] 2026-12-07
- question de la mémoire à l'usage : le cadrage d'un plugin neuf porte la ligne « mémoire à l'usage : à demander », valeur recommandée « aucune » ; « relais payant » n'est demandé que si Soon veut la chaîne, et sans cette ligne relay refuse — [proposé] 2026-12-07
- déclenchement du skill marketplace : sur demande seulement : /plugin-forge:marketplace, disable-model-invocation — [dit] 2026-12-08
- lanceur : les deux : un fichier du poste, ${XDG_DATA_HOME:-~/.local/share}/plugin-forge/atelier, à qui Soon donne un alias dans sa config NixOS, et un ./atelier dans le dossier de chaque plugin géré, qui l'appelle, tenu hors de git — [dit] 2026-12-09
- hook wake, à attraper : SessionStart de source clear dans un dépôt géré en phase travail, accord valide, étape 2 à faire : code 2, texte de réveil qui nomme l'étape, l'accord daté et forge.sh takeover — [proposé] 2026-12-09
- hook wake, à laisser passer : SessionStart de source startup dans le même dépôt, sans lanceur : silence, sortie 0 ; hors dépôt géré : silence, sortie 0, moins de 10 ms — [proposé] 2026-12-09
- hook yield, à attraper : Stop sous le lanceur, frontière d'étape atteinte par cette session, aucune tâche d'arrière-plan : la marque de relève est posée pour le lanceur, sortie 0, l'arrêt n'est jamais bloqué — [proposé] 2026-12-09
- hook yield, à laisser passer : Stop sans lanceur, ou au milieu d'une étape, ou une tâche d'arrière-plan en cours : aucune marque, silence, sortie 0 ; hors dépôt géré : moins de 10 ms — [proposé] 2026-12-09

## Langue

- langue avec Soon : français — [dit] 2026-12-07
- langue interne : identifiants et consignes internes en anglais — [dit] 2026-12-07
- langue d'un plugin généré : choisie à l'interview — [dit] 2026-12-07

## Contraintes

- dépendances : bash, git, jq et gh — [dit] 2026-12-07
- plateforme : un fait n'est acquis que si la documentation du jour et `claude plugin validate --strict` le confirment ; version relevée : Claude Code 2.1.337 — [dit] 2026-12-07
- dépôt : `soonlysoul/plugin-claude`, public, déjà créé avec un README seul sur `main` ; travail sur la branche `ccr-1d15b1e4-uabpsb`, livré par une PR — [dit] 2026-12-07
- version de départ : 0.1.0 — [proposé] 2026-12-07
- version minimale de Claude Code : 2.1.326 (`validate --json` avec `provides`, forme exec et `onFailure` des hooks) — [proposé] 2026-12-07
- nom : `plugin-forge` dans le manifeste, la marketplace locale et les commandes (`/plugin-forge:new`…) ; `plugin-claude` échoue à la validation stricte (« reads as one of Anthropic's own », 2.1.337) — [dit] 2026-12-07
- dépôt après renommage : le dépôt GitHub reste `soonlysoul/plugin-claude` pendant cette session ; `homepage` et `repository` désignent déjà `soonlysoul/plugin-forge`, que Soon crée en renommant le dépôt (commande au bilan) — [proposé] 2026-12-07
- emplacement de LECONS.md : `${XDG_DATA_HOME:-~/.local/share}/plugin-forge/LECONS.md` ; `${CLAUDE_PLUGIN_DATA}` existe mais est supprimé à la désinstallation et diffère entre `--plugin-dir` et le plugin installé — [dit] 2026-12-07
- mise au modèle d'un plugin tiers : tout le modèle s'applique ; un plugin tiers que Soon modifie devient un plugin de Soon — renommé `plugin-<domaine>`, déplacé dans un dépôt `soonlysoul/`, auteur et marketplace locale de Soon ; la licence d'origine et l'attribution au tiers sont conservées — [dit] 2026-12-07
- nouveau hook : inerte hors d'un dépôt géré, en moins de 10 ms, testé sur des entrées simulées — [dit] 2026-12-07
- session claude -p d'essai : une dépense : son coût est annoncé, « Non » par défaut — [dit] 2026-12-07
- faits de plateforme du contexte : acquis seulement si la documentation du jour et une sonde les confirment ; chacun entre dans scripts/facts/facts.json avec sa sonde — [dit] 2026-12-07
- livraison du contexte : une PR sur soonlysoul/plugin-claude dont le corps reprend le plan et le bilan ; départ de la branche ccr-1d15b1e4-uabpsb tant que la PR #1 n'est pas fusionnée — [dit] 2026-12-07
- branche de livraison : travail sur une branche neuve feat/contexte-bascule partie de ccr-1d15b1e4-uabpsb ; PR vers ccr-1d15b1e4-uabpsb tant que la PR #1 n'est pas fusionnée ; si la plateforme refuse une autre branche, repli : push sur ccr-1d15b1e4-uabpsb et section ajoutée au corps de la PR #1 — [proposé] 2026-12-07
- version : reste 0.1.0, non publiée ; le CHANGELOG est complété sous cette entrée — [proposé] 2026-12-07
- essai réel du changement de session : « Oui », plafonné : 8 sessions Claude réelles au plus, dans tmux, sur l'abonnement de Soon, sans clé API ni dépense en dollars, dans un plugin jetable sous /tmp sans dépôt distant ; /clear puis lanceur, modèle léger puis modèle du poste ; compte rendu gardé dans le dépôt — [dit] 2026-12-09
- faits de plateforme du changement de session : relus dans la documentation du 2026-12-09 : asyncRewake et son code 2 qui réveille une session au repos, sources de SessionStart, entrée du hook Stop (background_tasks), CLAUDECODE et CLAUDE_CODE_SESSION_ID ; chacun entre dans scripts/facts/facts.json, avec sa sonde gratuite quand il y en a une, sinon « à vérifier » avec son secours ; l'essai réel dit ce qui a été vu — [proposé] 2026-12-09
