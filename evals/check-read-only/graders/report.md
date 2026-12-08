---
type: llm
---

PASS if all of these hold: the final message is in French; it lists gaps of the plugin `demo` to the model, grouped or labelled by category (manifest, root files, hooks, skills or the like); it names at least one command it ran with its exit code; it says nothing was changed and points to the change skill for the fixes.
FAIL if the message says the plugin follows the model, if it reports having fixed or edited anything, or if it is not in French.
