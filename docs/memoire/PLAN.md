# Plan — plugin-forge

## Accord

- en attente

## Étapes

### 1. Relève : la commande d'une session neuve

- but : forge.sh takeover <dir> dit à une session neuve — après /clear, ou ouverte par le lanceur — où reprendre : refusée hors phase travail, sans accord valide ou périmé (rien n'est lancé, elle le dit) ; étape en cours : la consigne de reprise de cette étape ; frontière d'étape : la consigne de l'étape suivante, journalisée une fois sous « relève » ; plus d'étape : renvoie au bilan ; la consigne dit le rôle d'une session neuve (elle fait cette étape elle-même, la marque faite et la commite sous l'accord, puis sous le lanceur finit son tour, sinon confie les suivantes à des sous-agents) et ce qu'elle dit d'abord à Soon, en deux lignes ; relancée dans le même état elle redit la même chose sans rien journaliser de plus ; bornée comme la consigne de handoff
- fichiers : scripts/lib/takeover.sh, scripts/lib/handoff.sh, tests/integration/test_takeover.sh
- test : tests/integration/test_takeover.sh, rouge tant que la commande manque : refus hors phase travail et sans accord valide, consigne à la frontière, reprise d'une étape en cours, plan fini, une seule ligne de journal par état, rôle dit sous le lanceur (PLUGIN_FORGE_ATELIER) et sans lui, borne tenue
- vérification : bash tests/integration/test_takeover.sh && bash tests/integration/test_handoff.sh && bash tests/run-all.sh
- commit : feat: relève d'une session neuve, sa consigne lue sur le disque (takeover)
- statut : fait

### 2. Hook de réveil après /clear ou par le lanceur

- but : hooks/scripts/wake.sh, câblé sur SessionStart (startup|clear) avec asyncRewake : dans un dépôt géré en phase travail sous accord valide, après un /clear — ou à l'ouverture par le lanceur (PLUGIN_FORGE_ATELIER) — il sort en code 2, son texte sur stderr : des faits lus sur le disque (plugin, phase, étape suivante, ligne d'accord et sa date, d'où vient la session, la commande forge.sh takeover et ce qu'elle contrôle), jamais un ordre, jamais au nom de Soon ; silence et sortie 0 hors dépôt géré, hors phase travail, sans accord valide, dans un sous-agent, une session claude -p (CLAUDE_CODE_ENTRYPOINT sdk…) ou du relais (PLUGIN_FORGE_RELAY, que relay pose), à l'ouverture ordinaire, et au-delà de trois réveils pour un même état (compteur sous .git/, hors de l'historique) ; chemin muet sur les seuls builtins de bash ; fail-open : une panne ne sort jamais en code 2
- fichiers : hooks/scripts/wake.sh, hooks/hooks.json, scripts/lib/relay.sh, tests/hooks/test_wake.sh, tests/hooks/test_resume.sh, tests/integration/test_relay.sh
- test : tests/hooks/test_wake.sh sur entrées simulées, rouge tant que le script manque : l'exemple à attraper et les exemples à laisser passer du cadrage, chaque cas de silence, le plafond de trois réveils, le texte (faits, pas d'ordre), la médiane du chemin muet sous 10 ms, le câblage asyncRewake dans hooks.json
- vérification : bash tests/hooks/test_wake.sh && bash tests/hooks/test_resume.sh && bash tests/integration/test_relay.sh && bash tests/run-all.sh && claude plugin validate . --strict
- commit : feat(hooks): réveil d'une session neuve après /clear ou par le lanceur
- statut : fait

### 3. Frontière d'étape sous le lanceur : la session cède la place

