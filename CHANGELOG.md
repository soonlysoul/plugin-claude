# Journal des versions

Format inspiré de [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) ; versionnage [SemVer](https://semver.org/lang/fr/) : correctif pour une consigne corrigée, mineure pour un composant ajouté, majeure pour un changement qui casse l'existant.

## [0.1.0] — non publiée

### Ajouté

- Charpente du plugin : manifestes, licence, harnais de tests (`tests/run-all.sh`).
- Cinq skills, les règles clés en tête de chacun : `new` (créer un plugin, reprendre), `change` (modifier un plugin existant, reprendre), `check` (écarts au modèle, en lecture seule), `release` et `reaudit` (sur demande seulement).
- Parcours commun à `new` et à `change` : inventaire sans question, interview d'une question par appel, cadrage, plan, un seul accord, travail autonome — chaque étape rouge, vert, un commit —, bilan depuis le disque (`docs/PARCOURS.md`, `docs/QUESTIONS.md`).
- Mémoire par plugin sous `docs/memoire/` (`ETAT.md`, `CADRAGE.md`, `PLAN.md`, `DECISIONS.md`, `JOURNAL.md`, `AUDIT.md`), de forme fixe et contrôlée, bornée et compactée ; leçons transverses dans `LECONS.md`, hors du dépôt et du cache du plugin.
- Une garde `PreToolUse` : dans un dépôt géré et dans une copie de la marketplace `soon`, refuse la fusion, le push sur `main`, le push en force, l'historique réécrit, l'étiquette, la release, le dépôt supprimé, la marketplace modifiée hors publication, et tout geste sortant ou commit de travail sans l'accord de Soon ; inerte ailleurs.
- Un hook d'accord `PostToolUse` : inscrit dans `PLAN.md` le « Oui » de Soon à « Approuver le plan ? », daté, lié à l'empreinte du cadrage.
- Modèle `docs/MODELE.md` (règles M1 à M23, chacune avec sa raison et sa source) et base de faits de plateforme datée, avec ses sondes, rejouées par `reaudit`.
- Outil déterministe `scripts/forge.sh`, appelé par les skills et testé sans session : mémoire, écarts au modèle (`check`), charpente (`scaffold`), ajout d'un composant de chaque sorte que la plateforme accepte, son test d'abord (`add`), contrôle gratuit des déclencheurs (`triggers`), coût en contexte (`cost`).
- Modification d'un plugin existant : audit (`audit`), mise au modèle en commits `chore(modele)` séparés et premiers (`conform`), licence et attribution d'un tiers conservées.
- Reprise de la mémoire de plugin-plugin (`docs/FICHE.md`, `PROGRESS.md`, `.plugin-plugin/`) sans rien perdre (`import-memory`) : plugin-forge succède à plugin-plugin.
- Préparation d'une publication par pull requests : version, CHANGELOG, entrée de la marketplace `soon` ; les fusions et l'étiquette restent à Soon, leurs commandes sont données au bilan.
- Suite de tests qui fabrique ses propres plugins d'essai et ne lit aucun plugin du poste ; cas d'évaluation écrits et contrôlés sans coût, jamais lancés.
