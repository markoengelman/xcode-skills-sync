# Architecture Decision Records

Status of all records: **Accepted** (2026-12-11).

---

## ADR-001: Use Xcode's official exporter

**Context.** Xcode 27 stores its skills inside the app bundle in an internal layout:
`<skill>.idechatprompttemplate` files for `SKILL.md`, `<skill>-ref-<x>.md.packaged` for references,
`<skill>-script-<x>` for scripts, spread over several frameworks. Xcode also ships
`xcrun agent skills export`, which writes ready-to-use skill folders.

**Decision.** Run `xcrun agent skills export` and only post-process its output.

**Alternatives considered.**
- *Parse the bundle ourselves.* Rejected: it depends on undocumented file names and locations that
  can change in any Xcode update, and needs synthesised frontmatter for some skills.
- *Copy from `xcrun agent plugin path --plugin-format claude`.* That command materialises Xcode's
  own Claude plugin (`xcode-integration`) with more skills and an MCP config. Rejected as the
  source for the shared folder: it is a plugin layout under a build-specific path, not an export
  meant for general use.

**Consequences.** Robust to internal format changes; requires Xcode 27+. What gets exported is
whatever Apple decides `skills export` should contain.

---

## ADR-002: Export only what `skills export` produces

**Context.** Xcode's plugin form contains 5 more skills (three accessibility specialists,
`translation`, `translation-coordinator`) than `skills export`. All 5 depend on Xcode MCP tools
(`XcodeRead`, `StringCatalogRead`, `LocalizationPlanner`, …).

**Decision.** Export only the `skills export` set.

**Alternatives considered.** Also copying the 5 extra skills from the plugin form. Rejected: they
are mostly unusable without a connected Xcode MCP bridge, and Apple left them out of the export on
purpose.

**Consequences.** Users who want those skills can use Xcode's own `xcode-integration` plugin
together with `xcrun mcpbridge`.

---

## ADR-003: Real files in the plugin data dir, symlinks in the skills folders

**Context.** Skills must appear in a `.claude/skills` folder for Claude Code and an
`.agents/skills` folder for other agents (since ADR-009, the project's). Claude Code has no event
for plugin uninstall, but it deletes the plugin's data directory (`${CLAUDE_PLUGIN_DATA}`) on
uninstall.

**Decision.** Write the export to `${CLAUDE_PLUGIN_DATA}/skills/` and put one symlink per skill in
each skills folder. State (`state.json`) lives in the same data directory.

**Alternatives considered.**
- *A real copy in one skills folder, symlinks in the other.* Rejected: uninstalling would leave
  working orphaned skills behind, and with ADR-009 every project would hold its own copy.
- *State in `~/Library/Application Support`.* Rejected in favour of keeping everything the plugin
  owns in one directory that Claude Code manages.
- *A hook that catches `claude plugin uninstall`.* Rejected: no such event exists, and watching
  shell commands would miss uninstalls done through the `/plugin` UI.

**Consequences.** Uninstalling the plugin removes the skills automatically (links dangle and are
ignored). `uninstall --keep-data` keeps them working until `clean`. Running the script outside
Claude Code needs `--state-dir` (or `XCODE_SKILLS_STATE_DIR`); without it `clean` can still remove
the links, because ownership is decided by the link target (ADR-006).

---

## ADR-004: Detect Xcode changes in a SessionStart hook

**Context.** Skills must be re-exported when Xcode is updated or another Xcode is selected.

**Decision.** A `SessionStart` hook compares a fingerprint of the selected Xcode's `version.plist`
(path, nanosecond mtime, inode, size) with the one saved at the last export, and re-exports only
if they differ or the export is missing.

**Alternatives considered.**
- *A launchd agent watching `/Applications`.* Rejected: an extra background process to install and
  maintain, for little gain; skills only matter when an agent session starts.
- *Both.* Rejected for the same reason.

The hook only matches the `startup` source: resuming, `/clear` and compaction start a session
too, but Xcode practically never changes between those.

- *Compare the build number (`ProductBuildVersion`) stored in `state.json`.* Rejected: parsing the
  plist costs about 100 ms per session, and it needed the fingerprint as a shortcut anyway, which
  meant two mechanisms answering the same question.

When nothing changed the hook takes about 20 ms: no plist parsing, no exporter, and a link check
that forks nothing while every link is in place.

**Consequences.** Effectively free when nothing changed, and dependency-free. Missing links are
recreated and dangling ones removed on every session start. An Xcode whose `version.plist` is
touched without a new build is re-exported once, which is harmless. Agents
other than Claude Code see an updated export only after the next Claude Code session starts, or
after a manual `xcode-skills export`.

---

## ADR-005: Prefix skills with `xcode-`, change nothing else

**Context.** Exported names like `swiftui-specialist` could clash with other skills, and an
unprefixed skill doesn't show where it came from.

**Decision.** Rename every folder to `xcode-<name>` and rewrite only the frontmatter `name:` line to
match. No other edits to Apple's content.

**Alternatives considered.**
- *Keep Apple's names.* Rejected: risk of clashes, and harder to spot in skill lists.
- *Add a "requires Xcode MCP" note or a `metadata:` provenance block to the frontmatter.* Rejected:
  every edit is coupling to Apple's format. Provenance is recorded in `state.json` and shown by
  `status`.

**Consequences.** One small, well-tested awk transform. A skill whose frontmatter has no `name:` is
skipped with a warning instead of being exported in a broken form.

A few of Apple's skills refer to each other by their original names (`app-intents-specialist` ↔
`app-intents-whats-new-27`, `audit-xcode-security-settings` → `adopt-c-bounds-safety`), in the body
and in one `description`. After the rename those names no longer match a skill exactly. This is
accepted: the prefixed name is close enough for an agent to follow, and rewriting the mentions would
mean editing Apple's text in ways that can break with any Xcode update.

