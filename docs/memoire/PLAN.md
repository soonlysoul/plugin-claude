# Plan — plugin-forge

## Accord

- accord : « Oui » — 2026-12-09T08:03:40Z — cadrage 9f3d2aa2444c068a997d3e351c98de65965dba03

## Étapes

### 1. Ligne d'installation dans le bloc d'installation

- but : le bloc d'installation du README du catalogue est la première suite de lignes « claude plugin install <nom>@soon --scope user » qui se suivent, le tableau la première suite de lignes « | `<nom>` | » : market_entry_readme (donc market-add et release-entry) y ajoute et y cherche la ligne ; ms_readme (market-status) signale une ligne présente seulement hors de ce bloc
- fichiers : scripts/lib/market.sh, tests/integration/test_market.sh
- test : tests/integration/test_market.sh sur un README qui porte un second bloc plus bas (migration « Depuis … » avec une ligne d'installation) : market-add doit écrire dans le premier bloc, et market-status signaler une ligne qui n'est que dans le second ; rouge aujourd'hui
- vérification : bash tests/integration/test_market.sh && bash tests/integration/test_release.sh && bash tests/run-all.sh
- commit : fix(market): ligne d'installation écrite et cherchée dans le bloc d'installation du README
- statut : à faire

## Hypothèses et risques

- hypothèse : pas de nouvelle version dans cette PR : la publication de 0.1.1 reste à /plugin-forge:release, sur demande

## Gestes sortants

- branche fix/market-install-block poussée sur soonlysoul/plugin-forge
- pull request fix/market-install-block → main sur soonlysoul/plugin-forge, corps : le plan et le bilan

## Écarts après l'accord

- 2026-12-09 : ligne d'accord inscrite par la commande que Soon a envoyée mot pour mot dans la conversation, le hook d'accord n'étant pas chargé
