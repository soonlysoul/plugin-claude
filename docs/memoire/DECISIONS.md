# Décisions — plugin-claude

Ajouts seulement. Chaque décision : date, question, choix, alternatives écartées, raison, qui a tranché, révisable ou non.

## 2026-12-07 — Quel sort pour chaque élément de plugin-plugin ?

- choix : voir `REPRISE-PLUGIN-PLUGIN.md`, élément par élément
- alternatives écartées : améliorer plugin-plugin sur place
- raison : le prompt de mission demande un successeur dans un dépôt neuf
- tranché par : Soon (successeur), Claude (détail, soumis avec le plan)
- révisable : oui

## 2026-12-07 — Quel nom porte le plugin, `plugin-claude` échouant à la validation stricte ?

- choix : `plugin-forge`
- alternatives écartées : `plugin-builder` ; garder `plugin-claude` en tolérant l'avertissement dans la suite
- raison : validation stricte verte sans exception, pour le plugin et pour la marketplace `soon` ; la plateforme peut durcir l'avertissement en erreur
- tranché par : Soon (« plugin-forge (Recommandé) », `AskUserQuestion`)
- révisable : oui, avant la première publication ; un renommage après publication coûte une désinstallation sur chaque poste

## 2026-12-07 — Où vit `LECONS.md` ?

- choix : `${XDG_DATA_HOME:-~/.local/share}/plugin-forge/LECONS.md`
- alternatives écartées : `${CLAUDE_PLUGIN_DATA}` (`~/.claude/plugins/data/<id>/`)
- raison : le dossier de données de Claude Code est supprimé à la désinstallation du dernier scope sans `--keep-data`, et son identifiant dépend de la source (`--plugin-dir` ou marketplace) ; un seul fichier doit servir toutes les sessions
- tranché par : Soon (« ~/.local/share/plugin-forge/ (Recommandé) », `AskUserQuestion`)
- révisable : oui

## 2026-12-07 — Que couvre la mise au modèle d'un plugin tiers ?

- choix : tout le modèle ; le plugin tiers modifié devient un plugin de Soon (nom `plugin-<domaine>`, dépôt `soonlysoul/`, auteur et marketplace locale de Soon), licence d'origine et attribution conservées
- alternatives écartées : n'appliquer que les règles de plateforme et laisser nom, auteur, licence et dépôt au tiers
- raison : choix de Soon ; un plugin qu'il modifie est un plugin qu'il maintient
- tranché par : Soon (« Tout le modèle », `AskUserQuestion`)
- révisable : oui

## 2026-12-07 — Où la garde refuse-t-elle une réponse pré-remplie à « Approuver le plan ? » ?

- choix : partout, même hors d'un dépôt géré
- alternatives écartées : seulement dans un dépôt géré, comme les autres questions
- raison : la session peut tourner dans le dossier parent du plugin ; la réponse à cette question devient l'accord, que le hook inscrit depuis la réponse de l'outil
- tranché par : Claude
- révisable : oui

## 2026-12-07 — Que fait le modèle de bin/, que la plateforme accepte mais qui fait échouer la validation stricte ?

- choix : le modèle range un exécutable dans scripts/ ; forge.sh add bin le refuse et le dit ; check relève un bin/ existant
- alternatives écartées : tolérer l'avertissement dans la suite ; garder bin/ dans le modèle
- raison : la validation stricte verte est une condition de fin (critère f) ; claude.ai et Cowork refusent un plugin qui porte bin/ (fait bin-warns-in-strict, 2.1.337)
- tranché par : Claude
- révisable : oui — à confirmer par Soon au bilan

## 2026-12-07 — Comment garantir qu'une session sans AskUserQuestion ne commite rien ?

- choix : la garde refuse git commit dans un dépôt géré dès que ETAT.md dit « phase : travail » sans accord valide ; forge.sh conform --commit exige le même accord ; avant le travail, les commits de mémoire restent permis
- alternatives écartées : s'en remettre à la seule consigne du skill ; refuser tout commit avant l'accord, mémoire comprise
- raison : le mode hypothèses génère sans jamais avoir d'accord : c'est le seul cas où le travail commence sans lui, et un contrôle déterministe vaut mieux qu'une consigne
- tranché par : Claude, dans le cadre du plan approuvé
- révisable : oui

## 2026-12-07 — Comment modifier un plugin déjà géré dont le plan est terminé ?

- choix : forge.sh plan-new : l'ancien plan est gardé sous docs/memoire/plans/, l'accord revient en attente, les preuves rouge-vert de l'ancien plan ne comptent plus
- alternatives écartées : ajouter des étapes au plan terminé ; réécrire PLAN.md à la main
- raison : un nouveau changement demande un nouvel accord ; sans remise à zéro, « step done 1 » passerait sur les preuves de l'ancienne étape 1
- tranché par : Claude, dans le cadre du plan approuvé
- révisable : oui

## 2026-12-08 — Où vit la mémoire d'un travail sur le catalogue soon ?

- choix : ${XDG_DATA_HOME:-~/.local/share}/plugin-forge/marketplace/docs/memoire/, en mode « catalogue » ; le plan et le bilan partent aussi dans le corps de la PR du catalogue
- alternatives écartées : docs/memoire/ versionné dans soonlysoul/claude-plugins ; sous .git/ de la copie du catalogue
- raison : le catalogue public reste sans fichier de travail, comme son README le promet ; une seule place sur le poste, comme LECONS.md ; une copie supprimée n'emporte pas la mémoire
- tranché par : Claude
- révisable : oui

## 2026-12-08 — Le tri du catalogue se fait-il sous l'accord de ce plan ?

