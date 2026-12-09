# Plan — plugin-forge

## Accord

- accord : « Oui » — 2026-12-08T19:53:45Z — cadrage 56965ba42e28b551e7cba1c419ff1bf7fd4e11ee
- question : « Approuver le plan ? » ; réponse de Soon, « Oui », sans note, par `AskUserQuestion` ; le hook d'accord de plugin-forge n'étant pas chargé dans cette session, la ligne vient de `forge.sh accord-line`, par la commande que Soon a donnée lui-même dans la conversation

## Étapes

### 1. Suite indépendante de la langue du poste

- but : la suite est verte sur un poste en fr_FR.UTF-8 comme en locale C : le tri des fichiers changés de test_release.sh se fait en LC_ALL=C
- fichiers : tests/integration/test_release.sh
- test : tests/integration/test_release.sh, rouge aujourd'hui sous fr_FR.UTF-8 (ordre CHANGELOG.md avant .claude-plugin/plugin.json)
- vérification : bash tests/run-all.sh
- commit : fix(tests): tri des fichiers changés indépendant de la langue du poste
- statut : fait

### 2. Mémoire et ouverture d'un travail sur le catalogue

- but : un mode « catalogue » de la mémoire, sous ${XDG_DATA_HOME:-~/.local/share}/plugin-forge/marketplace/docs/memoire/ (forge.sh market-home) ; forge.sh market-open <copie> ouvre une copie git du catalogue soon seulement sous l'accord valide de ce plan de catalogue, avec le marqueur que la garde lit déjà ; market-close la referme ; release-open inchangé
- fichiers : scripts/lib/market.sh, scripts/lib/memory.sh, scripts/forge.sh, tests/integration/test_market.sh, tests/lib.sh
- test : tests/integration/test_market.sh, rouge tant que market-home, market-open et market-close manquent : refus sans accord, refus d'un dossier qui n'est pas une copie du catalogue, marqueur posé puis retiré, garde qui laisse passer commit et push de branche une fois ouvert
- vérification : bash tests/integration/test_market.sh && bash tests/hooks/test_guard.sh
- commit : feat(market): mémoire et ouverture d'un travail sur le catalogue soon
- statut : fait

### 3. État du catalogue, en lecture seule

- but : forge.sh market-status <copie> lit GitHub (gh) et la copie, sans rien écrire : pour chaque entrée, le plugin.json de la branche par défaut (nom, version, description) et l'étiquette <nom>--v<version> ; les PR ouvertes du catalogue, chacune essayée contre main et contre les autres (git merge-tree) ; les dépôts publics du propriétaire qui portent un plugin absent du catalogue ; les branches déjà fusionnées ; le tableau et les lignes d'installation du README face à marketplace.json ; la validation stricte ; release-check signale une PR ouverte du catalogue qui nomme déjà le plugin
- fichiers : scripts/lib/market.sh, scripts/lib/release.sh, tests/helpers/fake-gh.sh, tests/integration/test_market.sh, tests/integration/test_release.sh
- test : tests/integration/test_market.sh avec un faux gh et un catalogue d'essai (dérive de description, étiquette manquante, deux PR en conflit, plugin public non listé, branche fusionnée), rouge tant que market-status manque ; la commande ne change ni la copie ni ses branches
- vérification : bash tests/integration/test_market.sh && bash tests/integration/test_release.sh
- commit : feat(market): état du catalogue soon lu sur GitHub
- statut : fait

### 4. Ajouter un plugin et aligner les descriptions

- but : forge.sh market-add <copie> <propriétaire/dépôt> écrit l'entrée d'un plugin, géré par plugin-forge ou non, depuis son plugin.json sur GitHub (même nom que le dépôt, dépôt public, étiquette de sa version) : marketplace.json, ligne du tableau et ligne d'installation du README ; forge.sh market-sync <copie> aligne en une fois toutes les descriptions qui ont dérivé ; release-entry écrit par la même fonction ; rien n'est commité ; refus si la copie n'est pas ouverte
- fichiers : scripts/lib/market.sh, scripts/lib/release.sh, tests/integration/test_market.sh
- test : tests/integration/test_market.sh : ajout, refus d'un nom qui diffère du dépôt, refus d'une copie fermée, synchronisation de deux dérives en une passe, idempotence ; rouge tant que market-add et market-sync manquent ; test_release.sh reste vert
- vérification : bash tests/integration/test_market.sh && bash tests/integration/test_release.sh && claude plugin validate <catalogue d'essai> --strict
- commit : feat(market): ajout d'un plugin et alignement des descriptions du catalogue
- statut : fait

### 5. Retirer ou renommer un plugin, et les commandes de Soon

