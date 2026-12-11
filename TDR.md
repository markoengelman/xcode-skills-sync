# Technical Design: xcode-skills-sync

## Goal

Make the agent skills bundled with Xcode available in the projects the plugin is enabled in
(`<project>/.claude/skills`, `<project>/.agents/skills`) and keep them in sync with the selected
Xcode, with no manual steps after installing the plugin in a project.

## Components

| Path | Role |
|---|---|
| `bin/xcode-skills` | The whole implementation. Subcommands: `export`, `status`, `clean`, `hook`. Bash 3.2 compatible (macOS system bash), no dependencies beyond `xcrun`, `xcode-select` and `PlistBuddy`. |
| `hooks/hooks.json` | `SessionStart` (matcher `startup`, so not on resume, `/clear` or compaction) → `bin/xcode-skills hook --state-dir "${CLAUDE_PLUGIN_DATA}"` |
| `commands/xcode-skills.md` | `/xcode-skills:xcode-skills [status\|export\|clean]`, runs the script and relays its output |
| `.claude-plugin/` | Plugin manifest and the `xcode-skills-sync` marketplace pointing at this repo |
| `tests/` | Plain-bash runner, fake `xcrun` and `xcode-select`, fixture Xcode bundles built per test |

## Inputs

- **Selected Xcode:** `XCODE_SKILLS_DEVELOPER_DIR`, or else `xcode-select -p`. It must be an
  `*.app/Contents/Developer` path; the Command Line Tools are rejected.
- **Build identity:** `Contents/version.plist` → `ProductBuildVersion` (e.g. `27B52`), and
  `Contents/Info.plist` → `CFBundleShortVersionString` (e.g. `27.2`) for display.
- **Exporter:** `DEVELOPER_DIR=<dev> xcrun agent skills export --output-dir <dir> --replace-existing`.

## State directory

`${CLAUDE_PLUGIN_DATA}` (`~/.claude/plugins/data/xcode-skills-<marketplace>/`):

```
skills/xcode-<name>/      current export (real files)
skills.new/               staging during an export (transient)
state.json                what the last successful export came from (shown by `status`)
fingerprint               "<dev>|<mtime ns>:<inode>:<size>" of version.plist; decides "Xcode changed"
last-warning              last warning shown by the hook (de-duplication)
.lock/                    held while exporting or cleaning
```

`state.json`:

```json
{
  "developerDir": "/Applications/Xcode.app/Contents/Developer",
  "version": "27.2",
  "build": "27B52",
  "exportedAt": "2026-12-11T07:25:24Z"
}
```

It is written by the script in a fixed layout (one key per line) and read with `sed`, so no JSON
tool is needed. It is display data only: the exported skills are whatever is in `skills/`, and
whether the export is current is decided by `fingerprint`.

## Export flow

1. Resolve the developer dir and read the build number. On failure: warn and stop.
2. Take the lock (`mkdir .lock`). A lock older than one minute is treated as stale and broken.
3. `rm -rf skills.new`, then run the exporter into `skills.new`. Before Xcode 27 there is no
   `xcrun agent`, so this is where an old Xcode fails.
4. Post-process every exported folder: rewrite the first `name:` line in the YAML frontmatter to
   `xcode-<name>` (awk, frontmatter only, permissions preserved) and rename the folder to match.
   An existing `xcode-` prefix is not doubled. A skill with no frontmatter `name:`, or whose
   prefixed name is exported as well, is dropped with a warning.
5. If no skills are left: warn, delete the staging folder, stop. The previous export stays.
6. Swap: delete `skills`, rename `skills.new` → `skills`. The symlink targets
   (`<state>/skills/xcode-<name>`) don't change across the swap, so links never point at a
   half-written folder.
7. Write `state.json` and `fingerprint`.
8. Link every skill into the project's target folders (see the ownership rule below).
9. Prune links of ours in the project that are dangling or whose skill is no longer exported.
10. Release the lock.

## Project and target folders

The project is `--project-dir`, else `CLAUDE_PROJECT_DIR` (set by Claude Code for hooks), else the
current directory. The slash command passes `${CLAUDE_PROJECT_DIR}` explicitly. Target folders are
`<project>/.agents/skills` and `<project>/.claude/skills`.

If the project is the home folder, there are no target folders: linking there would put the skills
in `~/.claude/skills` and make them global again.