- choix : non : ce plan livre le skill et prépare plugin-forge 0.1.0 ; le tri est le premier travail du skill marketplace, avec son propre plan et son propre accord
- alternatives écartées : tout faire sous un seul accord, catalogue compris
- raison : le catalogue ne s'ouvre que sous l'accord d'un plan de catalogue (forge.sh market-open) ; c'est aussi la preuve réelle du skill
- tranché par : Claude
- révisable : oui

## 2026-12-08 — Que faire du test de test_release.sh rouge sur ce poste ?

- choix : le corriger dans sa propre étape : trier en LC_ALL=C
- alternatives écartées : affaiblir ou retirer l'assertion
- raison : l'ordre de sort dépend de la langue du poste (fr_FR place CHANGELOG.md avant .claude-plugin/) ; le code est juste, le test ne l'est pas
- tranché par : Claude
- révisable : oui

## 2026-12-09 — Qu'est-ce qui autorise une session neuve à reprendre seule ?

- choix : l'accord de Soon inscrit dans PLAN.md (« Travail autonome jusqu'à la PR ») et la règle du parcours : une session neuve sous accord valide poursuit le travail ; le texte du réveil cite ces faits vérifiables (ligne d'accord et sa date, phase, étape, d'où vient la session) et nomme forge.sh takeover, qui les recontrôle
- alternatives écartées : une règle écrite dans CLAUDE.md ou AGENTS.md du plugin géré, comme plugin-appforge ; un accord à part pour le changement de session ; un texte de réveil en forme d'ordre
- raison : un plugin ne porte pas de CLAUDE.md (modèle) et avant l'accord seul docs/memoire/ change ; l'accord unique couvre déjà le travail autonome quelle que soit la session ; les essais de plugin-appforge montrent qu'un ordre est refusé par la session neuve et qu'un constat appuyé sur un accord enregistré est suivi
- tranché par : Claude, dans le cadre du plan approuvé
- révisable : oui — l'essai réel (étape 7) dit si ces faits suffisent

## 2026-12-09 — Quand le hook de réveil réveille-t-il ?

- choix : source clear : toujours, dès que le disque dit phase travail et accord valide ; source startup : seulement sous le lanceur (PLUGIN_FORGE_ATELIER) ; jamais pour resume, compact ni fork, ni dans un sous-agent, une session claude -p (CLAUDE_CODE_ENTRYPOINT sdk…) ou du relais (PLUGIN_FORGE_RELAY=1) ; trois réveils au plus pour un même état (numéro et statut de l'étape suivante), comptés dans .git/plugin-forge-reveil
- alternatives écartées : une note de passation écrite par la session précédente, comme plugin-appforge ; une fenêtre de fraîcheur ; un réveil à toute ouverture
- raison : Soon veut qu'un /clear suffise, à tout moment ; l'état du disque (plan approuvé, travail en cours) est la note ; ouvrir claude pour autre chose ne doit rien lancer ; le plafond évite l'emballement
- tranché par : Claude, dans le cadre du plan approuvé
- révisable : oui

## 2026-12-09 — Où vit l'état d'exécution du changement de session ?

- choix : hors de docs/memoire/ et de l'historique : le lanceur crée un dossier d'exécution (mktemp -d sous ${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}) et le donne à ses sessions par PLUGIN_FORGE_ATELIER ; forge.sh step done y note la frontière atteinte (fichier frontiere : dépôt, session, étape) et le hook Stop y pose la marque de relève (fichier releve : dépôt) ; le compteur de réveils vit dans .git/plugin-forge-reveil du dépôt géré, à côté du marqueur de publication
- alternatives écartées : des fichiers sous docs/memoire/ ; un dossier d'état par dépôt sous ~/.local/state
- raison : un état d'exécution versionné salirait chaque commit ; le dossier du lanceur lie la marque à ce lanceur-là, sans clé de chemin ; sans lanceur rien n'est écrit hors du compteur
- tranché par : Claude, dans le cadre du plan approuvé
- révisable : oui

## 2026-12-09 — Que fait une session réveillée, et qui fait l'étape ?

- choix : elle lance forge.sh takeover <dir> et fait elle-même l'étape que la consigne donne — son contexte est neuf —, la marque faite et la commite sous l'accord valide ; ensuite, sous le lanceur elle finit son tour (le lanceur ouvre la suivante), sans lanceur elle redevient la session principale et confie chaque étape suivante à un sous-agent (forge.sh handoff)
- alternatives écartées : toujours déléguer à un sous-agent ; s'arrêter à chaque frontière pour demander /clear
- raison : « un contexte, une étape » : une session neuve est un contexte neuf ; s'arrêter pour demander /clear ferait attendre Soon à chaque étape d'un travail dit autonome
- tranché par : Claude, dans le cadre du plan approuvé
- révisable : oui

## 2026-12-09 — Quelle forme prend le lanceur du poste ?

- choix : scripts/atelier.sh, en bash seul, est autonome : forge.sh atelier-install en pose une copie marquée de sa version sous ${XDG_DATA_HOME:-~/.local/share}/plugin-forge/atelier, et dans un dépôt géré un ./atelier de trois lignes qui l'appelle depuis son dossier, exclu par .git/info/exclude
- alternatives écartées : un fichier qui porte le chemin du plugin, à réécrire à chaque mise à jour ; un exécutable sous bin/
- raison : le dossier du plugin change à chaque mise à jour et bin/ fait échouer la validation stricte ; le lanceur n'a besoin que de claude : les hooks viennent du plugin installé
- tranché par : Soon (« les deux »), la forme par Claude
- révisable : oui
