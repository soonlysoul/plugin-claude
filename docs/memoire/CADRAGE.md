# Cadrage — plugin-claude

Tiré du prompt de mission de Soon du 2026-12-07, qui tient lieu de cadrage initial. Chaque ligne porte sa source — `[dit]` Soon l'a dit, `[proposé]` Claude l'a proposé, `[hypothèse]` valeur prise sans Soon, à confirmer — et sa date. `à demander` : question encore ouverte.

## Besoin

- besoin : un plugin Claude Code qui crée de nouveaux plugins Claude Code et modifie des plugins existants, du cadrage à la pull request — [dit] 2026-12-07
- succession : succède à `plugin-plugin` dans la marketplace `soon` ; le remplacement dans la marketplace reste une décision de Soon, prise à la publication — [dit] 2026-12-07
- méthode : inventaire sans question, interview, cadrage, plan, un seul accord, puis travail autonome jusqu'à la PR, puis bilan — [dit] 2026-12-07
- mémoire : en fichiers Markdown, bornée et compactée, sous `docs/memoire/` de chaque plugin, plus des leçons transverses `LECONS.md` — [dit] 2026-12-07

## Utilisateurs

- utilisateur : Soon, seul, sur un poste NixOS sans installation manuelle ; aussi en session cloud — [dit] 2026-12-07
- sans interlocuteur : un sous-agent ou `claude -p` sans `AskUserQuestion` prend les valeurs recommandées comme hypothèses, génère, ne commite et ne pousse rien — [dit] 2026-12-07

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

## Hors-périmètre

- gestes interdits : fusionner, pousser sur `main`, pousser en force, réécrire un historique publié, poser une étiquette ou créer une release, supprimer un dépôt, modifier la marketplace `soon` hors du mode publier — [dit] 2026-12-07
- installation : aucune dépendance installée par le plugin ; toute dépendance hors bash, git, jq et gh est signalée — [dit] 2026-12-07
- secrets : aucun secret ni identifiant dans la mémoire — [dit] 2026-12-07
- leçon contre le modèle : proposée au bilan comme évolution de `plugin-claude`, jamais appliquée directement — [dit] 2026-12-07
- plugin-plugin : lu seulement, jamais modifié ; son retrait de la marketplace n'est pas fait ici — [dit] 2026-12-07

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

## Composants

- couverture : tous les composants que la plateforme accepte au moment du travail, listés depuis la documentation du jour ; un composant coûteux ou difficile à tester reste possible, l'interview en annonce le coût — [dit] 2026-12-07
- skills : `new`, `change`, `check`, `release`, `reaudit`, les règles clés en tête de chacun — [proposé] 2026-12-07
- garde : un hook `PreToolUse` testé, qui refuse les gestes interdits dans un dépôt géré (qui contient `docs/memoire/`) et dans une copie de la marketplace `soon` ; inerte ailleurs, en moins de 10 ms — [dit] 2026-12-07
- accord allégé : un hook `PostToolUse` sur `AskUserQuestion` inscrit lui-même l'accord dans `PLAN.md` ; il remplace `consent-capture`, les annonces et `approvals.log` de plugin-plugin — [proposé] 2026-12-07
- outil : un script déterministe appelé par les skills, testé sans session — [proposé] 2026-12-07
- base de faits : datée, avec sondes, revérifiée par `reaudit` — [dit] 2026-12-07
- vérifications : test de chaque hook et script sur entrées simulées, validation stricte de chaque cible, contrôle statique et gratuit des déclencheurs de chaque skill, mesure du coût en contexte (échec au-delà de 1 000 tokens pour `plugin-claude`, alerte pour un plugin généré), test statique de la forme de chaque fichier de mémoire — [dit] 2026-12-07
- évals payantes de plugin-claude : « Non », valeur par défaut ; cas d'évaluation écrits et contrôlés sans coût, non lancés — [hypothèse] 2026-12-07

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
