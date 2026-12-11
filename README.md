# xcode-skills-sync

A Claude Code plugin that exports the agent skills bundled with Xcode 27 (SwiftUI, App Intents,
xctrace, Swift Testing, …) into your projects with Xcode's own `xcrun agent skills export`, and
exports them again whenever Xcode is updated or you switch to another Xcode. Claude Code and other
agents that read a project's `.agents/skills` can then use them.

The skills are **project-scoped**: each adds a few hundred tokens to every session, so they only
appear in projects where you enable the plugin.

![Installing the plugin, the first export from Xcode 27.0, and the automatic re-export after updating to Xcode 27.2](demo/xcode-skills.gif)

Why it exists and how it was built:
[Auto-sync Xcode's agent skills to Claude Code](https://markoengelman.com/auto-sync-xcodes-agent-skills-to-claude-code/).

## Requirements

macOS with **Xcode 27 or later** (the version that provides `xcrun agent`). No other dependencies.

## Install

Add the marketplace once:

```sh
claude plugin marketplace add markoengelman/xcode-skills-sync
```

Then, **inside each Apple project** that should have the skills:

```sh
cd ~/Developer/MyApp
claude plugin install xcode-skills@xcode-skills-sync --scope local
```

Use `--scope project` instead to enable it for a team project (each teammate still runs the
install once). Avoid `--scope user`, the default: it would link the skills into every project.

Start a new Claude Code session in the project. The first session prints:

```
xcode-skills: Exported 11 Xcode skills from Xcode 27.2 (27B52)
```

and the skills show up as `xcode-swiftui-specialist`, `xcode-xctrace`, `xcode-modernize-tests`, …
If they don't appear in that first session, run `/reload-skills`.

### Keep the links out of git

The links point into your own home folder, so they shouldn't be committed. Add this to the
project's `.gitignore` (or to `.git/info/exclude` if you'd rather not touch the shared one):

```gitignore
.claude/skills/xcode-*
.agents/skills/xcode-*
```

## How it works

```
xcrun agent skills export ──► ~/.claude/plugins/data/…/skills/xcode-<name>/   (real files, one copy)
                                         ▲                         ▲
              <project>/.agents/skills/xcode-<name>   <project>/.claude/skills/xcode-<name>   (symlinks)
```

- **When:** a `SessionStart` hook runs in every project where the plugin is enabled. It compares
  the selected Xcode (`xcode-select -p`) with the one the last export came from. If nothing
  changed, it only creates or repairs the project's links and prints nothing. If Xcode was updated
  or switched, it exports again and prints one line.
- **What:** exactly the skills Xcode's own exporter produces, with an `xcode-` prefix on the folder
  name and the `name:` field so they don't clash with other skills.
- **Where:** the real files live once in the plugin's data directory, shared by all your projects.
  Each project's `.claude/skills` and `.agents/skills` only contain symlinks.
- **Safe:** entries the plugin didn't create are never touched; a skill whose name is already taken
  is skipped. If the export fails, the previous one is kept and you see a warning once.

## Commands

Inside Claude Code (plugin commands are namespaced as `/<plugin>:<command>`):

| Command | What it does |
|---|---|
| `/xcode-skills:xcode-skills` or `/xcode-skills:xcode-skills status` | Source Xcode, last export, and the state of this project's links |
| `/xcode-skills:xcode-skills export` | Export now, even if nothing changed |
| `/xcode-skills:xcode-skills clean` | Remove this project's links and the exported skills |

In `status`, every link should be `ok`. Other states are fixed at the next session, except
`foreign`: something else with that name already exists, and it is left untouched.

To export from a different Xcode than the selected one, set
`XCODE_SKILLS_DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer`.

The same script runs from a shell (`bin/xcode-skills --help`). Point it at the plugin's data with
`XCODE_SKILLS_STATE_DIR=~/.claude/plugins/data/xcode-skills-xcode-skills-sync`.

## Remove from a project

Run `/xcode-skills:xcode-skills clean` in the project first, then:

```sh
claude plugin uninstall xcode-skills@xcode-skills-sync --scope local   # or --scope project
```

`clean` on its own isn't permanent: the next session exports again wherever the plugin is still
enabled. If you uninstalled without running `clean`, remove the leftover links with
`bin/xcode-skills clean --project-dir <project>`.

## Development

```sh
tests/run.sh            # all tests
tests/run.sh hook       # tests whose name contains "hook"
```

Tests run against fake `xcrun` / `xcode-select` binaries in `tests/fake-bin` and a fresh temporary
`HOME` and project per test.

Design notes: [TDR.md](TDR.md) (technical design) and [ADR.md](ADR.md) (decisions and the
alternatives that were rejected).

## License

[MIT](LICENSE). The exported skills themselves are Apple's and come from your installed Xcode.