The export in the data directory is shared by every project, because `${CLAUDE_PLUGIN_DATA}` does
not depend on the project or the install scope. Exporting from one project changes the files all
projects link to, but not the link paths, so other projects keep working. A project only gets new
or repaired links at its own next session.

The plugin does not decide where it runs: that is the install scope. With `--scope local` or
`--scope project` the hook runs only in that project. With `--scope user` it runs, and links, in
every project, which the README advises against.

## Ownership rule

An entry in a target folder belongs to xcode-skills if and only if it is a **symlink** whose target
is either

- `<current state dir>/skills/xcode-*`, or
- `*/plugins/data/xcode-skills*/skills/xcode-*` (any install of this plugin, including an
  uninstalled one or one from another marketplace).

Anything else (real folders, files, other symlinks) is never modified or removed. If such an entry
has the name of a skill being exported, that skill is skipped in that folder with a warning.

## Hook flow

```
set state dir ── fails ──► systemMessage "no plugin data directory", exit 0
      │
skills/ + fingerprint exist and match the selected Xcode?
      ├─ yes ──► recreate missing links, prune dangling ones, silent, exit 0 (~20 ms)
      │ no / Xcode missing
do_export
  ├─ ok          ──► systemMessage "Exported|Re-exported N Xcode skills from Xcode V (B)",
  │                  followed by any skipped skills or links
  ├─ lock busy   ──► silent (another session is exporting)
  └─ other error ──► systemMessage <warning>, only if it differs from last-warning
exit 0 always
```

The fingerprint is the only thing that decides whether to export. Any Xcode update rewrites
`version.plist` (new mtime/inode), and switching Xcode changes the path, so either one triggers a
re-export at the next session start, as does a deleted `skills/` or `fingerprint`. The fingerprint
is written after every successful export and removed by `clean`.

When nothing changed, the hook reads no plist and runs no exporter. The link check uses shell
built-ins only and forks nothing while every link is in place, so removed links come back at the
next session at almost no cost. Name collisions are not reported on this path; they are reported
once, with the export line, and always by `status`.

Messages go through the hook's JSON `systemMessage` so the user sees them; nothing is added to the
model's context.

## Uninstall behaviour

Claude Code has no plugin uninstall hook. Uninstalling from one project leaves that project's links
in place, still pointing at the shared export; `clean` in that project first removes them.
Uninstalling from the last scope deletes the data directory, which leaves every remaining link of
ours dangling. Agents skip dangling links, so the skills disappear at once. Leftover links are
removed by `clean --project-dir <project>` (which needs no state directory for that), or by the
next hook run in that project after a reinstall (they match the ownership rule).

## Failure modes

| Situation | Behaviour |
|---|---|
| `xcode-select` points at the Command Line Tools / Xcode deleted | Warn, keep the previous export |
| Xcode older than 27 (no `xcrun agent`) | Warn, keep the previous export |
| Exporter exits non-zero | Warn with its output, keep the previous export |
| Exporter produces 0 skills (e.g. format change) | Warn, keep the previous export |
| `version.plist` unreadable | Warn, keep the previous export (PlistBuddy is never run on a missing file, because it would create it) |
| Two sessions start at once | Second one sees the lock and stays silent |
| Crash mid-export | Staging is discarded on the next run; a stale lock is broken after 1 minute (the hook's timeout) |
| Name collision with a user's own skill | That skill is skipped in that folder; reported with the export line and as `foreign` by `status` |

## Testing

`tests/run.sh` runs every `test_*` function in a subshell with a fresh temporary `HOME`, fixture
Xcode bundles (only the two plists) and `tests/fake-bin` first on `PATH`. The fake `xcrun` writes
placeholder skills and is controlled with `FAKE_SKILLS`, `FAKE_NO_AGENT`, `FAKE_EXPORT_FAIL` and
`FAKE_LOG`. Functions are unit-tested by sourcing the script (`main` only runs when executed), and
commands are tested end to end through the CLI.

Manual verification against a real Xcode: install the plugin, start a session (expect the export
line), start another (expect silence), delete `fingerprint` (expect "Re-exported"),
uninstall (expect dangling links), reinstall and start a session (expect them cleaned).

## Releasing

Bump `version` in `.claude-plugin/plugin.json` with every change that should reach installed
copies. Claude Code caches a plugin per version and does not update while it stays the same.
