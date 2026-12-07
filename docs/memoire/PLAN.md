# Plan — plugin-forge

Construit dans le dépôt `soonlysoul/plugin-claude`, sur la branche `ccr-1d15b1e4-uabpsb`. Chaque étape : son test vu rouge puis vert, la vérification, un commit local. Les sorties rouges et vertes vont au journal.

## Accord

- accord : « Oui » — 2026-12-07T09:28:48Z — cadrage b3e6241722bac25d438ec57203d4403692ddd203
- question : « Approuver le plan ? » ; réponse de Soon recopiée mot pour mot, sans note ; recopiée par Claude, les hooks de plugin-forge n'étant pas chargés dans cette session

## Étapes

### 1. Charpente du plugin

- but : un plugin `plugin-forge` 0.1.0 chargeable et validé en strict, avec son harnais de tests
- fichiers : `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, `LICENSE`, `CHANGELOG.md`, `.gitignore`, `tests/lib.sh`, `tests/run-all.sh`, `tests/static/test_manifest.sh`
- test : `tests/static/test_manifest.sh`, rouge tant que les manifestes manquent
- vérification : `bash tests/run-all.sh`
- commit : `feat: charpente de plugin-forge`
- statut : fait

### 2. Mémoire en fichiers Markdown

- but : écrire, tenir et contrôler `docs/memoire/` — `ETAT.md` (40 lignes au plus), `CADRAGE.md` (source et date par ligne), `PLAN.md`, `DECISIONS.md`, `JOURNAL.md` (compacté au-delà de 300 lignes), reprise sans question répétée
- fichiers : `scripts/forge.sh`, `scripts/lib/common.sh`, `scripts/lib/memory.sh`, `tests/memory-form.sh`, `tests/static/test_memory.sh`, `tests/integration/test_memory.sh`
- test : `tests/integration/test_memory.sh` et `tests/static/test_memory.sh`, rouges tant que l'outil manque ; copies faussées de chaque fichier refusées
- vérification : `bash tests/run-all.sh`
- commit : `feat: mémoire docs/memoire/ et contrôle de sa forme`
- statut : fait

### 3. Leçons transverses

- but : `LECONS.md` sous `${XDG_DATA_HOME:-~/.local/share}/plugin-forge/` — faits de plateforme (version, date, source), pièges, préférences ; lu à l'inventaire, complété au bilan ; une leçon contre le modèle est marquée, jamais appliquée
- fichiers : `scripts/lib/lessons.sh`, `tests/integration/test_lessons.sh`
- test : `tests/integration/test_lessons.sh`, rouge tant que la commande manque
- vérification : `bash tests/run-all.sh`
- commit : `feat: leçons transverses LECONS.md`
- statut : fait

### 4. Base de faits et ré-audit

- but : les faits de plateforme que le modèle cite, chacun daté (2.1.337, 2026-12-07) avec sa source — page de la documentation ou sonde relancée par `claude plugin validate --strict` ; `reaudit` relance les sondes, compare les sortes de composants que le validateur déclare, liste les faits à revérifier
- fichiers : `scripts/facts/facts.json`, `scripts/facts/probes/`, `scripts/lib/facts.sh`, `tests/static/test_facts.sh`, `tests/integration/test_reaudit.sh`
- test : `tests/static/test_facts.sh` et `tests/integration/test_reaudit.sh`, rouges tant que la base manque ; une sonde faussée est relevée
- vérification : `bash scripts/forge.sh reaudit` puis `bash tests/run-all.sh`
- commit : `feat: base de faits datée, sondes et ré-audit`
- statut : fait

### 5. Modèle et contrôle des écarts

- but : `docs/MODELE.md`, chaque règle avec son contrôle, sa raison et sa source ; `check` liste les écarts d'un plugin sans rien modifier, sur tous les composants que la plateforme accepte
- fichiers : `docs/MODELE.md`, `scripts/lib/check.sh`, `tests/static/test_model.sh`, `tests/integration/test_check.sh`, `tests/helpers/plugin.sh`
- test : `tests/static/test_model.sh` (règle sans contrôle, raison ou source ; fait cité absent) et `tests/integration/test_check.sh` (un plugin d'essai faussé par catégorie d'écart), rouges d'abord
- vérification : `bash tests/run-all.sh`
- commit : `feat: modèle docs/MODELE.md et contrôle des écarts`
- statut : fait

### 6. Garde des gestes interdits

- but : un hook `PreToolUse` qui refuse, dans un dépôt géré et dans une copie de la marketplace `soon`, fusion, push sur `main`, push forcé, réécriture d'historique, étiquette, release, suppression de dépôt, modification de la marketplace hors publication et réponse pré-remplie à une question ; inerte ailleurs en moins de 10 ms
- fichiers : `hooks/hooks.json`, `hooks/scripts/guard.sh`, `tests/hooks/test_guard.sh`
- test : `tests/hooks/test_guard.sh` sur entrées simulées — chaque geste interdit refusé, chaque geste permis passé, texte cité entre guillemets ignoré, latence hors contexte — rouge tant que le hook manque
- vérification : `bash tests/hooks/test_guard.sh` puis `bash tests/run-all.sh`
- commit : `feat: garde PreToolUse des gestes interdits`
- statut : fait

### 7. Accord unique

- but : un hook `PostToolUse` sur `AskUserQuestion` inscrit lui-même dans `PLAN.md` le « Oui » sans note à « Approuver le plan ? », daté et lié à l'empreinte de `CADRAGE.md` ; la garde refuse tout geste sortant (push, PR, création de dépôt) sans cet accord valide, et refuse que Claude écrive la ligne
- fichiers : `hooks/scripts/accord.sh`, `hooks/hooks.json`, `hooks/scripts/guard.sh`, `scripts/lib/memory.sh`, `tests/hooks/test_accord.sh`, `tests/hooks/test_guard.sh`
- test : `tests/hooks/test_accord.sh` (« Oui » inscrit ; « Non », note, autre question, réponse lue dans l'entrée : rien) et cas d'accord de `test_guard.sh`, rouges d'abord
- vérification : `bash tests/run-all.sh`
- commit : `feat: accord unique inscrit par un hook`
- statut : fait

### 8. Charpente et composants d'un plugin généré

- but : poser la charpente d'un plugin (manifestes, licence, README, CHANGELOG, harnais, mémoire) et ajouter chaque sorte de composant que la plateforme accepte — skill, commande, agent, hook, script, exécutable `bin/`, serveur MCP déclaré ou écrit, serveur LSP, style de sortie, thème, moniteur, workflow, channel, option `userConfig`, dépendance, module de hooks, cas d'évaluation — avec son test et l'annonce de son coût
- fichiers : `scripts/lib/scaffold.sh`, `scripts/lib/components.sh`, `scripts/templates/`, `tests/integration/test_scaffold.sh`, `tests/integration/test_components.sh`
- test : `tests/integration/test_components.sh` — un plugin d'essai portant toutes les sortes passe la validation stricte et sa propre suite ; chaque test de composant vu rouge avant le composant — rouge tant que les commandes manquent
- vérification : `bash tests/run-all.sh`
- commit : `feat: charpente et composants d'un plugin généré`
- statut : fait

