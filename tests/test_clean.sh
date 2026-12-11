# `xcode-skills clean`.

test_clean_removes_links_and_exported_files() {
  run_cli export --state-dir "$STATE"
  run_cli clean --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_contains "$OUT" "Removed 4 links"
  assert_missing "$AGENTS/xcode-alpha"
  assert_missing "$CLAUDE/xcode-beta"
  assert_missing "$STATE/skills"
  assert_missing "$STATE/state.json"
  assert_missing "$STATE/fingerprint"
}

test_clean_without_state_dir_removes_only_links() {
  run_cli export --state-dir "$STATE"
  run_cli clean
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_contains "$OUT" "Removed 4 links (pass --state-dir"
  assert_not_contains "$OUT" "exported Xcode skills"
  assert_missing "$CLAUDE/xcode-alpha"
  assert_dir "$STATE/skills/xcode-alpha"
}

test_clean_removes_dangling_links_without_state_dir() {
  mkdir -p "$CLAUDE"
  ln -s "$HOME/.claude/plugins/data/xcode-skills-gone/skills/xcode-old" "$CLAUDE/xcode-old"
  run_cli clean
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_missing "$CLAUDE/xcode-old"
}

test_clean_leaves_foreign_entries_alone() {
  run_cli export --state-dir "$STATE"
  mkdir -p "$WORK/mine"
  ln -s "$WORK/mine" "$AGENTS/xcode-mine"
  mkdir "$CLAUDE/xcode-real"
  run_cli clean --state-dir "$STATE"
  assert_link_to "$AGENTS/xcode-mine" "$WORK/mine"
  assert_dir "$CLAUDE/xcode-real"
}

test_clean_with_nothing_exported() {
  run_cli clean
  assert_eq 0 "$RC"
  assert_contains "$OUT" "Removed 0 links"
}
