# plugin-forge

Plugin Claude Code qui crée de nouveaux plugins Claude Code et modifie des plugins existants, du cadrage à la pull request : inventaire sans question, interview courte, plan, un seul accord, travail autonome testé, bilan. Un travail long ne tient pas dans un seul contexte : son état vit sur le disque, et chaque étape du plan part d'un contexte neuf.

Il succède à `plugin-plugin`. Soon l'a décidé le 2026-12-08 : plugin-forge remplace `plugin-plugin` dans la marketplace `soon`. Le remplacement se fait par la pull request du catalogue qui suit ce travail — l'entrée de `plugin-plugin` retirée, son nom renvoyé vers `plugin-forge` dans `renames` —, et sa fusion revient à Soon.

Le dépôt s'appelle encore `soonlysoul/plugin-claude` ; le plugin s'appelle `plugin-forge`, parce que la validation stricte refuse un nom qui se lit comme celui d'un plugin d'Anthropic. Le manifeste désigne déjà `soonlysoul/plugin-forge` ; le renommage reste à Soon :

```
gh repo rename plugin-forge --repo soonlysoul/plugin-claude
```

## Installation

Le plugin est distribué par la marketplace `soon` ([soonlysoul/claude-plugins](https://github.com/soonlysoul/claude-plugins)). Dans un terminal :

```bash
claude plugin marketplace add soonlysoul/claude-plugins
claude plugin install plugin-forge@soon --scope user
```

Ou, dans une session Claude Code :

```
/plugin marketplace add soonlysoul/claude-plugins
/plugin install plugin-forge@soon
```

Claude Code 2.1.326 ou plus récent est requis. Pour un essai sans installation : `claude --plugin-dir <clone du dépôt>`. Avant sa publication dans le catalogue, son dépôt `soonlysoul/plugin-forge` (l'ancien `soonlysoul/plugin-claude`, que Soon renomme) est aussi sa propre marketplace : `/plugin marketplace add soonlysoul/plugin-forge`, puis `/plugin install plugin-forge@plugin-forge`.

Sur un poste qui avait `plugin-plugin` : une fois que le catalogue renvoie `plugin-plugin` vers `plugin-forge` dans `renames`, `claude plugin marketplace update soon` suffit en principe — Claude Code charge alors le plugin sous son nouveau nom. La documentation le dit, aucun poste ne l'a encore montré : si `claude plugin list` affiche encore `plugin-plugin`, installer `plugin-forge` s'il manque, puis désinstaller `plugin-plugin`. Les deux répondent aux mêmes demandes : ils ne doivent pas rester installés ensemble.

```bash
claude plugin marketplace update soon
claude plugin list
claude plugin install plugin-forge@soon --scope user      # seulement si plugin-forge manque
claude plugin uninstall plugin-plugin@soon --scope user   # seulement si plugin-plugin est encore listé
```

## Usage

| Skill | Ce qu'il fait | Il se lance sur |
| --- | --- | --- |
| `/plugin-forge:new` | Crée un plugin neuf dans son propre dépôt, ou reprend cette création. | « crée un plugin », « je veux un plugin », « nouveau plugin », « reprends la création du plugin » |
| `/plugin-forge:change` | Modifie un plugin existant — de Soon, d'un tiers, de forme ancienne : audit, mise au modèle, puis le changement ; ou reprend ce travail. | « modifie le plugin », « ajoute un skill au plugin », « mets ce plugin au modèle », « reprends la modification du plugin » |
| `/plugin-forge:check` | Liste, en lecture seule, les écarts d'un plugin au modèle. | « vérifie le plugin », « ce plugin suit-il le modèle », « quels écarts au modèle » |
| `/plugin-forge:release` | Prépare une publication dans des pull requests : version, CHANGELOG, README, entrée de la marketplace `soon`. | sur demande seulement |
| `/plugin-forge:reaudit` | Revérifie les faits de plateforme du modèle après une mise à jour de Claude Code. | sur demande seulement |
| `/plugin-forge:marketplace` | Gère la marketplace `soon` dans son ensemble, en une seule pull request : état lu sur GitHub, ajout d'un plugin, descriptions alignées, retrait ou renommage, README du catalogue ; puis les commandes de ce qui reste à Soon. | sur demande seulement |

### Le parcours de `new` et de `change`

1. **Inventaire, sans question** : le dossier visé et son état git, la mémoire déjà là, les leçons, les plugins installés, les noms pris dans `soon`. Pour un plugin existant, un audit est écrit (`docs/memoire/AUDIT.md`) et une mémoire d'un autre format — celle de `plugin-plugin` : `docs/FICHE.md`, `PROGRESS.md`, `.plugin-plugin/` — est reprise sans rien perdre.
2. **Interview** : une question par appel, 5 à 10 au total, seulement celles dont la réponse change le résultat. Chaque réponse est consignée dès qu'elle tombe. « ça suffit, génère » arrête l'interview : les lignes restantes prennent leur valeur recommandée, marquée `[hypothèse]`.
3. **Cadrage, puis plan** : chaque étape porte son but, ses fichiers, le test qui la prouve — vu rouge d'abord —, sa vérification et son message de commit ; le plan liste aussi les hypothèses, les risques et les gestes sortants.
4. **Un seul accord** : « Approuver le plan ? », options « Non » puis « Oui ». Seul un « Oui » sans note vaut accord ; il est inscrit, daté, dans `PLAN.md`.
5. **Travail autonome**, sans question jusqu'au bilan : la charpente ou la mise au modèle d'abord, puis chaque étape rouge, vert, un commit — chacune dans un contexte neuf, comme le dit « Le contexte : reprise et bascule ». Soon peut changer de session en route, le travail reprend seul : « Le changement de session ». La mise au modèle d'un plugin existant passe en premier, dans des commits `chore(modele): …` séparés. Un blocage est consigné, l'étape indépendante suivante est prise ; un test n'est jamais contourné. Le travail finit par une branche poussée et une pull request dont le corps reprend le plan et le bilan.
6. **Bilan**, en français, établi depuis le disque : commits et pull request, sorties rouges puis vertes, hypothèses à confirmer, blocages, prochaine étape, leçons ajoutées.

Sans `AskUserQuestion` — un sous-agent, ou une session `claude -p` sans hôte de permission, où personne ne répond —, rien n'est demandé et aucun accord n'est supposé : l'accord inscrit sur le disque décide (`forge.sh accord <dossier>`). Sous un accord valide, une telle session poursuit le travail autonome : elle commite chaque étape, pousse la branche et ouvre la pull request que le plan liste ; les gestes qui restent à Soon restent refusés. Sans accord valide — aucun encore, ou un accord périmé par un cadrage qui a changé —, c'est le mode hypothèses : les valeurs recommandées sont prises comme hypothèses, le plugin est généré, rien n'est commité ni poussé, aucun dépôt n'est créé, et le bilan dit que l'accord reste à demander. Un sous-agent ne commite rien dans les deux cas : la session principale relit son travail, lance la suite, marque l'étape faite et commite.

### La mémoire

Chaque plugin géré porte sa mémoire dans `docs/memoire/`, versionnée avec lui : `ETAT.md` (le point de reprise, lu en premier, 40 lignes au plus), `CADRAGE.md` (chaque ligne avec sa source et sa date), `PLAN.md` (étapes, statuts, accord, écarts), `DECISIONS.md`, `JOURNAL.md` (une ligne par fait, compacté au-delà de 300 lignes) et, pour un plugin modifié, `AUDIT.md`. Après une coupure ou une compaction, le disque fait foi : une réponse déjà consignée n'est jamais redemandée.

Les leçons communes à tous les plugins — faits de plateforme vérifiés, pièges, préférences stables de Soon — vivent hors du dépôt et du cache du plugin, dans `~/.local/share/plugin-forge/LECONS.md` (ou sous `$XDG_DATA_HOME`). Elles sont lues à l'inventaire et complétées au bilan. Une leçon qui contredit le modèle est proposée au bilan comme évolution de plugin-forge ; elle n'est jamais appliquée directement.

### Le contexte : reprise et bascule

Un travail long déborde un contexte. plugin-forge ne mesure pas le remplissage du contexte — la plateforme ne le donne pas, voir plus bas — : l'état vit sur le disque, et le seuil de la bascule est la frontière d'étape, lue sur le disque. Un contexte ne fait qu'une étape du plan.

**Le hook de reprise** (`hooks/scripts/resume.sh`). Dans un dépôt géré, toute session neuve reçoit le point de reprise lu sur le disque, sans rien avoir à demander : au démarrage, à la reprise d'une session, après `/clear`, au sortir d'une compaction, à un fork — les sources `startup`, `resume`, `clear`, `compact` et `fork` de `SessionStart`, traitées de la même façon. Le point de reprise dit le mode, la phase, l'étape suivante, l'accord, les lignes encore à demander, les blocages, les hypothèses à confirmer et le dernier fait du journal, puis la consigne : le disque fait foi, rien de consigné n'est redemandé, un contexte par étape. Avant une compaction (`PreCompact`), le hook dit ce que le résumé doit garder : le dossier du plugin, son mode et sa phase, l'étape en cours et ce qu'il en reste, tout fait pas encore écrit sur le disque, ce que Soon a dit et que la mémoire ne consigne pas encore. Hors d'un dépôt géré, et une fois la phase « terminé », il n'imprime rien. Le point de reprise ne lance rien de lui-même : ce qui remet seule une session au travail, c'est le réveil, décrit sous « Le changement de session ».

**La bascule.** `forge.sh step <dossier> done <n>` et `forge.sh resume <dossier>` annoncent la frontière d'étape : plus d'étape en cours, une étape à faire. `forge.sh handoff <dossier>` donne alors la consigne de l'étape suivante pour un contexte neuf — son but, ses fichiers, son test, sa vérification, son message de commit, l'état de l'accord, les dernières hypothèses et les derniers faits du journal, en 60 lignes au plus — et la journalise une fois. Il refuse tant qu'une étape est en cours : il n'y a pas de bascule au milieu d'une étape. Dans une session interactive, la session principale ne fait pas les étapes dans son propre contexte : elle confie chacune, une à la fois, à un sous-agent neuf, qui ne connaît que cette consigne et le disque, journalise ses passages rouges puis verts, note ses hypothèses et ne commite rien. Elle relit son travail, lance la suite, marque l'étape faite et commite, puis prend la consigne suivante. Là où la session n'a pas d'outil de sous-agent, elle fait l'étape elle-même et le dit au bilan.

**Le relais.** Sans personne devant la session, `forge.sh relay <dossier> --budget <dollars par session> -- <options passées à claude>` enchaîne une session `claude -p` neuve par étape, la consigne de `handoff` pour prompt. C'est une dépense, donc une décision de Soon : la commande refuse sans accord valide, sans la ligne « relais payant : « Oui », plafond … » du cadrage — à donner avant l'accord, qu'une ligne ajoutée ensuite périme — et sans `--budget`, que le plafond de cette ligne borne. Avant la première session elle annonce le coût maximal : deux sessions par étape restante au plus, ou `--max`, fois le plafond par session ; `--dry-run` l'annonce et ne lance rien. Ce plafond est celui que `claude` applique à sa propre estimation du coût (`--max-budget-usd`), qu'une session peut dépasser. Les options après `--` — permissions, modèle, plugin — viennent de Soon et passent telles quelles : une session `claude -p` démarre en mode Manuel et n'écrit rien sans elles. Le relais refuse celles qui reprendraient une session, changeraient sa forme ou son plafond, ou couperaient les hooks, donc la garde (`--continue`, `--resume`, `--output-format`, `--bare`…). Deux sessions de suite qui ne finissent pas la même étape la bloquent et arrêtent la chaîne. La suite de tests ne lance jamais de vraie session : le relais y tourne avec un faux `claude`.

**Dans un plugin généré**, ces mécanismes sont un choix de l'interview, consigné à la ligne « mémoire à l'usage » du cadrage, valeur recommandée « aucune » : ils sont proposés quand le besoin montre un travail long ou un état à tenir d'une session à l'autre, et un plugin à geste unique n'en porte aucun.

- `forge.sh add <dossier> usage-memory <nom> --scope <user|project>` pose la mémoire à l'usage — l'état que le plugin tient pour ses utilisateurs, qui n'est pas `docs/memoire/`, la mémoire de sa fabrication : un script d'état en bash seul, `scripts/<nom>.sh` (`path`, `show`, `set`, `forget`, `check`), et le test de sa forme, `tests/integration/test_usage_<nom>.sh`, avec le contrôle partagé `tests/usage-form.sh`. L'état vit chez l'utilisateur, jamais dans le dossier du plugin : portée `user`, sur son poste, `${XDG_DATA_HOME:-~/.local/share}/<plugin>/<nom>.md` ; portée `project`, dans son projet, `.claude/<plugin>/<nom>.md`, que le projet ignore ou versionne à son choix. Il est borné : 40 lignes par défaut et 100 au plus (`--max`), 200 octets par ligne, 8 000 octets en tout ; au-delà d'une borne, la ligne la plus anciennement écrite sort, et le script la nomme.
- `forge.sh add <dossier> resume <nom> --skill <skill>` pose le hook `SessionStart` qui rend cet état à chaque session neuve — muet sans état, borné à 9 700 octets, sans jamais bloquer —, son test sur entrées simulées, et la règle de bascule dans les règles clés du skill nommé. Il est refusé sans mémoire à l'usage.

### Le changement de session

Une session neuve est un contexte neuf, elle aussi. Pendant le travail autonome, Soon peut changer de session à tout moment : l'état est sur le disque, et la session neuve reprend seule. Deux gestes le font : taper `/clear`, ou ouvrir Claude par le lanceur, qui change de session à sa place. plugin-forge ne demande jamais ni l'un ni l'autre : sans eux le travail continue, un sous-agent par étape.

#### `/clear` reprend seul

Dans un dépôt géré dont le travail autonome est en cours — phase « travail », plan approuvé, accord valide —, Soon tape `/clear`. Ensuite il n'y a aucun message à taper :

1. La session neuve se réveille d'elle-même, quelques secondes plus tard.
2. Elle lit où en est le travail : `forge.sh takeover <dossier>` lui donne la consigne de l'étape à prendre.
3. Elle le dit à Soon en deux lignes au plus, sans demander de confirmation.
4. Elle fait cette étape elle-même, la marque faite et la commite. Elle confie ensuite les étapes suivantes à des sous-agents, comme avant ; après la dernière, elle va jusqu'au bilan.

Le geste vaut à tout moment, étape en cours comprise : une étape commencée est reprise, pas recommencée. Quand il ne reste aucune étape à faire, la session passe au bilan.

#### Le lanceur — sans même taper `/clear`

Le lanceur est une commande que Soon lance dans un terminal, à la place de `claude`, jamais depuis une session — là, il refuse. Il ouvre `claude`, puis change de session à la place de Soon : une session fait une étape, et l'étape suivante part d'une session neuve.

**Le poser.** `forge.sh atelier-install <dossier>` écrit deux fichiers : le fichier du poste, `${XDG_DATA_HOME:-~/.local/share}/plugin-forge/atelier`, et `./atelier` dans le dépôt du plugin, tenu hors de git par une ligne de `.git/info/exclude`. Pendant le parcours, la session le fait elle-même, une fois l'accord donné, et le dit à Soon en une ligne. Après une mise à jour de plugin-forge, `forge.sh inventory <dossier>` dit « lanceur : périmé » quand le fichier du poste vient d'une autre version : la même commande le réécrit.

**Le lancer.** Depuis le dossier du plugin :

```bash
./atelier
```

Ou le fichier du poste, depuis le dossier où `claude` doit s'ouvrir. Là où un travail autonome est en cours, lancer le lanceur le reprend : la première session se réveille seule, comme après un `/clear`. Ailleurs il ouvre `claude` et ne relance rien.

**L'alias.** Pour taper `atelier` tout court, la commande qui pose le lanceur donne aussi la ligne d'alias, le chemin du fichier du poste écrit en entier. Avec le dossier de données par défaut — `~` tient ici la place du dossier personnel :

```bash
alias atelier='~/.local/share/plugin-forge/atelier'
```

Cette ligne va dans la configuration du shell — sur le poste de Soon, la configuration NixOS. L'y écrire est le geste de Soon : plugin-forge n'écrit rien dans la configuration du système.

**Les options.** Les options données au lanceur vont à `claude`, telles quelles : modèle, permissions, `--plugin-dir`. Quand il rouvre une session, il redonne les mêmes, sauf ce qui ramènerait une conversation ou un premier message : `-c` ou `--continue`, `-r` ou `--resume`, `--fork-session`, `--session-id`, `--from-pr`, `--teleport`, un message placé en tête, et tout ce qui suit `--`. Un premier message se place donc avant les options : après la valeur d'une option, il serait redonné à chaque session. Le lanceur refuse `-p` et `--print` : ses sessions sont interactives.

**À chaque frontière d'étape.** La session finit son étape, la commite et finit son tour. Le lanceur la ferme et ouvre une session neuve dans le dossier du plugin ; il l'annonce d'une ligne, « atelier : frontière d'étape — session fermée, session neuve dans … ». La session neuve se réveille et prend l'étape suivante. Soon n'a rien à faire. Une session qui s'arrête sans avoir commité son étape, ou avec une tâche d'arrière-plan en cours, n'est pas remplacée : elle reste ouverte. À la dernière étape, la session ne finit pas son tour : elle va jusqu'au bilan, et le lanceur n'ouvre plus de session.

**L'abonnement.** Le lanceur retire `ANTHROPIC_API_KEY` et `ANTHROPIC_AUTH_TOKEN` de l'environnement de ses sessions : elles restent sur l'abonnement. Avec une clé, chaque session serait facturée à l'usage, sans un mot. Il le dit une fois quand il en retire une, sans jamais montrer sa valeur.

**Le plafond et l'arrêt.** Le lanceur fait 12 relances par heure au plus (`PLUGIN_FORGE_ATELIER_MAX`) : au-delà, la session reste ouverte au lieu d'être remplacée, et il dit pourquoi quand elle se ferme. Une session neuve qui se ferme aussitôt l'arrête aussi. Pour arrêter le lanceur, quitter la session comme d'habitude : le lanceur s'arrête avec elle. Ctrl-C reste à la session ; fermer le terminal ferme les deux. Rien n'est perdu dans aucun cas : l'état est sur le disque, et relancer le lanceur, ou taper `/clear`, reprend le travail.

#### Ce qui ne démarre jamais seul

- **Une ouverture ordinaire de `claude`**, hors du lanceur, ne réveille rien : le point de reprise est là, et un mot de Soon décide. De même une session reprise (`claude --continue`, `claude --resume`), une compaction, un fork.
- **Sans accord valide** — aucun encore, ou un accord périmé par un cadrage qui a changé —, rien. **Hors de la phase « travail »** — interview, plan, bilan, travail terminé —, rien non plus. `forge.sh takeover <dossier>` recontrôle lui-même la phase et l'accord : s'ils ne tiennent pas, il refuse et dit pourquoi, et la session ne lance rien.
- **Jamais dans un sous-agent**, une session `claude -p` ou une session du relais.
- **Trois réveils au plus pour un même état** — la même étape, au même statut, sous le même accord. Au quatrième, la session reste au repos.
- **Les gestes interdits le restent.** Une session réveillée ne fait que ce que le plan approuvé liste : ses étapes, leurs commits, la branche poussée, la pull request. La garde refuse toujours la fusion, le push sur `main`, le push en force, l'étiquette et la release.

#### Les limites connues

- **La session neuve juge.** Le réveil lui donne des faits lus sur le disque, pas un ordre, et jamais au nom de Soon. Elle peut ne pas les suivre : demander une confirmation, ou ne rien faire. Elle reste alors au repos, avec son point de reprise, et un mot de Soon suffit.
- **Des comportements vus, pas tous documentés.** Le changement de session tient à ce que Claude Code 2.1.340 et 2.1.341 ont fait à l'essai, et une autre version peut le changer. À vérifier : le réveil d'une session par un hook, que la documentation décrit — à l'essai, son texte a paru à l'écran sous « Stop hook feedback », et une session a dit l'avoir reçu comme une erreur de hook, non comme un contexte de démarrage (`hook-async-rewake-wakes`) — ; la conduite d'une session devant un texte de faits (`hook-wake-text-facts-not-order`) et la fermeture d'une session par SIGTERM (`cli-sigterm-ends-session`), que la documentation ne décrit pas. Secours : une session qui ne se réveille pas reste au repos avec son point de reprise, et un mot de Soon suffit ; une session que SIGTERM ne ferme pas reçoit SIGKILL après 10 secondes.
- **La question « dossier de confiance ».** Un dossier neuf la pose à sa première ouverture. Tant qu'elle est à l'écran, aucun hook ne tourne : rien ne se réveille, et tout attend la réponse de Soon. À l'essai, son curseur était sur « No, exit » : Entrée seule aurait fermé la session. Les sessions que le lanceur a rouvertes ensuite dans le même dossier ne l'ont pas reposée.
- **Les hooks n'agissent qu'une fois plugin-forge installé et activé**, ou chargé par `--plugin-dir`. Sans cela, ni réveil ni relève : après `/clear` rien ne repart, et le lanceur ouvre `claude` sans jamais le relancer.
- **Un modèle léger suit le réveil, moins bien la méthode.** À l'essai, Haiku 5.5 s'est réveillé et a fait son étape, commit compris. Ensuite, sans lanceur, il a fait l'étape suivante dans son propre contexte au lieu de la confier à un sous-agent, et il a annoncé le bilan sans passer la phase à « bilan ». Opus 5.5 a suivi le parcours.

#### Ce que l'essai réel a montré

L'essai du 2026-12-09 a ouvert huit sessions réelles — son plafond —, sur quatre plugins jetables : après `/clear` et sous le lanceur, avec Haiku 5.5 puis Opus 5.5. Les six sessions qui devaient se réveiller l'ont fait seules et ont fait leur étape, commit compris ; les deux ouvertures ordinaires de `claude` sont restées au repos. Il n'a pas essayé un `/clear` au milieu d'une étape, le plafond de trois réveils, une session qui s'arrête avec une tâche d'arrière-plan en cours, un texte de réveil écrit comme un ordre, une étape bloquée, le secours SIGKILL, Ctrl-Z sous le lanceur, un plan de plus de deux étapes ni le plafond de relances : la suite de tests couvre ces cas avec un faux `claude`, sauf Ctrl-Z et la conduite d'un modèle devant un ordre. Le compte rendu : [docs/essais/releve-2026-12-09.md](docs/essais/releve-2026-12-09.md).

### Le catalogue `soon`

`/plugin-forge:marketplace` gère la marketplace `soon` — le dépôt `soonlysoul/claude-plugins` — dans son ensemble, sur demande de Soon seulement, avec la discipline d'une publication : l'état du catalogue d'abord, puis un plan, un seul accord, et une seule pull request qui porte tous les changements du plan. Des pull requests parallèles toucheraient des lignes voisines du catalogue et se mettraient en conflit.

Le travail se fait dans une copie complète du catalogue, par défaut `$(forge.sh market-home)/claude-plugins` (`gh repo clone soonlysoul/claude-plugins` quand elle manque), jamais dans la copie que Claude Code tient à jour sous `~/.claude/plugins/`, qu'une mise à jour écrase. Le catalogue n'est pas un plugin : la mémoire de ce travail — cadrage, plan, accord, journal — vit sur le poste, sous `${XDG_DATA_HOME:-~/.local/share}/plugin-forge/marketplace/docs/memoire/`, à côté des leçons. Le dépôt public reste ainsi sans fichier de travail, et une copie supprimée n'emporte pas la mémoire ; le plan et le bilan partent aussi dans le corps de la pull request.

- `forge.sh market-status <copie>` donne l'état, en lecture seule, lu sur GitHub et sur `origin/main` : chaque entrée face au `plugin.json` de son dépôt et à son étiquette, les pull requests ouvertes essayées contre `main` et entre elles, les plugins publics hors du catalogue, les branches déjà fusionnées, le README, la validation stricte. Sortie 1 sur un écart.
- `forge.sh market-open <copie>` ouvre la copie au travail, sous l'accord valide de Soon sur le plan de catalogue : la garde laisse alors modifier, commiter et pousser une branche, jamais `main`. `forge.sh market-close <copie>` la referme.
- `forge.sh market-add <copie> <propriétaire/dépôt>` écrit l'entrée d'un plugin, géré par plugin-forge ou non, depuis son `plugin.json` sur GitHub — source `github`, sans version, sa description —, avec sa ligne du tableau et sa ligne d'installation du README. Il refuse un dépôt privé ou archivé, et un plugin dont le nom diffère de son dépôt.
- `forge.sh market-sync <copie>` aligne en une passe chaque description qui a dérivé sur le `plugin.json` de son dépôt : une description ne s'écrit jamais à la main.
- `forge.sh market-remove <copie> <nom> [--to <successeur>] [--force-remove]` retire l'entrée et renvoie son nom, dans `renames`, vers null ou vers son successeur déjà au catalogue. `renames` est un historique en ajout seul, et ses chaînes sont vérifiées. `--force-remove` pose `forceRemoveDeletedPlugins`, au choix de Soon.
- `forge.sh market-commands <copie> --pr <n>` donne au bilan les commandes exactes de ce qui reste à Soon, dans l'ordre : fusions, branches fusionnées à supprimer, archivages, mise à jour de chaque poste avec ses désinstallations de secours. Il n'exécute rien.

Aucune de ces commandes ne commite : les changements partent ensemble, par une branche et une pull request. Les fusions, les archivages de dépôts et les désinstallations restent à Soon. `forge.sh release-check` signale aussi, avant une publication, une pull request ouverte du catalogue qui nomme déjà le plugin.

### Ce que la plateforme ne permet pas

plugin-forge ne promet que ce que la plateforme tient. Chaque limite renvoie à des faits de la base décrite plus bas, que `forge.sh facts show <id>` donne en entier. Un fait dit « à vérifier » est dit par la documentation du jour sans qu'une sonde gratuite le prouve : la règle qui s'appuie sur lui prévoit son secours.

- **Aucune mesure du remplissage du contexte.** Ni un hook, ni un skill, ni un script d'un plugin n'a de mesure sur laquelle régler une bascule : aucun champ commun de l'entrée d'un hook ni variable de son environnement ne la donne (`context-fill-no-hook-measure`). À vérifier : les deux mesures que la documentation décrit — un compte de tokens que `SessionStart` reçoit à la reprise ou au fork d'une session, et le pourcentage que reçoit un script de ligne d'état, réglage de l'utilisateur et non composant de plugin — ne servent pas à un plugin au travail (`context-fill-exceptions`), et le format du transcript est interne et change d'une version à l'autre (`context-transcript-format-internal`). Secours : le seuil est la frontière d'étape, lue sur le disque, et rien ne lit le transcript.
- **Rien ne lance `/clear` ni `/compact` depuis l'intérieur d'une session**, ni Claude, ni un hook, ni un skill — à vérifier : `context-clear-compact-not-scriptable`. plugin-forge ne vide donc jamais un contexte : il en prend un neuf. `/clear` reste le geste de Soon, et le lanceur change de session du dehors.
- **Une session interactive ne se remplace pas d'elle-même par une session neuve, sans l'utilisateur.** Les contextes neufs sont un sous-agent par étape, une session `claude -p` neuve — celle du relais, ou celle que Soon lance (`cli-print-json-result`) — ou la compaction de la plateforme, au sortir de laquelle le hook rend le point de reprise. S'y ajoute une session interactive neuve quand Soon en fait le geste : son `/clear`, ou le lanceur qu'il a lancé, qui ferme `claude` et le rouvre du dehors — « Le changement de session ». À vérifier : un sous-agent part d'un contexte neuf et isolé (`agent-fresh-context`), rien ne distingue, hors de l'entrée d'un hook, un sous-agent de sa session (`agent-shares-session-id`), et `/clear` ouvre une session neuve (`context-clear-starts-new-session`). Secours : la règle « un contexte, une étape » tient par la consigne des skills et par la construction du relais, pas par un refus de l'outil.
- **Un sous-agent ne pose pas de question** — `AskUserQuestion` lui est retiré, comme à une session `claude -p` sans hôte de permission (`askuserquestion-availability`) — **et un agent de plugin ne porte pas de hooks** (`agent-plugin-ignored-fields`). Ce que le disque ne lui dit pas, un sous-agent le prend comme hypothèse et le note.
- **Un hook `SessionStart` n'arrête pas une session** (`hook-sessionstart-exit-2-proceeds`), et au-delà de 10 000 caractères ce qu'il ajoute au contexte n'est plus qu'un aperçu (`hook-additional-context-cap`) : le hook de reprise échoue ouvert, et sa sortie est bornée.
- **La compaction reste à vérifier.** `hook-sessionstart-clear-compact` (les sources `clear` et `compact` de `SessionStart`), `hook-precompact` et `hook-postcompact-input` (les entrées de `PreCompact` et de `PostCompact`) sont dits par la documentation, mais aucune sonde gratuite ne lance `/clear` ni une compaction. Secours : le hook traite toute source de la même façon et ne dépend d'aucun champ propre à la compaction. L'essai réel du 2026-12-09 a vu la source `clear` deux fois, après un `/clear` ; il n'a tenté aucune compaction. Que le modèle lise bien le point de reprise injecté ne se prouve que par une vraie session : l'essai ne l'a pas regardé.
- **Ce que la mise à jour du catalogue fait sur un poste n'est pas prouvé.** La validation stricte accepte `forceRemoveDeletedPlugins` à `true` et refuse toute autre valeur qu'un booléen (`marketplace-force-remove-deleted`, `marketplace-force-remove-boolean`) ; elle suit une chaîne de `renames` par ses clés avant les entrées (`marketplace-renames-chain-keys-first`). À vérifier : ce que fait un poste quand sa copie du catalogue reçoit le changement — la désinstallation d'un plugin ni listé ni renommé, sans que la documentation dise si un nom renvoyé vers null en est (`marketplace-force-remove-effect`), et la réécriture des clés de `enabledPlugins` et de `pluginConfigs` pour un nom renommé ou retiré (`marketplace-renames-effect`) ; seule une vraie mise à jour sur un poste le montrerait. Secours : `forge.sh market-commands` donne à Soon, après `claude plugin marketplace update soon`, la désinstallation de chaque nom retiré et l'installation d'un successeur.
- **Le plafond d'une session du relais n'est pas prouvé.** Une session `claude -p` démarre en mode Manuel (`cli-print-starts-manual`). À vérifier : son arrêt au plafond (`cli-print-caps`) et le refus, en mode Manuel, d'un outil non approuvé (`cli-print-denies-unapproved`) sont dits par la documentation seule — les prouver demanderait une réponse du modèle, donc une dépense. Secours : le relais compte ses sessions et s'arrête de lui-même, et les options de permission viennent de Soon.

### Le modèle et l'outil

`docs/MODELE.md` décrit les conventions d'un plugin de Soon, chaque règle avec sa raison et sa source : la documentation officielle datée, ou une sonde de la base de faits `scripts/facts/facts.json`, que `/plugin-forge:reaudit` rejoue. Les skills s'appuient sur un outil déterministe, testé sans session : `bash scripts/forge.sh help` liste ses commandes — entre autres `forge.sh check <dossier>` (les écarts au modèle), `forge.sh resume <dossier>` (où reprendre), `forge.sh handoff <dossier>` (la consigne de l'étape suivante pour un contexte neuf), `forge.sh takeover <dossier>` (la relève d'une session neuve, après un `/clear` ou sous le lanceur), `forge.sh atelier-install [<dossier>]` (pose le lanceur sur le poste, et `./atelier` dans un dépôt géré), `forge.sh kinds` (les sortes de composants, avec leur coût : celles que la plateforme accepte, et les deux du modèle, `usage-memory` et `resume`).

La base de faits date chaque fait — sa page de documentation, la version de Claude Code, le jour du relevé — et lui donne une sonde quand une sonde gratuite peut trancher : `claude plugin validate --strict` ou `claude plugin details` sur un plugin minuscule, ou l'une des trois sondes de session, `init-only` (`claude --init-only` : les hooks de démarrage s'exécutent, aucune conversation ne commence), `print-offline` (`claude -p` hors ligne) et `help` (`claude --help`). Ces trois-là lancent `claude` sans pouvoir dépenser : l'outil leur fixe une adresse d'API locale et fermée, une clé factice et un dossier personnel à part, et de l'environnement de la session seul le `PATH` leur parvient. Un fait que la documentation dit et qu'aucune sonde gratuite ne prouve reste « à vérifier », son secours écrit dans son énoncé ; `forge.sh facts list` donne chaque fait avec son statut.

Les évaluations payantes ne sont jamais lancées par le plugin. Les cas sous `evals/` sont écrits et contrôlés sans coût ; les lancer est une décision de Soon, sous un plafond : `claude plugin eval . --scaffold --max-cost-usd <plafond>` — trois cas, trois exécutions chacun, deux bras, plus les appels du juge.

## Dépendances

bash, git, jq et gh, avec les outils qui accompagnent bash (coreutils, sed, awk, grep). La validation stricte et la mesure du coût en contexte appellent `claude`. Rien n'est installé par le plugin : un outil manquant est signalé à l'inventaire.

## Sécurité

Cinq hooks, chacun un script bash local, sans réseau, sur cinq événements.

**La garde** (`hooks/scripts/guard.sh`, `PreToolUse`) agit dans un dépôt géré — un dossier qui contient `docs/memoire/` — et dans une copie de la marketplace `soon`. Ailleurs elle reste inerte, en quelques millisecondes. Elle refuse, avec sa raison :

- fusionner une pull request ; pousser sur `main` ; pousser en force ou supprimer une référence ; réécrire un historique publié ;
- poser une étiquette, créer une release ; supprimer un dépôt ;
- modifier la marketplace `soon` hors d'une publication ouverte par `/plugin-forge:release` (`forge.sh release-open`) ou d'un travail sur le catalogue ouvert par `/plugin-forge:marketplace` (`forge.sh market-open`) ;
- tout geste sortant — push, pull request, création de dépôt — et tout commit une fois le travail commencé, tant que `PLAN.md` ne porte pas l'accord de Soon pour le cadrage actuel ;
- une question dont Claude aurait rempli la réponse, et toute écriture de la ligne d'accord par Claude.

Dans son contexte elle échoue fermée : sans jq ou devant une entrée illisible, elle bloque.

**Le hook d'accord** (`hooks/scripts/accord.sh`, `PostToolUse` sur `AskUserQuestion`) inscrit dans `PLAN.md` le « Oui » de Soon à « Approuver le plan ? », avec sa date et l'empreinte du cadrage : un cadrage qui change ensuite rend l'accord périmé. Il échoue ouvert : sans la ligne, la garde continue de tout refuser.

**Le hook de reprise** (`hooks/scripts/resume.sh`, `SessionStart` et `PreCompact`) lit `docs/memoire/` et imprime un texte borné — 60 lignes et 4 000 octets au plus — que la plateforme ajoute au contexte de la session ou, avant une compaction, aux consignes du résumé. Il n'écrit rien, nulle part. Hors d'un dépôt géré — pour lui, un dossier qui porte `docs/memoire/ETAT.md`, ou l'un de ses sous-dossiers — et une fois le travail terminé, il reste muet, sur les seuls builtins de bash, en moins de 10 ms. Il échoue ouvert : il ne bloque ni une session ni une compaction, et au pire n'imprime rien.

**Le hook de réveil** (`hooks/scripts/wake.sh`, `SessionStart`, sources `startup` et `clear`) tourne en arrière-plan et réveille une session neuve là où le disque dit qu'un travail autonome est en cours : dans un dépôt géré en phase « travail », sous un accord valide, après un `/clear` — à l'ouverture d'une session, seulement si elle porte `PLUGIN_FORGE_ATELIER`, le dossier d'exécution d'un lanceur. Ce qu'il dit à la session tient en faits lus sur le disque — la phase, la ligne d'accord de `PLAN.md`, l'étape suivante, la commande `forge.sh takeover <dossier>`, qui recontrôle elle-même la phase et l'accord — : jamais un ordre, jamais au nom de Soon. Partout ailleurs il se tait : à l'ouverture ordinaire de `claude`, dans une session reprise, après une compaction ou un fork, dans un sous-agent, une session `claude -p` ou une session du relais, hors d'un dépôt géré et hors de la phase « travail » — sur les seuls builtins de bash — ; sans accord valide ; et au-delà de trois réveils pour un même état. Il n'écrit qu'un fichier, le compteur de ses réveils, `.git/plugin-forge-reveil` dans le dépôt géré, hors de l'historique. Il échoue ouvert : une panne ne réveille rien.

**Le hook de relève** (`hooks/scripts/yield.sh`, `Stop`) n'agit que dans une session ouverte par un lanceur, qui porte `PLUGIN_FORGE_ATELIER`, le dossier d'exécution de ce lanceur. Là, `forge.sh step <dossier> done <n>` note la frontière d'étape que la session atteint — le fichier `frontiere` de ce dossier : le dossier du plugin, la session, l'étape suivante. Quand cette session s'arrête, le hook pose la marque que le lanceur lit — le fichier `releve`, les mêmes trois lignes — et retire la note, seulement si tout tient : la note est celle de la session qui s'arrête ; aucune tâche d'arrière-plan ni tâche planifiée de la session n'est en attente ; le dépôt de la note est en phase « travail », sous un accord valide, sans étape en cours, et sa première étape à faire est celle que la note nomme ; l'étape est commitée — rien à commiter hors de `docs/memoire/`. Sinon aucune marque. Il ne bloque jamais un arrêt et ne dit rien à la session : il n'imprime rien et sort toujours en code 0. Il ne touche qu'à ces deux fichiers du dossier du lanceur — la marque qu'il écrit, la note qu'il retire — : rien dans le dépôt, rien dans `docs/memoire/`. Sans lanceur, ou sans note, il ne lit même pas son entrée et se tait, sur les seuls builtins de bash, en moins de 10 ms ; il se tait aussi dans une session `claude -p` ou du relais, qui porterait le dossier d'un lanceur sans être la session qu'il fermerait. Il échoue ouvert : une panne ne retient jamais une session.

**Le lanceur** (`scripts/atelier.sh`) n'est pas un hook : c'est une commande locale, sans réseau, que Soon seul lance — « Le changement de session » dit comment. Il n'envoie de signal qu'aux processus qu'il a lui-même lancés : à sa session, SIGTERM puis SIGKILL après 10 secondes, devant la marque du hook de relève ou quand il s'arrête. Il n'écrit que dans son dossier d'exécution, créé pour lui seul sous `${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}` et retiré à sa fin. `forge.sh atelier-install <dossier>` n'écrit que le fichier du poste, `./atelier` dans le dépôt géré et une ligne de son `.git/info/exclude` ; il refuse d'écraser un `atelier` qui n'est pas le sien, ou que git suit.

**Limites.** La garde arrête un geste tapé par erreur, pas un contournement délibéré : elle ne suit ni un script qui pousse, ni un alias, ni un texte passé à un shell par un heredoc ; elle ne développe pas les variables ; tout dossier qui contient `docs/memoire/` compte comme géré. Les règles de protection de branche de GitHub restent la vraie barrière.

**Données.** La mémoire reste dans le dépôt du plugin ; les leçons et la mémoire du catalogue `soon` restent sur le poste. Aucun secret ni identifiant n'y est écrit ; `forge.sh memory-check <dossier>` signale une adresse ou un secret qui s'y trouverait. La mémoire à l'usage d'un plugin généré vit en clair sur le poste ou dans le projet de son utilisateur, et son hook de reprise la rend telle quelle au contexte : aucun secret n'y est consigné — une règle de relecture, le script d'état ne refusant aucune valeur.

## Dépannage

- **« plugin-forge (garde) : refusé — … »** : le message dit la règle. Un geste qui reste à Soon (fusion, étiquette) se fait hors de Claude ; un geste sortant attend l'accord.
- **Soon a répondu « Oui » et la ligne d'accord manque** : `bash scripts/forge.sh accord-line <dossier>` affiche la ligne ; Soon la colle lui-même sous `## Accord` de `docs/memoire/PLAN.md`. Claude ne peut pas l'écrire.
- **L'accord est dit périmé** : le cadrage a changé depuis le « Oui » ; le plan est présenté de nouveau.
- **Une étape ne passe pas à « fait »** : le journal doit porter son test vu rouge, puis vert (`forge.sh run <dossier> <étape> -- <commande>`).
- **Reprendre après une coupure** : relancer le skill ; il lit `forge.sh resume <dossier>` et repart de là. Dans un dépôt géré — `docs/memoire/ETAT.md` dans le dossier de la session ou au-dessus — la session neuve a déjà reçu le point de reprise, tant que la phase n'est pas « terminé ».
- **« refusé : étape … en cours — la bascule se fait à la frontière d'étape »** : `forge.sh handoff <dossier>` ne donne une consigne qu'entre deux étapes ; un contexte neuf qui arrive au milieu d'une étape la reprend, depuis `forge.sh resume <dossier>` — ou, pour une session réveillée, depuis `forge.sh takeover <dossier>`.
- **Après `/clear`, la session ne repart pas seule** : elle a son point de reprise, et un mot de Soon suffit. `forge.sh takeover <dossier>` dit ce qui manque — la phase « travail », ou l'accord valide. Les autres causes : trois réveils déjà donnés pour la même étape ; plugin-forge ni installé ni chargé dans cette session ; la question « dossier de confiance » encore à l'écran.
- **« atelier : refusé — … »** : le message dit pourquoi — lancé depuis une session de Claude, option `-p` ou `--print`, `claude` introuvable. Rien n'a été lancé. **« atelier : lanceur du poste absent »** : `./atelier` ne trouve pas le fichier du poste, que `forge.sh atelier-install <dossier>` pose.
- **`forge.sh relay <dossier>` refuse** : le message dit ce qui manque — l'accord valide, la ligne « relais payant » du cadrage, ou `--budget`. Ajouter la ligne après l'accord le périme : le plan est présenté de nouveau.
- **`forge.sh market-open <copie>` refuse** : le message dit ce qui manque. Sans mémoire du catalogue, sans plan en mode catalogue ou sans l'accord valide de Soon sur ce plan, le catalogue ne s'ouvre pas : `forge.sh resume "$(forge.sh market-home)"` dit où en est le travail. La copie que Claude Code tient à jour sous `~/.claude/plugins/` est refusée : cloner `soonlysoul/claude-plugins` ailleurs, par défaut `$(forge.sh market-home)/claude-plugins`. Une copie ouverte par une publication se referme d'abord par `forge.sh release-close <copie>`.
- **`forge.sh market-status` dit « non vérifié »** : sur une copie superficielle (`git clone --depth`, comme celle de Claude Code), il n'essaie pas la fusion des pull requests et ne cherche pas les branches que `main` contient ; cloner le catalogue en entier. Une lecture sur GitHub qui échoue — `gh` non connecté, ou le poste hors ligne — est aussi « non vérifié », jamais « ok » ; sans `gh`, la commande refuse.
- **Après une mise à jour de Claude Code** : `/plugin-forge:reaudit`. `bash scripts/forge.sh reaudit` relance chaque sonde avec le `claude` installé, sans rien dépenser, et liste les faits « à revérifier » : ceux qu'aucune sonde ne tranche, à relire dans la documentation du jour — le travail du skill, sur demande de Soon.
- **Vérifier le plugin lui-même** : `bash tests/run-all.sh` lance sa suite, qui fabrique ses propres plugins d'essai et ne lit aucun plugin du poste ; `claude plugin validate . --strict` valide ses manifestes ; `bash scripts/forge.sh check .` liste ses écarts au modèle ; `bash scripts/forge.sh cost .` mesure son coût en contexte permanent, qui reste sous 1 000 tokens — la mesure est celle de `claude plugin details`, et elle bouge d'une version de Claude Code à l'autre pour un même texte.

## Licence

MIT.