### 9. Déclencheurs et coût

- but : contrôle statique et gratuit des déclencheurs de chaque skill (phrases attendues présentes, phrases proches absentes, aucune chez un autre skill, frontière écrite) ; mesure du coût en contexte permanent, échec au-delà de 1 000 tokens pour `plugin-forge`, alerte pour un plugin généré
- fichiers : `scripts/lib/triggers.sh`, `scripts/lib/cost.sh`, `tests/integration/test_triggers.sh`, `tests/integration/test_cost.sh`, `tests/run-all.sh`
- test : `tests/integration/test_triggers.sh` et `tests/integration/test_cost.sh`, rouges d'abord
- vérification : `bash tests/run-all.sh`
- commit : `feat: contrôle des déclencheurs et mesure du coût`
- statut : fait

### 10. Créer de bout en bout, reprendre après une coupure

- but : critères a et d — un plugin d'essai créé en mode hypothèses dans un dossier temporaire, sans commit ni push, vert en strict et sur sa propre suite ; après une coupure simulée, la reprise part de `ETAT.md`, donne l'étape suivante et ne redemande aucune ligne consignée
- fichiers : `scripts/lib/memory.sh`, `scripts/lib/scaffold.sh`, `tests/integration/test_create.sh`, `tests/integration/test_resume.sh`
- test : `tests/integration/test_create.sh` et `tests/integration/test_resume.sh`, rouges d'abord
- vérification : `bash tests/run-all.sh`
- commit : `feat: création en mode hypothèses et reprise depuis ETAT.md`
- statut : fait

