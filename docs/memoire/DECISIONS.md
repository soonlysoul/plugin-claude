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
