---
description: Show, re-export or remove this project's skills exported from Xcode (status | export | clean)
argument-hint: "[status|export|clean]"
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/bin/xcode-skills:*)
disable-model-invocation: true
---

Output of `xcode-skills $ARGUMENTS`:

!`"${CLAUDE_PLUGIN_ROOT}/bin/xcode-skills" $ARGUMENTS --state-dir "${CLAUDE_PLUGIN_DATA}" --project-dir "${CLAUDE_PROJECT_DIR}"`

Relay this result to the user in a few lines; don't run anything else.
If a link is reported as `foreign`, explain that an existing entry with the
same name in that folder blocked it and was left untouched. After `clean`,
mention that the SessionStart hook exports the skills again next session
unless the plugin is uninstalled or disabled for this project.
