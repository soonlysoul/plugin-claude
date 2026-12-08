#!/usr/bin/env bash
# The plugin's own memory, docs/memoire/, keeps its form.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/memory-form.sh"
SUITE="forme de la mémoire"
errors=$(memory_form_errors "$PLUGIN_ROOT")
if [[ -z $errors ]]; then pass "docs/memoire/ : aucune erreur de forme"; else fail "docs/memoire/ : forme" "$errors"; fi
finish