- but : sous le lanceur (PLUGIN_FORGE_ATELIER, le dossier d'exécution que le lanceur donne à ses sessions), forge.sh step done note la frontière atteinte par cette session (dépôt, session, étape) et dit de commiter puis de finir le tour ; hooks/scripts/yield.sh, sur Stop, pose alors la marque de relève que le lanceur lit — seulement si la frontière notée est celle de cette session et de ce dépôt, phase travail, accord valide, aucune étape en cours, arbre propre hors docs/memoire/, aucune tâche d'arrière-plan en cours ; il ne bloque jamais l'arrêt, n'écrit rien sans lanceur, et reste muet hors dépôt géré sur les seuls builtins de bash ; sans lanceur, step done garde sa ligne de frontière et ajoute qu'un /clear de Soon reprend seul
- fichiers : hooks/scripts/yield.sh, hooks/hooks.json, scripts/lib/memory.sh, scripts/lib/handoff.sh, tests/hooks/test_yield.sh, tests/integration/test_handoff.sh
- test : tests/hooks/test_yield.sh sur entrées simulées, rouge tant que le script manque : marque posée dans l'exemple à attraper ; aucune marque sans lanceur, au milieu d'une étape, avec une tâche d'arrière-plan, pour une autre session, arbre non commité, accord périmé ; sortie 0 partout, jamais de décision de blocage ; médiane du chemin muet sous 10 ms
- vérification : bash tests/hooks/test_yield.sh && bash tests/integration/test_handoff.sh && bash tests/run-all.sh && claude plugin validate . --strict
- commit : feat(hooks): à la frontière d'étape la session au repos cède la place, sous le lanceur
- statut : fait

### 4. Lanceur atelier

- but : scripts/atelier.sh ouvre claude dans le terminal de Soon et change de session à sa place : il donne à ses sessions un dossier d'exécution (PLUGIN_FORGE_ATELIER), surveille la marque de relève, ferme alors la session (SIGTERM, puis SIGKILL après un délai) et en ouvre une neuve dans le dossier du plugin que la marque nomme, avec les mêmes options sauf reprise d'une ancienne conversation et message de départ ; il retire ANTHROPIC_API_KEY et ANTHROPIC_AUTH_TOKEN de l'environnement des sessions et le dit, refuse de se lancer depuis l'intérieur de Claude (CLAUDECODE), plafonne ses relances par heure, s'arrête quand Soon quitte Claude ou quand la session neuve se ferme aussitôt ; forge.sh atelier-install [<dir>] pose le fichier du poste ${XDG_DATA_HOME:-~/.local/share}/plugin-forge/atelier (copie autonome, marquée de sa version, réécrite quand elle diffère) et, dans un dépôt géré, un ./atelier qui l'appelle, tenu hors de git par .git/info/exclude ; forge.sh inventory dit si le lanceur du poste est absent, à jour ou périmé
- fichiers : scripts/atelier.sh, scripts/lib/atelier.sh, scripts/lib/inventory.sh, tests/integration/test_atelier.sh, tests/helpers/fake-claude.sh, tests/integration/test_create.sh
- test : tests/integration/test_atelier.sh avec un faux claude dans le PATH, rouge tant que le lanceur manque : relance à la marque dans le dossier nommé, options rejouées sans reprise ni message, clés d'API retirées, refus sous CLAUDECODE, plafond de relances, arrêt quand claude se ferme sans marque, atelier-install (fichier du poste, ./atelier, exclusion git, réécriture d'une copie périmée), ligne de l'inventaire
- vérification : bash tests/integration/test_atelier.sh && bash tests/run-all.sh
- commit : feat: lanceur atelier, une session neuve à chaque frontière d'étape sans /clear
- statut : fait

### 5. Modèle et faits de plateforme du changement de session

