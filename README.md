# plugin-forge

Plugin Claude Code qui crée de nouveaux plugins Claude Code et modifie des plugins existants, du cadrage à la pull request : inventaire sans question, interview courte, plan, un seul accord, travail autonome testé, bilan.

Il succède à `plugin-plugin`. Son remplacement dans la marketplace `soon` reste une décision de Soon, prise au moment de la publication : `/plugin-forge:release` pose la question et ne suppose rien.

Le dépôt s'appelle encore `soonlysoul/plugin-claude` ; le plugin s'appelle `plugin-forge`, parce que la validation stricte refuse un nom qui se lit comme celui d'un plugin d'Anthropic. Le manifeste désigne déjà `soonlysoul/plugin-forge` ; le renommage reste à Soon :

```
gh repo rename plugin-forge --repo soonlysoul/plugin-claude
```

## Installation

Une fois le plugin publié dans la marketplace `soon` :

```
/plugin marketplace add soonlysoul/claude-plugins
/plugin install plugin-forge@soon
```

Avant sa publication, depuis son propre dépôt, qui porte une marketplace locale (tant que le dépôt n'est pas renommé, `soonlysoul/plugin-claude` à la place de `soonlysoul/plugin-forge`) :

```
/plugin marketplace add soonlysoul/plugin-forge
/plugin install plugin-forge@plugin-forge
```

Pour un essai sans installation : `claude --plugin-dir <clone du dépôt>`. Claude Code 2.1.326 ou plus récent est requis.

`plugin-plugin` et `plugin-forge` répondent aux mêmes demandes : désinstaller le premier quand le second est installé (`/plugin uninstall plugin-plugin@soon`).

## Usage

| Skill | Ce qu'il fait | Il se lance sur |
| --- | --- | --- |
| `/plugin-forge:new` | Crée un plugin neuf dans son propre dépôt, ou reprend cette création. | « crée un plugin », « je veux un plugin », « nouveau plugin », « reprends la création du plugin » |
| `/plugin-forge:change` | Modifie un plugin existant — de Soon, d'un tiers, de forme ancienne : audit, mise au modèle, puis le changement ; ou reprend ce travail. | « modifie le plugin », « ajoute un skill au plugin », « mets ce plugin au modèle », « reprends la modification du plugin » |
| `/plugin-forge:check` | Liste, en lecture seule, les écarts d'un plugin au modèle. | « vérifie le plugin », « ce plugin suit-il le modèle », « quels écarts au modèle » |
| `/plugin-forge:release` | Prépare une publication dans des pull requests : version, CHANGELOG, README, entrée de la marketplace `soon`. | sur demande seulement |
| `/plugin-forge:reaudit` | Revérifie les faits de plateforme du modèle après une mise à jour de Claude Code. | sur demande seulement |

### Le parcours de `new` et de `change`

1. **Inventaire, sans question** : le dossier visé et son état git, la mémoire déjà là, les leçons, les plugins installés, les noms pris dans `soon`. Pour un plugin existant, un audit est écrit (`docs/memoire/AUDIT.md`) et une mémoire d'un autre format — celle de `plugin-plugin` : `docs/FICHE.md`, `PROGRESS.md`, `.plugin-plugin/` — est reprise sans rien perdre.
2. **Interview** : une question par appel, 5 à 10 au total, seulement celles dont la réponse change le résultat. Chaque réponse est consignée dès qu'elle tombe. « ça suffit, génère » arrête l'interview : les lignes restantes prennent leur valeur recommandée, marquée `[hypothèse]`.
3. **Cadrage, puis plan** : chaque étape porte son but, ses fichiers, le test qui la prouve — vu rouge d'abord —, sa vérification et son message de commit ; le plan liste aussi les hypothèses, les risques et les gestes sortants.
4. **Un seul accord** : « Approuver le plan ? », options « Non » puis « Oui ». Seul un « Oui » sans note vaut accord ; il est inscrit, daté, dans `PLAN.md`.
5. **Travail autonome**, sans question jusqu'au bilan : la charpente ou la mise au modèle d'abord, puis chaque étape rouge, vert, un commit. La mise au modèle d'un plugin existant passe en premier, dans des commits `chore(modele): …` séparés. Un blocage est consigné, l'étape indépendante suivante est prise ; un test n'est jamais contourné. Le travail finit par une branche poussée et une pull request dont le corps reprend le plan et le bilan.
6. **Bilan**, en français, établi depuis le disque : commits et pull request, sorties rouges puis vertes, hypothèses à confirmer, blocages, prochaine étape, leçons ajoutées.

Sans personne pour répondre (sous-agent, `claude -p`), les valeurs recommandées sont prises comme hypothèses, le plugin est généré, et rien n'est commité ni poussé.

### La mémoire

Chaque plugin géré porte sa mémoire dans `docs/memoire/`, versionnée avec lui : `ETAT.md` (le point de reprise, lu en premier, 40 lignes au plus), `CADRAGE.md` (chaque ligne avec sa source et sa date), `PLAN.md` (étapes, statuts, accord, écarts), `DECISIONS.md`, `JOURNAL.md` (une ligne par fait, compacté au-delà de 300 lignes) et, pour un plugin modifié, `AUDIT.md`. Après une coupure ou une compaction, le disque fait foi : une réponse déjà consignée n'est jamais redemandée.

Les leçons communes à tous les plugins — faits de plateforme vérifiés, pièges, préférences stables de Soon — vivent hors du dépôt et du cache du plugin, dans `~/.local/share/plugin-forge/LECONS.md` (ou sous `$XDG_DATA_HOME`). Elles sont lues à l'inventaire et complétées au bilan. Une leçon qui contredit le modèle est proposée au bilan comme évolution de plugin-forge ; elle n'est jamais appliquée directement.

### Le modèle et l'outil

`docs/MODELE.md` décrit les conventions d'un plugin de Soon, chaque règle avec sa raison et sa source : la documentation officielle datée, ou une sonde de la base de faits `scripts/facts/facts.json`, que `/plugin-forge:reaudit` rejoue. Les skills s'appuient sur un outil déterministe, testé sans session : `bash scripts/forge.sh help` liste ses commandes — entre autres `forge.sh check <dossier>` (les écarts au modèle), `forge.sh resume <dossier>` (où reprendre), `forge.sh kinds` (les sortes de composants que la plateforme accepte, et leur coût).

Les évaluations payantes ne sont jamais lancées par le plugin. Les cas sous `evals/` sont écrits et contrôlés sans coût ; les lancer est une décision de Soon, sous un plafond : `claude plugin eval . --scaffold --max-cost-usd <plafond>` — trois cas, trois exécutions chacun, deux bras, plus les appels du juge.

## Dépendances

bash, git, jq et gh, avec les outils qui accompagnent bash (coreutils, sed, awk, grep). La validation stricte et la mesure du coût en contexte appellent `claude`. Rien n'est installé par le plugin : un outil manquant est signalé à l'inventaire.

## Sécurité

Deux hooks, tous deux des scripts bash locaux, sans réseau.

**La garde** (`hooks/scripts/guard.sh`, `PreToolUse`) agit dans un dépôt géré — un dossier qui contient `docs/memoire/` — et dans une copie de la marketplace `soon`. Ailleurs elle reste inerte, en quelques millisecondes. Elle refuse, avec sa raison :

- fusionner une pull request ; pousser sur `main` ; pousser en force ou supprimer une référence ; réécrire un historique publié ;
- poser une étiquette, créer une release ; supprimer un dépôt ;
- modifier la marketplace `soon` hors d'une publication ouverte par `/plugin-forge:release` ;
- tout geste sortant — push, pull request, création de dépôt — et tout commit une fois le travail commencé, tant que `PLAN.md` ne porte pas l'accord de Soon pour le cadrage actuel ;
- une question dont Claude aurait rempli la réponse, et toute écriture de la ligne d'accord par Claude.

Dans son contexte elle échoue fermée : sans jq ou devant une entrée illisible, elle bloque.

**Le hook d'accord** (`hooks/scripts/accord.sh`, `PostToolUse` sur `AskUserQuestion`) inscrit dans `PLAN.md` le « Oui » de Soon à « Approuver le plan ? », avec sa date et l'empreinte du cadrage : un cadrage qui change ensuite rend l'accord périmé. Il échoue ouvert : sans la ligne, la garde continue de tout refuser.

**Limites.** La garde arrête un geste tapé par erreur, pas un contournement délibéré : elle ne suit ni un script qui pousse, ni un alias, ni un texte passé à un shell par un heredoc ; elle ne développe pas les variables ; tout dossier qui contient `docs/memoire/` compte comme géré. Les règles de protection de branche de GitHub restent la vraie barrière.

**Données.** La mémoire reste dans le dépôt du plugin, les leçons sur le poste. Aucun secret ni identifiant n'y est écrit ; `forge.sh memory-check <dossier>` signale une adresse ou un secret qui s'y trouverait.

## Dépannage

- **« plugin-forge (garde) : refusé — … »** : le message dit la règle. Un geste qui reste à Soon (fusion, étiquette) se fait hors de Claude ; un geste sortant attend l'accord.
- **Soon a répondu « Oui » et la ligne d'accord manque** : `bash scripts/forge.sh accord-line <dossier>` affiche la ligne ; Soon la colle lui-même sous `## Accord` de `docs/memoire/PLAN.md`. Claude ne peut pas l'écrire.
- **L'accord est dit périmé** : le cadrage a changé depuis le « Oui » ; le plan est présenté de nouveau.
- **Une étape ne passe pas à « fait »** : le journal doit porter son test vu rouge, puis vert (`forge.sh run <dossier> <étape> -- <commande>`).
- **Reprendre après une coupure** : relancer le skill ; il lit `forge.sh resume <dossier>` et repart de là.
- **Après une mise à jour de Claude Code** : `/plugin-forge:reaudit`.
- **Vérifier le plugin lui-même** : `bash tests/run-all.sh` lance sa suite, qui fabrique ses propres plugins d'essai et ne lit aucun plugin du poste ; `claude plugin validate . --strict` valide ses manifestes ; `bash scripts/forge.sh check .` liste ses écarts au modèle ; `bash scripts/forge.sh cost .` mesure son coût en contexte permanent, qui reste sous 1 000 tokens.

## Licence

MIT.