- but : forge.sh market-remove <copie> <nom> [--to <successeur>] [--force-remove] retire l'entrée, renvoie le nom vers null ou vers le successeur dans renames (historique gardé, chaînes valides), retire sa ligne du tableau et sa ligne d'installation, nomme les autres mentions du README à relire ; --force-remove pose forceRemoveDeletedPlugins ; forge.sh market-commands <copie> [--pr <n>...] [--archive <dépôt>...] donne à Soon, dans l'ordre, les fusions, les archivages, les désinstallations de secours et la mise à jour d'un poste ; n'exécute rien
- fichiers : scripts/lib/market.sh, tests/integration/test_market.sh
- test : tests/integration/test_market.sh : retrait vers null, renvoi vers un successeur, chaîne existante (flutter-forge → plugin-flutter → null) validée strictement, README nettoyé, --force-remove, commandes dans l'ordre ; rouge tant que market-remove et market-commands manquent
- vérification : bash tests/integration/test_market.sh && claude plugin validate <catalogue d'essai> --strict
- commit : feat(market): retrait et renommage d'un plugin du catalogue
- statut : fait

### 6. Skill marketplace

- but : skills/marketplace/SKILL.md, sur demande seulement (disable-model-invocation), règles clés en tête : état d'abord, un plan et un seul accord, copie ouverte par market-open puis refermée, une PR qui regroupe les changements, jamais de fusion, d'étiquette ni de push sur main ; message de la garde qui nomme release et marketplace ; coût permanent sous 1 000 tokens
- fichiers : skills/marketplace/SKILL.md, hooks/scripts/guard.sh, tests/static/test_skills.sh, tests/hooks/test_guard.sh
- test : tests/static/test_skills.sh, rouge tant que le skill manque ou que sa forme s'écarte du modèle (en-tête, Key rules, chemins cités, disable-model-invocation, outils cités qui existent)
- vérification : bash tests/run-all.sh && bash scripts/forge.sh cost . && claude plugin validate . --strict
- commit : feat(skills): skill marketplace, la gestion du catalogue soon sur demande
- statut : fait

### 7. Modèle, faits et documentation

- but : M23 et le README disent le mode catalogue ; deux faits datés : forceRemoveDeletedPlugins accepté par la validation stricte (sonde gratuite) et son effet sur les postes, « à vérifier » avec son secours ; CHANGELOG 0.1.0 complété
- fichiers : docs/MODELE.md, scripts/facts/facts.json, README.md, CHANGELOG.md, tests/static/test_model.sh, tests/static/test_facts.sh
- test : tests/static/test_facts.sh et tests/static/test_model.sh, rouges tant que les faits cités par M23 manquent à la base
- vérification : bash scripts/forge.sh reaudit && bash tests/run-all.sh
- commit : docs: le mode catalogue dans le modèle, les faits et le README
- statut : fait

### 8. Préparer plugin-forge 0.1.0

- but : première publication : forge.sh release-prepare . 0.1.0 date l'entrée du CHANGELOG ; README : installation depuis soonlysoul/claude-plugins, dépôt soonlysoul/plugin-forge ; forge.sh release-check . vert hors arbre propre
- fichiers : CHANGELOG.md, README.md
- test : tests/static/test_components.sh et forge.sh release-check . : la ligne d'installation « plugin install plugin-forge@soon » présente, entrée 0.1.0 datée
- vérification : bash tests/run-all.sh && claude plugin validate . --strict && bash scripts/forge.sh check .
- commit : chore(release): plugin-forge 0.1.0
- statut : fait

## Hypothèses et risques