### 11. Modifier : audit, import de mémoire, mise au modèle

- but : critères b et c — `AUDIT.md` (état trouvé, écarts, mémoire à importer, origine) ; import sans perte d'une mémoire au format de plugin-plugin (`docs/FICHE.md`, `PROGRESS.md`, `.plugin-plugin/`) ; mise au modèle d'un plugin tiers en commits séparés et premiers, licence et attribution d'origine conservées
- fichiers : `scripts/lib/audit.sh`, `scripts/lib/import.sh`, `scripts/lib/conform.sh`, `tests/helpers/foreign.sh`, `tests/integration/test_change.sh`, `tests/integration/test_import.sh`
- test : `tests/integration/test_change.sh` (faux plugin tiers non conforme : commits `chore(modele)` avant le commit fonctionnel, zéro écart ensuite) et `tests/integration/test_import.sh` (chaque octet d'origine retrouvé), rouges d'abord
- vérification : `bash tests/run-all.sh`
- commit : `feat: audit, import de mémoire et mise au modèle`
- statut : fait

### 12. Préparer une publication

- but : répétition d'une publication (arbre propre, suite et validation vertes, zéro écart), numéro de version selon les commits, CHANGELOG, README, entrée de la marketplace `soon` ; tout part en branches et PR, et le bilan donne à Soon les commandes exactes d'étiquette et de fusion
- fichiers : `scripts/lib/release.sh`, `hooks/scripts/guard.sh`, `tests/integration/test_release.sh`, `tests/hooks/test_guard.sh`
- test : `tests/integration/test_release.sh` sur un plugin d'essai et une fausse marketplace `soon`, rouge d'abord ; cas « marketplace hors publication » de la garde
- vérification : `bash tests/run-all.sh`
- commit : `feat: préparation d'une publication par PR`
- statut : fait

### 13. Skills

- but : `new` (créer, reprendre), `change` (modifier, reprendre), `check` (lecture seule), `release` et `reaudit` (sur demande, `disable-model-invocation`) ; règles clés en tête de chacun ; discipline des questions écrite une fois ; déclencheurs et cas d'évaluation écrits, non lancés
- fichiers : `skills/new/SKILL.md`, `skills/change/SKILL.md`, `skills/check/SKILL.md`, `skills/release/SKILL.md`, `skills/reaudit/SKILL.md`, `docs/QUESTIONS.md`, `docs/PARCOURS.md`, `tests/triggers/`, `evals/`, `tests/static/test_skills.sh`
- test : `tests/static/test_skills.sh` (en-têtes, règles clés en tête, chemins cités existants, déclencheurs), rouge tant que les skills manquent
- vérification : `bash tests/run-all.sh`
- commit : `feat: skills new, change, check, release et reaudit`
- statut : fait

### 14. Documentation et contrôles finaux

- but : README (succession de plugin-plugin, installation, usage, sécurité, dépannage), CHANGELOG ; `check` sans écart sur `plugin-forge` lui-même ; suite verte, validation stricte verte, coût sous 1 000 tokens ; la suite ne lit aucun plugin réel
- fichiers : `README.md`, `CHANGELOG.md`, `tests/static/test_independence.sh`, `tests/integration/test_self.sh`
- test : `tests/integration/test_self.sh` (zéro écart sur soi) et `tests/static/test_independence.sh`, rouges d'abord
- vérification : `bash tests/run-all.sh`
- commit : `docs: README, CHANGELOG et contrôles finaux`
- statut : à faire

### 15. Livraison

- but : pousser la branche et ouvrir la PR vers `main`, corps repris du plan et du bilan
- fichiers : aucun
- test : aucun ; la suite verte de l'étape 14 fait foi
- vérification : `git status --short` vide, puis `gh api repos/soonlysoul/plugin-claude/pulls` montre la PR
- commit : aucun
- statut : à faire

## Hypothèses et risques

- hypothèse : évals payantes de `plugin-forge` non lancées ; les cas sont écrits et contrôlés sans coût
- hypothèse : Soon renommera le dépôt en `soonlysoul/plugin-forge` ; `homepage` et `repository` portent déjà ce nom, et la ligne d'installation du README aussi
- hypothèse : version de départ 0.1.0 ; `engines` exige Claude Code 2.1.326 ou plus
- hypothèse : coreutils, sed, awk et grep sont présents avec bash, comme pour plugin-plugin ; toute autre commande serait signalée
- hypothèse : la forme de la réponse d'`AskUserQuestion` reçue en `PostToolUse` (`tool_response.answers`, notes dans `annotations`) vient de la sonde de plugin-plugin (2.1.316) ; la doc du jour ne la décrit pas et aucune session interactive n'est possible ici ; à vérifier par Soon au premier accord, secours documenté (Soon colle lui-même la ligne que donne `forge.sh accord-line`)
- risque : la garde arrête un geste tapé par erreur, pas un contournement délibéré (un script qui pousse) ; dit dans le README
- risque : la mesure de latence dépend de la charge de la machine ; médiane de plusieurs passages
- risque : cette session cloud ne charge pas les hooks de `plugin-forge` ; la méthode y est appliquée à la main, et l'accord est recopié par Claude dans ce fichier

## Gestes sortants

- push de la branche `ccr-1d15b1e4-uabpsb` vers `soonlysoul/plugin-claude`
- ouverture d'une PR de cette branche vers `main`
- aucun autre : ni fusion, ni étiquette, ni release, ni création ou renommage de dépôt, ni changement de la marketplace `soon`

## Écarts après l'accord

- 2026-12-07 : étapes 4 (base de faits) et 6 (garde) confiées à deux sous-agents en mode hypothèses, chacun dans une copie de travail hors du dépôt ; Claude relit, intègre et commite
- 2026-12-07 : étape 8 : l'ajout des composants (forge.sh add, dix-sept sortes) confié à un troisième sous-agent dans une copie de travail ; la charpente (scaffold) est écrite par Claude
- 2026-12-07 : ordre : pendant que les sous-agents tiennent les étapes 4, 6 et 8, Claude avance les parties indépendantes des étapes 5 (check), 7 (hook d'accord) et 9 ; les commits suivent l'ordre où les étapes se terminent
- 2026-12-07 : étape 8 : le sous-agent des composants a été coupé par la limite d'usage, sa suite à 188 cas verts ; Claude a relu son travail, appliqué la décision sur bin/ (add bin refuse, check relève un bin/ existant) et l'a intégré
- 2026-12-07 : étape 13 : la garde refuse aussi un commit sans accord aux phases bilan et terminé (pas seulement travail) : en mode hypothèses, arriver au bilan ne lève pas la règle ; test vu rouge puis vert dans tests/hooks/test_guard.sh
- 2026-12-07 : étape 13 : les cas d'évaluation de check et de change portent un case.yaml et un fixture.sh (plugin d'essai posé par --scaffold) ; la suite lance ces fixtures sans coût, jamais les cas
