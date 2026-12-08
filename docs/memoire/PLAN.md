# Plan — plugin-forge

## Accord

- accord : « Oui » — 2026-12-07T14:31:20Z — cadrage fb73ec10f4f28e82a665eb41209464b438d1b319
- question : « Approuver le plan ? » ; réponse de Soon, « Oui », recopiée mot pour mot, sans note ; ligne recopiée par Claude depuis `forge.sh accord-line`, le hook d'accord de plugin-forge n'étant pas chargé dans cette session

## Étapes

### 1. Sondes de session et faits de plateforme du contexte

- but : la base de faits porte les faits vérifiés ce jour sur `SessionStart` (sources, entrée, sortie), les hooks de compaction, l'absence de mesure du remplissage, `claude -p` et ses options, les sous-agents ; trois sortes de sondes gratuites de plus — `init-only`, `print-offline`, `help` — que `reaudit` relance ; un fait sans sonde gratuite reste « à vérifier », avec son secours
- fichiers : `scripts/facts/facts.json`, `scripts/facts/probes/`, `scripts/lib/facts.sh`, `tests/static/test_facts.sh`, `tests/integration/test_reaudit.sh`
- test : `tests/static/test_facts.sh` et `tests/integration/test_reaudit.sh`, rouges tant que les trois sortes de sondes et les faits du contexte manquent ; une sonde de session faussée est relevée ; aucune sonde ne peut dépenser (adresse locale fermée, clé factice, HOME isolé)
- vérification : `bash scripts/forge.sh reaudit` puis `bash tests/run-all.sh`
- commit : `feat(facts): sondes de session et faits de plateforme du contexte`
- statut : fait

### 2. Hook de reprise au démarrage de session et avant compaction