- hypothèse : évals payantes : « Non », comme le cadrage le dit déjà ; aucun cas d'évaluation lancé
- risque : l'effet de forceRemoveDeletedPlugins sur un nom renvoyé vers null n'est pas dit clairement par la documentation : fait « à vérifier », désinstallations de secours au bilan
- risque : le dépôt s'appelle encore soonlysoul/plugin-claude : l'entrée du catalogue vers soonlysoul/plugin-forge ne marche qu'après le renommage par Soon
- risque : la suite prend environ 3 minutes ; market-status dépend de gh : les tests passent par un faux gh, jamais par le réseau
- hypothèse : étape 3 : market-status compte comme écart (sortie 1) les branches fusionnées encore présentes et les plugins publics hors du catalogue ; « à relire » (un nom de renames encore cité au README, ce qu'une section de migration fait à bon droit) ne compte pas ; une copie superficielle, comme celle que Claude Code tient, compte « non vérifié » : ni essai de fusion des PR, ni recherche des branches que main contient
- hypothèse : étape 4 : market-sync laisse telle quelle, avec une ligne, une entrée dont la source n'est pas GitHub, sans la compter dans la sortie ; une source épinglée (ref ou sha) n'est jamais réécrite : une description qui a dérivé y est un ÉCART à aligner à la main, le rédacteur commun ôterait l'épingle ; une ligne « à la main » du rédacteur (README sans tableau ou sans lignes d'installation) compte comme écart
- hypothèse : étape 4 : market-add refuse aussi un plugin.json sans description et un dépôt introuvable ou non lu ; un plugin.json sans version ou des étiquettes non lues donnent un avertissement, comme l'étiquette manquante ; une entrée dont le nom est aussi une clé de renames n'est pas traitée ici (la validation stricte l'accepte) : à l'étape 5, market-remove et renames
- hypothèse : étape 5 : market-remove refuse aussi un successeur qui est lui-même une clé de renames (Claude Code suit renames avant plugins : la validation stricte voit un cycle à travers un tel nom) et un catalogue dont renames ne se résout déjà pas ; une entrée que renames renvoie déjà vers la même cible est retirée sans toucher sa clé
- hypothèse : étape 5 : market-commands, origin/main illisible : les gestes de secours couvrent chaque clé de renames de l'arbre de travail, chaîne suivie jusqu'au bout (null : désinstallation ; successeur : installation puis désinstallation), pas seulement les clés vers null ; un nom encore listé dans l'arbre n'en a aucun
- hypothèse : étape 5 : après un renvoi --to, market-remove ne propose pas d'archiver l'ancien dépôt (GitHub redirige le nom d'un dépôt renommé vers le nouveau) ; market-commands refuse --archive d'un dépôt qui porte encore une entrée, du catalogue lui-même, et --delete-branch main ou master
- hypothèse : étape 7 : deux faits du catalogue de plus que le but n'en nomme, chacun avec sa sonde validate gratuite : marketplace-force-remove-boolean (une valeur non booléenne est refusée, « expected boolean ») et marketplace-renames-entry-mapped-null (une entrée aussi renvoyée vers null passe) ; marketplace-renames reste tel quel, étendu par marketplace-renames-chain-keys-first

## Gestes sortants

- branche feat/marketplace dans soonlysoul/plugin-claude, poussée
- pull request feat/marketplace → main sur soonlysoul/plugin-claude, corps : le plan et le bilan

## Écarts après l'accord

- 2026-12-08 : étape 2 : tests/memory-form.sh touché hors liste — la liste des modes y vit (MF_MODES, partagée par memory.sh) ; sans « catalogue » là, memory-check refusait la mémoire du catalogue
- 2026-12-08 : étape 6 : tests/static/test_parcours.sh touché hors liste — son épingle sommait les octets de toutes les descriptions (1 626 pour les cinq d'avant) et un sixième skill la dépassait (1 898) ; les cinq restent épinglées à 1 626, marketplace l'est sur son propre texte (306 octets), un skill sans épingle échoue ; coût permanent mesuré 743 tokens sous le seuil de 1 000
- 2026-12-08 : étape 7 : skills/check/SKILL.md touché hors liste — test_model.sh exige que le skill check renvoie aux règles M1 à la dernière ; M27 ajoutée, « M1 to M26 » devient « M1 to M27 » (corps du skill, description inchangée)
- 2026-12-08 : étape 7 : tests/integration/test_self.sh touché hors liste — il exigeait « reste une décision de Soon » au README, que la décision de Soon du 2026-12-08 (plugin-forge remplace plugin-plugin dans la marketplace) rend fausse ; l'assertion dit maintenant le remplacement décidé et refuse l'ancienne phrase ; s'y ajoutent /plugin-forge:marketplace parmi les skills, la section « Le catalogue soon » (commandes, copie par défaut, mémoire, une seule PR, gestes de Soon), la ligne de la garde et trois faits du catalogue cités par les limites
- 2026-12-08 : le cadrage (lignes « succession » et « plugin-plugin ») dit le remplacement de plugin-plugin fait « dans ce plan » ; le plan approuvé le confie à la PR du catalogue qui suit, par le skill marketplace sous son propre accord (décision du 2026-12-08) ; le cadrage n'est pas réécrit, pour ne pas périmer l'accord
- 2026-12-08 : étape 8 : tests/integration/test_self.sh, hors des fichiers de l'étape, reçoit deux assertions vues rouges puis vertes — l'entrée 0.1.0 du CHANGELOG datée (première publication) et, dans la section Installation du README, « claude plugin uninstall plugin-plugin@soon --scope user » ; test_components.sh n'assertait rien du README ni du CHANGELOG, et release-check ne lit pas la date de l'entrée