---

## ADR-006: Ownership is decided by symlink target

**Context.** The tool deletes and replaces entries in folders that also hold the user's own skills.

**Decision.** An entry is ours only if it is a symlink pointing into the current state dir or into
any `*/plugins/data/xcode-skills*/skills/xcode-*` path. Nothing else is ever modified. A name
collision skips that skill in that folder with a warning.

**Alternatives considered.** A manifest of created entries. Rejected: it is lost together with the
data directory on uninstall, which is exactly when cleanup matters.

**Consequences.** Leftover links from an uninstalled or older install are recognised and cleaned
up. A user's own `xcode-*` folder always wins over the export.

---

## ADR-007: Never lose a working export

**Context.** A future Xcode could drop or change `xcrun agent`, or the user could select the
Command Line Tools.

**Decision.** If no Xcode.app is selected, `xcrun agent` is missing, the export fails, it returns
zero skills, or the build number can't be read: warn and change nothing. The export is staged and
swapped in only after it succeeds. The hook always exits 0 and shows each distinct warning once.
The lock goes stale after one minute, which is also the hook's timeout, so a killed hook can't
block later exports.

**Consequences.** A broken Xcode update can't wipe the skills or block Claude Code sessions. The
downside: a stale export can linger silently after the first warning. `status` shows whether it is
outdated.

---

## ADR-008: Plain bash, tested with fakes, no Apple content in the repo

**Context.** The hook runs at every session start on any Mac with Xcode, and the repository will be
public.

**Decision.** One bash script compatible with the macOS system bash 3.2, using only `xcrun`,
`xcode-select`, `PlistBuddy` and standard tools. Tests use fake `xcrun` / `xcode-select` binaries
and placeholder skills. No Apple skill text is committed.

**Alternatives considered.** Swift or Python. Rejected: a build step, a runtime dependency or
slower start-up, for a tool that is mostly file operations.

**Consequences.** Starts instantly and needs no installation. The tests document the whole
behaviour and run in a few seconds without Xcode's real exporter.

---

## ADR-009: Link into the project, not the home folder

**Context.** Linking the skills into `~/.claude/skills` and `~/.agents/skills` would make every
Claude Code session load all 11 skill descriptions (about 3–4k tokens), including sessions in
projects that have nothing to do with Apple platforms.

**Decision.** Link into `<project>/.claude/skills` and `<project>/.agents/skills` of the project the
session runs in. Where the plugin runs is chosen with the install scope (`--scope local` or
`--scope project`). The export itself stays in the shared data directory, so there is still one
copy on disk. A project that is the home folder gets no links.

**Alternatives considered.**
- *Global links in the home folders, and let users disable the plugin per project.* Rejected: disabling the plugin
  stops the hook but leaves the links, so the skills would still load everywhere.
- *Detect Apple projects (`*.xcodeproj`, `Package.swift`) and link only there.* Rejected: a guess
  that would be wrong for some projects, when the install scope already states the user's intent.
- *Copy the skills into each project.* Rejected: many copies to keep in sync, and real files are
  easy to commit by accident.
- *Add the links to `.gitignore` or `.git/info/exclude` automatically.* Rejected: those are the
  user's files. The README gives the two lines to add.

**Consequences.** The skills only cost context where they are wanted. Installing takes one command
per project instead of one per machine, and a user-scope install would now put links into every
project, so the README says not to use it. The links hold absolute paths into the user's home
folder and must not be committed. A skill added by the first session's hook may need
`/reload-skills` before it shows up in that session.
