# Removing links to skills that are no longer exported.

test_export_prunes_links_to_dropped_skills() {
  run_cli export --state-dir "$STATE"
  export FAKE_SKILLS="alpha"
  run_cli export --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_missing "$AGENTS/xcode-beta"
  assert_missing "$CLAUDE/xcode-beta"
  assert_link_to "$CLAUDE/xcode-alpha" "$STATE/skills/xcode-alpha"
}

test_export_prunes_dangling_links_from_an_uninstalled_copy() {
  mkdir -p "$CLAUDE"
  ln -s "$HOME/.claude/plugins/data/xcode-skills-gone/skills/xcode-old" "$CLAUDE/xcode-old"
  run_cli export --state-dir "$STATE"
  assert_missing "$CLAUDE/xcode-old"
}

test_export_prunes_stale_links_into_a_kept_data_dir() {
  local kept="$HOME/.claude/plugins/data/xcode-skills-kept/skills/xcode-old"
  mkdir -p "$kept" "$CLAUDE"
  ln -s "$kept" "$CLAUDE/xcode-old"
  run_cli export --state-dir "$STATE"
  assert_missing "$CLAUDE/xcode-old"
}

test_prune_leaves_foreign_links_alone() {
  mkdir -p "$CLAUDE"
  ln -s "$WORK/nowhere/xcode-mine" "$CLAUDE/xcode-mine"
  run_cli export --state-dir "$STATE"
  [[ -L "$CLAUDE/xcode-mine" ]] || fail "foreign dangling link was removed"
}