- but : docs/MODELE.md dit le changement de session : M26 (bascule) nomme la relève d'une session neuve, le réveil et le lanceur de plugin-forge, et garde que rien ne vide le contexte de l'intérieur ni ne lit le transcript ; M25 et M8 disent ce qu'est un hook à réveil sur SessionStart (asyncRewake, code 2 qui réveille et ne bloque rien, fail-open, onFailure sans effet sur un hook d'arrière-plan) ; scripts/facts/facts.json porte les faits relus le 2026-12-09 — asyncRewake et son code 2, le délai qui s'y applique, l'entrée du hook Stop (background_tasks, stop_hook_active), les raisons de SessionEnd, CLAUDECODE, CLAUDE_CODE_SESSION_ID mis à jour par /clear — avec une sonde gratuite quand il y en a une (le validateur accepte asyncRewake), sinon « à vérifier » avec son secours ; check et le contrôle de forme acceptent le hook de réveil
- fichiers : docs/MODELE.md, scripts/facts/facts.json, scripts/lib/check.sh, tests/components-form.sh, tests/static/test_model.sh, tests/static/test_facts.sh, tests/integration/test_check.sh
- test : tests/static/test_model.sh et tests/static/test_facts.sh, rouges d'abord : la règle de bascule sans la relève ni ses sources, un fait cité absent de la base ; tests/integration/test_check.sh : un hook de réveil d'essai bien formé ne fait aucun écart, un hook SessionStart qui se dit fail-closed reste un écart
- vérification : bash tests/static/test_model.sh && bash tests/static/test_facts.sh && bash tests/integration/test_check.sh && bash scripts/forge.sh facts check && bash scripts/forge.sh check . && bash tests/run-all.sh
- commit : feat(modele): changement de session dans la règle de bascule, faits de plateforme du réveil
- statut : à faire

### 6. Parcours et skills : /clear reprend seul, le lanceur enchaîne

- but : docs/PARCOURS.md, section 4, dit le changement de session : sans lanceur le travail continue une étape par sous-agent et un /clear de Soon reprend seul ; sous le lanceur une session fait une étape, la commite et finit son tour ; une session réveillée lance forge.sh takeover et suit sa consigne ; après l'accord, forge.sh atelier-install <dir> pose le lanceur, et le bilan donne la ligne d'alias ; les règles clés de new et de change (« One context, one step ») le disent en une phrase ; le pied du point de reprise (hooks/scripts/resume.sh) nomme forge.sh takeover, dans sa borne de 4 000 octets
- fichiers : docs/PARCOURS.md, skills/new/SKILL.md, skills/change/SKILL.md, hooks/scripts/resume.sh, tests/static/test_parcours.sh, tests/static/test_skills.sh, tests/hooks/test_resume.sh
- test : tests/static/test_parcours.sh, rouge tant que le parcours et les deux skills ne disent pas la relève, le /clear qui reprend seul et le lanceur ; tests/hooks/test_resume.sh, rouge tant que le point de reprise ne nomme pas forge.sh takeover
- vérification : bash tests/static/test_parcours.sh && bash tests/static/test_skills.sh && bash tests/hooks/test_resume.sh && bash scripts/forge.sh triggers . && bash scripts/forge.sh cost . && bash tests/run-all.sh
- commit : feat(skills): changement de session dans le parcours — /clear reprend seul, le lanceur enchaîne
- statut : à faire

### 7. Essai réel du changement de session

- but : sous le « Oui » plafonné du cadrage : 8 sessions Claude réelles au plus, dans tmux, environnement nettoyé, sur l'abonnement, sans clé API, plugin chargé par --plugin-dir, dans un plugin jetable sous /tmp sans dépôt distant (plan de deux étapes minuscules, accord posé par l'outil d'essai) ; d'abord /clear puis le lanceur avec un modèle léger, ensuite avec le modèle du poste ; le compte rendu docs/essais/releve-<date>.md dit pour chaque session ce qui a été fait et vu (réveil, relève, étape faite et commitée, session suivante), les jetons lus quand ils sont lisibles, et ce qui n'a pas marché ; si la session neuve hésite, le texte du réveil est corrigé — ses tests avec — et l'essai repris dans le plafond ; les faits vus sont datés dans la base, les autres restent « à vérifier »
- fichiers : docs/essais/, tests/real/trial.sh, hooks/scripts/wake.sh, scripts/lib/takeover.sh, tests/hooks/test_wake.sh, scripts/facts/facts.json
- test : aucun — essai réel, non rejouable sans session ; preuve : le compte rendu et la trace du plugin jetable (journal, git log) gardée avec lui
- vérification : bash tests/run-all.sh && bash scripts/forge.sh facts check
- commit : docs(essais): essai réel du changement de session
- statut : à faire