- but : critère a — dans un dépôt géré, toute session neuve (démarrage, reprise, `/clear`, compaction, fork) reçoit le point de reprise lu sur le disque, borné, sans rien écrire ; avant une compaction, la consigne de ce que le résumé doit garder ; hors d'un dépôt géré et en phase terminé : silence, sortie 0, moins de 10 ms ; fail-open
- fichiers : `hooks/hooks.json`, `hooks/scripts/resume.sh`, `tests/hooks/test_resume.sh`
- test : `tests/hooks/test_resume.sh` sur entrées simulées, rouge tant que le script manque : chaque source dans un dépôt géré, `PreCompact`, hors dépôt géré (silence, médiane sous 10 ms), phase terminé, entrée malformée
- vérification : `bash tests/run-all.sh` (les tests de hooks passent seuls d'abord : latence de la garde inchangée) et `claude plugin validate . --strict`
- commit : `feat(hooks): point de reprise injecté au démarrage de session et avant compaction`
- statut : fait

### 3. Bascule à la frontière d'étape

- but : critères b et c — `forge.sh handoff` décide sur le disque : étape en cours, il refuse (pas avant le seuil) ; étape finie, il donne la consigne complète de l'étape suivante pour un contexte neuf et la journalise ; plan fini, il renvoie au bilan ; `step done` annonce la frontière ; un contexte neuf qui ne reçoit que cette consigne et la sortie du hook reprend sans question répétée ni fait perdu
- fichiers : `scripts/lib/handoff.sh`, `scripts/forge.sh`, `scripts/lib/memory.sh`, `tests/integration/test_handoff.sh`
- test : `tests/integration/test_handoff.sh`, rouge tant que la commande manque : refus au milieu d'une étape, consigne à la frontière, bascule simulée entre deux processus sans environnement commun
- vérification : `bash tests/run-all.sh`
- commit : `feat: bascule vers un contexte neuf à la frontière d'étape (handoff)`
- statut : fait

### 4. Chaîne de sessions claude -p

- but : `forge.sh relay` enchaîne une session `claude -p` neuve par étape, après l'accord ; refusée sans accord valide, sans la ligne « relais payant » du cadrage ou sans plafond `--budget` ; annonce le coût maximal avant de lancer ; deux sessions sans finir l'étape la bloquent et arrêtent la chaîne ; les options de permission viennent de Soon, passées telles quelles
- fichiers : `scripts/lib/relay.sh`, `scripts/forge.sh`, `tests/helpers/fake-claude.sh`, `tests/integration/test_relay.sh`
- test : `tests/integration/test_relay.sh` avec un faux `claude` dans le PATH, rouge tant que la commande manque : refus sans accord, sans ligne, sans plafond ; une session par étape ; pas de session suivante avant la frontière ; blocage après deux sessions sans avancer ; aucune vraie session lancée
- vérification : `bash tests/run-all.sh`
- commit : `feat: relais de sessions claude -p, une étape par session (relay)`
- statut : fait

### 5. Règles des skills : gestes sous accord valide, un contexte par étape

- but : les skills `new` et `change`, `docs/PARCOURS.md` et `docs/QUESTIONS.md` prennent la règle de la garde — sous accord valide sur le disque, une session sans `AskUserQuestion` commite, pousse la branche et ouvre la PR que le plan liste ; sans accord valide, mode hypothèses inchangé — et la règle de bascule : un contexte ne fait qu'une étape, la session principale confie chaque étape à un sous-agent neuf, relit, lance la suite et commite
- fichiers : `skills/new/SKILL.md`, `skills/change/SKILL.md`, `docs/PARCOURS.md`, `docs/QUESTIONS.md`, `tests/static/test_parcours.sh`
- test : `tests/static/test_parcours.sh`, rouge tant que les deux règles manquent ou que l'ancienne (« ne commite rien », sans condition) reste
- vérification : `bash tests/run-all.sh` et `bash scripts/forge.sh cost . --alert`
- commit : `feat(skills): gestes sous accord valide sans interlocuteur, un contexte par étape`
- statut : fait

### 6. Mémoire à l'usage d'un plugin généré

- but : critère e — `forge.sh add <dir> usage-memory <nom>` pose l'état que le plugin tient pour ses utilisateurs : un script qui le lit et l'écrit, portée utilisateur (`${XDG_DATA_HOME:-~/.local/share}/<plugin>/`) ou projet (`.claude/<plugin>/` du projet), borné en lignes, avec le test de sa forme ; le test est écrit et vu rouge d'abord
- fichiers : `scripts/lib/components.sh`, `scripts/lib/usage.sh`, `scripts/lib/scaffold.sh`, `tests/usage-form.sh`, `tests/integration/test_usage_memory.sh`
- test : `tests/integration/test_usage_memory.sh`, rouge tant que la sorte manque : un plugin d'essai reçoit l'état, la borne tient au-delà de la limite, les deux portées, le test de forme refuse un état faussé, la suite du plugin d'essai est verte
- vérification : `bash tests/run-all.sh`
- commit : `feat: mémoire à l'usage d'un plugin généré (usage-memory)`
- statut : fait

### 7. Reprise et bascule dans un plugin généré

- but : critère d — `forge.sh add <dir> resume <nom> --skill <skill>` pose le hook `SessionStart` qui réinjecte l'état à l'usage (inerte sans état, borné, fail-open), son test sur entrées simulées et la règle de bascule dans le skill nommé ; refusé sans mémoire à l'usage ; un plugin d'essai créé de bout en bout avec ces mécanismes passe la validation stricte et sa propre suite ; un plugin à geste unique n'en porte aucun
- fichiers : `scripts/lib/components.sh`, `scripts/lib/usage.sh`, `tests/integration/test_context_plugin.sh`, `tests/static/test_independence.sh`
- test : `tests/integration/test_context_plugin.sh`, rouge tant que la sorte manque : hook et test posés, silence sans état, état réinjecté, règle dans le skill, validation stricte et suite du plugin d'essai ; relancé depuis le poste piégé
- vérification : `bash tests/run-all.sh`
- commit : `feat: hook de reprise et règle de bascule d'un plugin généré (resume)`
- statut : fait

### 8. Modèle, interview et contrôle des écarts

- but : `docs/MODELE.md` dit où vit la mémoire à l'usage, comment elle est bornée et testée, et ce que tient un hook de reprise — règles nouvelles avec contrôle, raison et source ; `check` relève leurs écarts ; l'interview propose ces mécanismes quand le besoin montre un travail long ou un état à tenir (ligne « mémoire à l'usage » du cadrage, valeur recommandée « aucune ») ; « relais payant » n'est demandé que si Soon veut la chaîne ; `forge.sh kinds` liste les deux sortes
- fichiers : `docs/MODELE.md`, `docs/QUESTIONS.md`, `scripts/lib/check.sh`, `scripts/lib/memory.sh`, `scripts/lib/components.sh`, `tests/components-form.sh`, `tests/static/test_model.sh`, `tests/integration/test_check.sh`, `tests/integration/test_memory.sh`
- test : `tests/static/test_model.sh`, `tests/integration/test_check.sh` et `tests/integration/test_memory.sh`, rouges d'abord : règle sans contrôle, raison ou source ; plugin d'essai faussé (état sans borne, sans test de forme, hook de reprise sans test) ; ligne du cadrage absente
- vérification : `bash tests/run-all.sh`
- commit : `feat(modele): règles de la mémoire à l'usage et de la reprise, interview et contrôle`
- statut : fait

### 9. Documentation et vérifications finales

- but : README et CHANGELOG disent la gestion du contexte : le hook de reprise, `handoff`, `relay` et son coût, les deux sortes de composants, ce que la plateforme rend impossible ; critère f — suite verte, validation stricte verte, `check` sans écart, coût sous 1 000 tokens, latence de la garde inchangée
- fichiers : `README.md`, `CHANGELOG.md`, `tests/integration/test_self.sh`
- test : `tests/integration/test_self.sh`, rouge tant que le README ne dit pas ces commandes et ces limites
- vérification : `bash tests/run-all.sh`, `claude plugin validate . --strict`, `bash scripts/forge.sh check .`, `bash scripts/forge.sh triggers .`, `bash scripts/forge.sh cost . --alert`, `bash scripts/forge.sh memory-check .`
- commit : `docs: gestion du contexte et bascule dans le README et le CHANGELOG`
- statut : fait

### 10. Livraison

- but : la branche poussée et une PR ouverte sur `soonlysoul/plugin-claude`, dont le corps reprend le plan et le bilan ; rien n'est fusionné
- fichiers : `docs/memoire/` (état au bilan)
- test : aucun — gestes sortants ; preuve : la PR existe et porte le dernier commit de la branche
- vérification : `gh api repos/soonlysoul/plugin-claude/pulls/<n>` : `head.sha` égal à `git rev-parse HEAD`
- commit : `docs(memoire): état au bilan`
- statut : fait

## Hypothèses et risques

- hypothèse : évals payantes de plugin-claude : « Non », inchangée — les cas restent écrits et contrôlés sans coût, jamais lancés
- hypothèse : sources `clear` et `compact` de `SessionStart`, entrées de `PreCompact` et `PostCompact` : documentation du jour seule, aucune sonde gratuite ne les déclenche — ces faits entrent « à vérifier » ; secours : le hook traite toute source de la même façon et ne dépend d'aucun champ propre à la compaction
- hypothèse : que le modèle lise bien le point de reprise injecté ne se prouve que par une vraie session, payante : non lancée ; la suite prouve ce que le hook imprime, la sonde `init-only` prouve que la plateforme l'exécute
- hypothèse : `forge.sh relay` n'est jamais lancée en vrai ici : testée avec un faux `claude` ; son premier essai réel est une dépense, qui reste à Soon (« Non » par défaut)
- hypothèse : le hook d'accord n'est pas chargé dans cette session : après le « Oui » sans note de Soon, Claude recopie telle quelle la ligne que donne `forge.sh accord-line`, et le note sous `## Accord`, comme au plan précédent
- hypothèse : version : reste 0.1.0, non publiée ; le CHANGELOG est complété sous cette entrée
- risque : aucune mesure garantie du remplissage du contexte (aucun hook ni variable ne la donne ; le format du transcript est interne) : le seuil est la frontière d'étape, lue sur le disque
- risque : ni Claude, ni un hook, ni un skill ne lance `/clear` ou `/compact` : dans une session interactive, le contexte neuf est celui d'un sous-agent par étape ; une session vraiment neuve ne vient que de `relay` ou de Soon
- risque : l'outil ne distingue pas un sous-agent de sa session (même identifiant de session, pas d'identifiant d'agent hors des hooks) : la règle « un contexte, une étape » tient par la consigne des skills et par la construction de `relay`, pas par un refus
- risque : une session `claude -p` démarre en mode Manuel : sans options de permission passées par Soon, une session du relais ne peut rien écrire ; `relay` s'arrête après deux sessions sans avancer, sous le plafond annoncé
- risque : portée projet de la mémoire à l'usage : `.claude/<plugin>/` est écrit par le script du plugin dans le projet de l'utilisateur ; l'ignorer ou le versionner reste le choix du projet, le README du plugin généré le dit
- risque : coût permanent : 606 tokens sur 1 000, `change` déjà à la limite d'alerte de 150 ; les règles nouvelles vont dans le corps des skills et dans `docs/`, pas dans les descriptions
- risque : les sondes de session allongent la suite de quelques secondes ; elles ne joignent aucun service (adresse locale fermée)
- risque : la plateforme de cette session peut refuser le push d'une autre branche que `ccr-1d15b1e4-uabpsb` : le repli est listé dans les gestes sortants
- hypothèse : étape 1 : « to-verify » couvre aussi un fait que la documentation du jour dit mais qu'aucune sonde gratuite ne prouve ; son énoncé porte alors « Fallback: … » et facts check le refuse sans ce secours. La définition de « à vérifier » et la phrase sur les sondes en tête de docs/MODELE.md, non touchées ici, sont à élargir à l'étape des règles du modèle
- hypothèse : étape 1 : les faits de sortie de SessionStart (contexte ajouté, plafond de 10 000 caractères, initialUserMessage) sont prouvés hors ligne par le transcript de la session de sonde, dont la documentation dit le format interne et changeant ; un changement de format se lira comme un ÉCART au ré-audit, jamais comme un « ok » à tort
- hypothèse : étape 2 : le hook de reprise borne sa sortie à 4 000 octets et 60 lignes (600 octets par ligne du point de reprise), coupée entre deux caractères ; il lit une entrée sans événement comme un démarrage de session ; quand forge.sh ne peut pas tourner, le contenu d'ETAT.md tient lieu de point de reprise ; un dépôt est géré dès que docs/memoire/ETAT.md existe
- hypothèse : étape 3 : la consigne de forge.sh handoff tient en 60 lignes par construction, et en 12 000 octets tant que les chemins du plugin et de plugin-forge restent sous 180 octets : chaque valeur lue sur le disque est coupée entre deux caractères (champ d'étape 600 octets ; hypothèse, fait ou liste 300), elle porte les 8 dernières hypothèses du plan et les 5 derniers faits du journal, sans les lignes « bascule » ; une frontière se journalise une fois par étape et par plan, code « - » comme plan-new ; handoff ne dépend pas de la phase et refuse un plan sans étape ; step block n'annonce pas la frontière — l'outil ne sait pas si l'étape suivante dépend de l'étape bloquée — alors que resume la dit en phase travail
- hypothèse : étape 4 : relay refuse aussi, après « -- », --output-format (il la pose lui-même, sans elle le coût ne se lit plus), --safe-mode (elle coupe les hooks, comme --bare), --from-pr et --teleport (elles reprennent une session) ; quand la ligne « relais payant » nomme un plafond (« plafond <n> $ »), --budget ne peut pas le dépasser ; le compte « deux sessions de suite sans finir la même étape » se lit au journal (lignes « relais », avec le statut laissé), donc vaut d'un lancement de relay au suivant et repart quand Soon reprend une étape bloquée ; relancé avec une étape bloquée, relay la laisse de côté et le dit ; l'annonce dit que le plafond de chaque session est celui que claude applique à sa propre estimation, qu'une session peut dépasser ; l'entrée d'une session est fermée et sa sortie n'est gardée nulle part ; relay ne pose aucun verrou : deux relais sur le même dossier, ou un relais lancé par une session du relais, ne sont pas refusés
- hypothèse : étape 5 : une étape à la fois — docs/PARCOURS.md ne dit pas « côte à côte » : forge.sh handoff ne donne qu'une consigne et refuse tant qu'une étape est en cours, et la mémoire s'écrit sans verrou ; les gestes d'avant la première étape (dépôt, branche, commits de mise au modèle) restent à la session principale, un sous-agent ne commitant rien ; tests/static/test_parcours.sh épingle des phrases clés courtes, lues sans casse dans la section qui doit les dire, et relève l'ancienne règle sous toute formulation (une ligne qui lie AskUserQuestion aux hypothèses sans le cas de l'accord valide) ; il épingle le coût permanent à 606 tokens au plus ; skills/release/SKILL.md (« Without AskUserQuestion: run the rehearsal, report, change nothing ») et la phrase du README « rien n'est commité ni poussé », sans condition, ne sont pas touchés ici : le README revient à l'étape 9
- hypothèse : étape 6 : le marqueur d'un script d'état est sa deuxième ligne, « # usage-memory: scope=<user|project> max=<n> », lue par usage_marker de tests/usage-form.sh ; la règle de chemin tient en un seul endroit, usage_state_file de scripts/lib/usage.sh ; une troisième borne s'ajoute aux lignes (1 à 100, 40 par défaut) et aux 200 par ligne : 8 000 octets pour tout le fichier, car 100 lignes de 200 dépasseraient les 10 000 caractères qu'un hook peut ajouter ; les bornes se comptent en octets, la valeur est coupée entre deux caractères ; une clé réécrite redevient la plus récente, la ligne retirée au-delà d'une borne est la plus anciennement écrite et stderr la nomme ; set et forget n'écrivent rien dans un état hors forme (code 1) ; une clé tient en une ligne sans deux-points, de 60 octets au plus ; la langue des messages se lit à la ligne « langue du plugin » du cadrage, sinon aux titres du README, sinon français ; le README reçoit sa note pour les deux portées, en fin de section Sécurité ; tests/usage-form.sh est posé avec le test, avant le run rouge, et conform le repose quand un script d'état existe ; portée project : la documentation dit qu'une commande lancée par l'outil Bash ne reçoit pas CLAUDE_PROJECT_DIR — le script retombe alors sur le dossier courant, alors qu'un hook reçoit la variable : le skill qui appelle le script la lui passe ou le lance depuis la racine du projet, fait à porter à la base des faits et à la règle du modèle aux étapes suivantes
- hypothèse : étape 7 : forge.sh add <dir> resume <nom> --skill <skill> [--memory <état>] — --memory se déduit quand le plugin ne tient qu’une mémoire à l’usage et s’exige quand il en tient plusieurs ; un seul hook de reprise par état ; refus aussi quand le skill n’a pas de section « Key rules ». Le marqueur d’un hook de reprise est sa deuxième ligne, « # usage-resume: memory=<état> skill=<skill> ». La règle de bascule s’ajoute en dernière règle clé, avec la marque de la liste déjà là (numéro suivant, tiret, ou « 1. » sans liste) ; le README reçoit une phrase sous Sécurité
- hypothèse : étape 7 : bornes du hook de reprise d’un plugin généré — une ligne d’en-tête (1 200 octets au plus), puis l’état tel qu’il est sur le disque, recoupé à 102 lignes (titre, ligne vide, 100 lignes), 200 octets par ligne et 8 000 octets, puis une ligne de coupe (400 octets) quand le fichier dépasse : 9 700 octets et 104 lignes au plus, sous les 10 000 caractères de la plateforme ; il ne lit que 32 000 caractères du fichier ; muet tant que le fichier n’a aucune ligne d’état et sur tout autre événement ; une entrée sans événement est lue comme un démarrage ; aucun sous-processus, avec ou sans état ; la latence du chemin muet est mesurée par le test généré (10 ms, sinon « sauté », comme les tests de hook déjà générés)
- hypothèse : étape 7 : portée project — plugins-reference.md du jour dit : « The variables aren’t present in the environment of commands Claude runs through the Bash tool, in the main session or in a subagent. In skill, command, and agent content, write the ${...} reference in the Markdown body instead, and Claude Code substitutes the path inline when it loads the content. » ; skills.md dit que ${CLAUDE_PROJECT_DIR} du corps d’un skill est « the same path hooks and MCP servers receive as CLAUDE_PROJECT_DIR ». La règle posée dans le skill appelle donc le script d’état par CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR}" bash "${CLAUDE_PLUGIN_ROOT}/scripts/<état>.sh" ; le hook prend CLAUDE_PROJECT_DIR de son environnement, sinon le cwd absolu de son entrée, sinon son dossier courant, puis la ligne de chemin du script d’état telle quelle. La substitution de ${CLAUDE_PROJECT_DIR} dans un skill de plugin est lue dans la documentation, non sondée (une vraie session serait payante) ; secours : non substituée, elle vaut vide dans le shell et le script retombe sur le dossier courant. Fait à entrer dans la base à l’étape 8
- hypothèse : étape 7 : tests/static/test_independence.sh relance aussi tests/integration/test_usage_memory.sh et test_context_plugin.sh depuis le poste piégé, prouve que le piège mord (un script d’état sans isolement écrit dans le dossier de données du poste) et que rien n’y reste, ni dans le dossier d’où la suite est lancée
- hypothèse : étape 8 : quatre faits entrent dans la base, relevés sur Claude Code 2.1.339 le 2026-12-08 — le claude installé n'est plus le 2.1.337 des faits déjà là, qui ne sont pas redatés : hook-env-project-dir (verified, sonde init-only) et hook-sessionstart-exit-2-proceeds (verified, sonde print-offline : un hook SessionStart sort 2, un autre échoue sous onFailure block, la session atteint son premier prompt) ; data-path-variables-not-in-bash-tool et skill-project-dir-substitution (to-verify, documentation seule, avec leur Fallback)
- hypothèse : étape 8 : check lit les deux marqueurs en ligne 2, et contrôle aussi un script dont la ligne 2 commence comme un marqueur sans en avoir la forme — [mémoire à l'usage] : la ligne STATE_FILE est celle de usage_state_file, seule ; PLUGIN vaut le nom du manifeste et NAME celui du script ; MAX_LINES vaut la borne du marqueur, MAX_LINE_BYTES 200 au plus, MAX_BYTES 8000 au plus — [reprise] : le hook porte la même ligne STATE_FILE, le même PLUGIN et le même NAME que le script d'état ; ses entrées SessionStart couvrent les cinq sources (matcher absent, vide ou « * » : toutes ; liste à « | » ou « , » : celles qu'elle nomme ; sinon expression régulière, essayée sur chaque source) ; un seul hook par état, le premier par ordre de nom faisant référence ; aucune ligne « exit <1-9> » ; la règle de bascule est une ligne des règles clés du skill nommé qui cite hooks/scripts/<hook>.sh et la commande de l'état — [hooks] : sur SessionStart, onFailure block, quel que soit le type du hook, ou script « # Fail-closed » — [harnais] : le test de l'état et tests/usage-form.sh. Une mémoire à l'usage sans hook de reprise n'est pas un écart ; aucun contrôle n'exige une ligne du cadrage
- hypothèse : étape 8 : « aucun secret dans un état » (M24) n'a pas de contrôle outillé — le script d'état ne refuse aucune valeur : relecture ; l'en-tête du modèle ne fige plus une version pour toute la base, qui en porte plusieurs ; « relais payant » se demande avant l'accord (une ligne ajoutée ensuite le périme), l'estimation étant deux sessions par étape au plus × le plafond par session ; l'import d'une mémoire au format de plugin-plugin n'a pas de clé équivalente à « mémoire à l'usage » : la ligne y reste à demander
- risque : étape 8 : avec le claude installé (2.1.339), claude plugin details estime le coût permanent à 636 tokens et le skill change à 160, au-delà de l'alerte de 150 — la même mesure sur une copie intacte du commit de l'étape 7 : tests/static/test_parcours.sh, qui épingle 606 tokens et « aucune alerte », est rouge sans que cette étape ait touché une description ; l'épingle et la description de change ne sont pas touchées ici, la décision revient à la session principale et à Soon
- risque : après la mise à jour vers Claude Code 2.1.339, les 79 sondes de la base de faits passent toujours (0 écart), mais 49 faits datés de 2.1.337 restent à revérifier contre la documentation du jour : c'est le mode ré-auditer, sur demande de Soon
- hypothèse : étape 9 : le README dit le contexte sous « ### Le contexte : reprise et bascule » et les limites sous « ### Ce que la plateforme ne permet pas » ; dans cette dernière section, tout nom entre accents graves fait de mots joints par des tirets est un fait de la base, et sur une ligne les faits nommés avant les mots « à vérifier » sont vérifiés, ceux nommés après sont à vérifier — tests/integration/test_self.sh le contrôle contre forge.sh facts list, comme chaque script et événement de hook, source de SessionStart, option de commande, sorte de composant, borne et sorte de sonde que le README nomme ; deux limites s'ajoutent à celles du plan (un hook SessionStart n'arrête pas une session ; l'arrêt d'une session claude -p à son plafond n'est pas prouvé) ; ni le README ni le CHANGELOG ne donnent de coût en tokens autre que le budget de 1 000, et le test refuse un tel chiffre sans la version de Claude Code qui l'a mesuré ; les ajouts du CHANGELOG entrent sous « Ajouté » de l'entrée 0.1.0

## Gestes sortants

- push de la branche `feat/contexte-bascule` vers `origin` (`soonlysoul/plugin-claude`), sans `--force`
- pull request `feat/contexte-bascule` → `ccr-1d15b1e4-uabpsb` (branche de la PR #1, non fusionnée) sur `soonlysoul/plugin-claude` ; son corps reprend le plan et le bilan
- repli, seulement si la plateforme refuse cette branche : push des mêmes commits sur `ccr-1d15b1e4-uabpsb`, sans `--force`, et section « Contexte et bascule » (plan et bilan) ajoutée au corps de la PR #1
- rien d'autre : aucun dépôt créé, aucune fusion, aucune étiquette, aucune release, aucun changement de la marketplace `soon`, aucune session `claude -p` payante

## Écarts après l'accord

- 2026-12-07 : étape 1 : le dossier scripts/facts/probes/ prévu au plan n'est pas créé ; les fichiers des sondes de session restent en ligne dans facts.json (probe.files), comme ceux des sondes du validateur, et le lanceur hors ligne vit dans scripts/lib/facts.sh
- 2026-12-07 : étape 2 : forge.sh resume réécrit ETAT.md (state_write) alors que le hook de reprise ne doit rien écrire ; scripts/lib/memory.sh, hors des fichiers de l'étape, reçoit donc l'option « resume <dir> --read-only », qui dit le même point de reprise depuis le plan et le cadrage sans rien écrire (state_text) ; resume sans option garde son comportement ; l'option est couverte par tests/hooks/test_resume.sh
- 2026-12-07 : étape 3 : scripts/forge.sh, listé au plan, n'est pas modifié — il charge déjà scripts/lib/*.sh et forge.sh help lit leurs lignes @cmd ; handoff vit dans scripts/lib/handoff.sh, et scripts/lib/memory.sh reçoit plan_title, plan_first et l'annonce de la frontière dans step done et resume
- 2026-12-07 : étape 4 : scripts/forge.sh, listé au plan, n'est pas modifié — il charge déjà scripts/lib/*.sh et forge.sh help lit leurs lignes @cmd ; scripts/lib/handoff.sh, hors des fichiers de l'étape, est modifié pour que relay partage la consigne de handoff au lieu de la recopier : handoff_brief dit « reprise » et ne demande plus d'ouvrir l'étape quand elle est déjà en cours (forme que handoff, qui refuse au milieu d'une étape, ne donne jamais), et handoff_journal écrit la ligne « bascule » des deux commandes ; aucune assertion de tests/integration/test_handoff.sh n'a changé
- 2026-12-07 : étape 5 : tests/static/test_skills.sh, hors des fichiers de l'étape, est adapté — deux de ses assertions épinglaient l'ancienne règle : « skill : sans AskUserQuestion, rien n'est commité » devient « sans AskUserQuestion, l'accord sur le disque décide » (aiguille « Without `AskUserQuestion` », plus étroite que « AskUserQuestion ») et « sans AskUserQuestion ni accord valide, rien n'est commité » ; « QUESTIONS : sans AskUserQuestion » garde son aiguille « commit nothing, push nothing » sous le libellé « ni accord valide » et reçoit le cas de l'accord valide (« commits each step ») ; aucune assertion retirée
- 2026-12-08 : étape 8 : fichiers touchés hors de la liste de l'étape — scripts/facts/facts.json, tests/static/test_facts.sh et tests/integration/test_reaudit.sh (les quatre faits que M24 et M25 citent) ; skills/check/SKILL.md (« M1 to M26 », un nombre, épinglé par tests/static/test_model.sh) ; tests/integration/test_handoff.sh, tests/integration/test_resume.sh et tests/hooks/test_resume.sh (comptes de lignes à demander et d'hypothèses, plus un avec la ligne « mémoire à l'usage » d'un cadrage neuf ; le scénario à deux contextes consigne aussi cette ligne : 12 réponses) ; aucune assertion retirée ni relâchée
- 2026-12-08 : Claude Code est passé de 2.1.337 à 2.1.339 sur la machine pendant le travail (entre l'étape 7 et l'étape 8) : son estimateur donne 636 tokens au lieu de 606 pour les mêmes descriptions, et met le skill change à 160 tokens, au-delà de l'alerte de 150. Correctif à part, hors étape : la description de change est raccourcie (coût permanent 627 tokens, plus d'alerte), et tests/static/test_parcours.sh n'épingle plus un chiffre en tokens, qui dépend de la version, mais le texte — les octets des cinq descriptions, 1 626 avant ces règles —, le budget de 1 000 tokens et l'absence d'alerte ; une description rallongée fait toujours échouer le test
- 2026-12-08 : fusion faite par Claude, hors des gestes du plan, sur la demande de Soon (« Oui » à la question posée) : PR #2 dans ccr-1d15b1e4-uabpsb, puis PR #1 dans main, par commit de fusion ; ni étiquette, ni release, ni branche supprimée
