#!/usr/bin/env bash
# Every component of the plugin keeps the form of the model.
. "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
. "$PLUGIN_ROOT/tests/components-form.sh"
SUITE="forme des composants"
errors=$(components_form_errors "$PLUGIN_ROOT")
if [[ -z $errors ]]; then pass "composants : aucune erreur de forme"; else fail "composants : forme" "$errors"; fi
finish