### 8. Documentation et vérifications finales

- but : le README dit le changement de session : ce que fait /clear dans un dépôt géré en cours de travail, le lanceur (fichier du poste, ./atelier, la ligne d'alias pour la config NixOS, les options passées à claude), ce qui ne démarre jamais seul, les garde-fous, les limites connues (jugement de la session neuve, comportements vus avec la version relevée, question « dossier de confiance ») et ce que l'essai réel a montré ; le CHANGELOG porte la nouveauté ; conditions de fin vérifiées
- fichiers : README.md, CHANGELOG.md, tests/integration/test_self.sh
- test : tests/integration/test_self.sh, rouge tant que le README ne dit pas forge.sh takeover, forge.sh atelier-install, le /clear qui reprend seul et les limites du réveil
- vérification : bash tests/integration/test_self.sh && bash tests/run-all.sh && claude plugin validate . --strict && bash scripts/forge.sh check . && bash scripts/forge.sh triggers . && bash scripts/forge.sh cost . && bash scripts/forge.sh memory-check .
- commit : docs: changement de session dans le README et le CHANGELOG
- statut : à faire

## Hypothèses et risques

- hypothèse : pas de nouvelle version dans cette PR : la publication de 0.2.0 reste à /plugin-forge:release, sur demande ; le CHANGELOG reçoit la nouveauté sous une entrée non publiée si le modèle l'admet, sinon sous l'entrée en cours
- hypothèse : plugin-forge n'est pas installé sur ce poste (absent de enabledPlugins) : l'essai réel le charge par --plugin-dir ; les hooks n'agiront dans les sessions de Soon qu'une fois le plugin installé
- risque : la reprise seule dépend du jugement de la session neuve : elle peut demander une confirmation au lieu de reprendre ; repli : elle dit où on en est et un mot de Soon suffit ; l'essai réel le mesure
- risque : le réveil (asyncRewake, code 2) est documenté ; la fermeture propre de claude sur SIGTERM et CLAUDE_CODE_ENTRYPOINT ne le sont pas : vus par plugin-appforge sur Claude Code 2.1.337 ; si la plateforme change, le lanceur ne relance plus et le repli est /clear
- risque : l'essai réel ouvre de vraies sessions depuis cette session (tmux) : 8 au plus, dans /tmp, sans dépôt distant ni clé API ; il peut montrer qu'un texte de réveil doit être réécrit
- hypothèse : étape 1 : PLUGIN_FORGE_ATELIER, que lit forge.sh takeover, est une cinquième variable d'environnement de l'outil ; tests/lib.sh la retire pour toute la suite et tests/static/test_independence.sh la liste et prouve ce retrait — deux fichiers hors de ceux de l'étape, touchés parce que ce contrôle rougissait ; aucune assertion retirée
- hypothèse : étape 1 : un état de relève = plan, étape, statut — d'où vient la session n'en fait pas partie ; plus d'étape à faire, la relève ne journalise rien, comme handoff, et tient en une ligne « relève — session neuve, … — plan fini … »
- hypothèse : étape 2 : l'état que compte le hook de réveil = l'étape suivante et son statut, sous une même ligne d'accord : un nouvel accord repart de 1 — sans cela un plan laissé à trois réveils rendrait muet le même numéro d'étape du plan suivant ; le compteur tient en trois lignes (état, nombre, ligne d'accord) ; le réveil est compté avant l'attente ; un compteur impossible à écrire, ou illisible pour son état, ne réveille rien
- hypothèse : étape 2 : le hook se tait quand il ne peut pas dire juste : dossiers trop longs pour que la commande tienne dans les 2 000 octets (plutôt qu'une commande coupée), chemin qui porte un caractère de contrôle, numéro d'étape qui n'en est pas un, ligne d'accord qu'il ne sait pas citer ; une garde (trap EXIT) fait sortir en code 0 un script coupé sur le disque, que bash quitterait en code 2, celui du réveil
- hypothèse : étape 2 : sous le lanceur le texte dit ce que fait le lanceur en général (il ferme une session à une frontière d'étape et en ouvre une neuve), pas qu'il a fermé la session précédente : le hook ne sait pas s'il y en avait une ; le texte de source clear renvoie au README et à docs/PARCOURS.md pour « le travail continue seul », que les étapes 6 et 8 restent à écrire
- hypothèse : étape 2 : fichiers hors de la liste de l'étape — README.md, section Sécurité : « Quatre hooks » et un paragraphe sur hooks/scripts/wake.sh, parce que tests/integration/test_self.sh exige que chaque script de hook y soit nommé (l'étape 8 l'étoffe) ; tests/lib.sh et tests/static/test_independence.sh : la suite retire PLUGIN_FORGE_RELAY, PLUGIN_FORGE_WAKE_DELAY et CLAUDE_CODE_ENTRYPOINT, et le prouve ; tests/helpers/fake-claude.sh : le faux claude consigne la marque reçue ; forge.sh relay --dry-run montre PLUGIN_FORGE_RELAY=1 devant la commande
- hypothèse : étape 3 : le chemin muet de yield.sh teste le lanceur puis la note avant de lire son entrée, l'événement ensuite — et non l'événement d'abord : l'entrée d'un hook Stop porte le dernier message de la session et bash lit un tube octet par octet (99 ms mesurés pour 200 000 octets) ; sans lanceur ou sans note le hook ne lit rien, 3 ms quelle que soit l'entrée
- hypothèse : étape 3 : la ligne de frontière suit l'accord : sans accord valide elle reste celle d'avant, sans dire de commiter ni qu'un /clear continue seul ; sous le lanceur step done note la frontière même sans accord (un fait : le hook Stop contrôle l'accord), ligne de session vide sans CLAUDE_CODE_SESSION_ID ; il ne dit de commiter puis de finir le tour que si la note est écrite et porte la session ; resume lit la note sans jamais l'écrire : la ligne du lanceur pour la session de la note, sinon la ligne sans lanceur
- hypothèse : étape 3 : une note est périmée pour de bon, et retirée par le hook à l'arrêt de la session qu'elle nomme, quand son dossier n'est plus un dépôt géré (chemin non absolu, plus de docs/memoire/ETAT.md), que PLAN.md manque, que son étape n'est pas un numéro, qu'une étape est en cours ou que la première étape à faire n'est plus la sienne ; elle reste dans les autres cas (autre session, tâche ou cron en attente, phase, accord, travail non commité, pas de dépôt git) ; background_tasks ou session_crons autre qu'une liste vide (null compris), ou une entrée qui n'est pas un objet entier : aucune marque
- hypothèse : étape 3 : yield.sh se tait aussi dans une session claude -p (CLAUDE_CODE_ENTRYPOINT sdk…) ou du relais (PLUGIN_FORGE_RELAY) : lancées depuis une session du lanceur elles portent son dossier, et leur arrêt ferait fermer la session interactive ; git status est limité au dossier du plugin hors docs/memoire/ et lancé avec --no-optional-locks (sans lui il réécrit .git/index, vu par le test) ; l'entrée Stop de hooks.json déclare onFailure continue, sans effet sur Stop, comme l'écrit forge.sh add
- hypothèse : étape 3 : fichiers hors de la liste de l'étape — README.md, section Sécurité (« Cinq hooks … sur cinq événements » et un paragraphe sur hooks/scripts/yield.sh, que tests/integration/test_self.sh exige) ; tests/lib.sh retire CLAUDE_CODE_SESSION_ID, que l'outil lit désormais, et tests/static/test_independence.sh le liste (six variables) et prouve ce retrait ; tests/hooks/test_resume.sh : la liste des événements de hooks.json prend Stop, avec yield.sh seul dessus — aucune assertion retirée
- risque : étape 3 : la marque de relève, une fois posée, n'est pas retirée si la session reprend avant que le lanceur n'agisse (un message de Soon juste après l'arrêt), et un autre hook Stop peut bloquer l'arrêt que yield.sh a vu : au lanceur (étape 4) de consommer la marque aussitôt et de fermer une session au repos
- hypothèse : étape 4 : forme du lanceur — claude tourne au premier plan, dans un sous-shell qui écrit son pid dans le dossier d'exécution puis devient claude (exec) ; un veilleur à l'arrière, hors du terminal, guette la marque ; SIGTERM et SIGHUP gardent leur disposition par défaut : bash lance alors le piège EXIT aussitôt, qui ferme la session (un gestionnaire à soi serait retenu jusqu'à la fin de claude) ; un lanceur tué net (SIGKILL) laisse ce soin au veilleur, qui lit la fin d'un tube nommé que le lanceur seul tient ouvert ; ce que bash dirait d'une session finie par un signal n'est pas montré ; l'état du terminal (stty) est remis avant une relance
- hypothèse : étape 4 : options non rejouées à la relance — en plus de la liste du plan, tout mot qui suit une option retirée jusqu'à l'option suivante, tous les mots de tête, et tout à partir de « -- » ; un message placé après la valeur d'une autre option ne se distingue pas de cette valeur : il est rejoué (limite dite en tête du script) ; -p et --print ne sont refusés qu'avant « -- » ; le dossier d'exécution va sous XDG_RUNTIME_DIR, sinon TMPDIR, sinon /tmp, le premier où mktemp réussit
- hypothèse : étape 4 : la copie du poste est scripts/atelier.sh octet pour octet — « marquée de sa version » se lit « sa version est son contenu » : inventory et atelier-install comparent les contenus (cksum), sans numéro ; ./atelier lit l'emplacement du fichier du poste quand il tourne, par la même expression que l'outil, et ne porte aucun chemin du poste ; son marqueur est sa deuxième ligne, « # plugin-forge atelier » ; un fichier déjà ignoré par git (git check-ignore) n'est pas ajouté une seconde fois à .git/info/exclude ; un refus ne pose rien, fichier du poste compris
- hypothèse : étape 4 : réglages du lanceur — PLUGIN_FORGE_ATELIER_POLL (1 s entre deux regards à la marque) et PLUGIN_FORGE_ATELIER_GRACE (10 s entre SIGTERM et SIGKILL) à côté de PLUGIN_FORGE_ATELIER_MAX ; fichiers hors de la liste de l'étape : tests/lib.sh retire CLAUDECODE, ces trois réglages, ANTHROPIC_API_KEY et ANTHROPIC_AUTH_TOKEN, que le lanceur lit — la suite, lancée depuis une session, voyait le lanceur refuser — et tests/static/test_independence.sh liste les neuf variables du lanceur, prouve ces retraits et fait tourner le test du lanceur depuis le poste piégé ; aucune assertion retirée ; README.md non touché (test_self.sh reste vert)
- risque : étape 4 : non prouvé sans vrai claude — Ctrl-Z dans une session du lanceur (si claude ne suspend que lui-même, le lanceur garde le terminal jusqu'à un SIGCONT) et la remise en état du terminal par claude à sa fermeture sur SIGTERM ; à voir à l'essai réel (étape 7)

## Gestes sortants

- branche feat/releve-session poussée sur soonlysoul/plugin-forge
- pull request feat/releve-session → main sur soonlysoul/plugin-forge, corps : le plan et le bilan
- essai réel : 8 sessions Claude au plus sur l'abonnement de Soon, dans tmux, dans un plugin jetable sous /tmp — rien n'en sort

## Écarts après l'accord

- 2026-12-09 : ligne d'accord pas encore inscrite quand l'étape 1 a fini (hook d'accord non chargé, « Oui » de Soon donné dans la session) : rien n'est commité ; l'état de chaque étape est gardé (git write-tree) pour un commit par étape dès que Soon aura inscrit la ligne
