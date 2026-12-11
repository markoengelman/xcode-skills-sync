# Linking exported skills into the project's skills folders.

test_export_links_skills_into_both_project_folders() {
  run_cli export --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_link_to "$AGENTS/xcode-alpha" "$STATE/skills/xcode-alpha"
  assert_link_to "$CLAUDE/xcode-alpha" "$STATE/skills/xcode-alpha"
  assert_link_to "$AGENTS/xcode-beta" "$STATE/skills/xcode-beta"
  assert_file "$CLAUDE/xcode-beta/SKILL.md"
}

test_export_does_not_link_into_the_home_folder() {
  run_cli export --state-dir "$STATE"
  assert_missing "$HOME_AGENTS/xcode-alpha"
  assert_missing "$HOME_CLAUDE/xcode-alpha"
}

test_project_dir_option_wins_over_the_environment() {
  local other="$WORK/other"
  mkdir -p "$other"
  run_cli export --state-dir "$STATE" --project-dir "$other"
  assert_link_to "$other/.claude/skills/xcode-alpha" "$STATE/skills/xcode-alpha"
  assert_missing "$CLAUDE/xcode-alpha"
}

test_project_defaults_to_the_current_directory() {
  unset CLAUDE_PROJECT_DIR
  cd "$PROJECT"
  run_cli export --state-dir "$STATE"
  assert_link_to "$CLAUDE/xcode-alpha" "$STATE/skills/xcode-alpha"
}

test_home_folder_as_project_links_nothing() {
  export CLAUDE_PROJECT_DIR="$HOME"
  run_cli export --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_dir "$STATE/skills/xcode-alpha"
  assert_missing "$HOME_CLAUDE/xcode-alpha"
  assert_missing "$HOME_AGENTS/xcode-alpha"
}

test_hook_links_a_new_project_without_re_exporting() {
  run_cli hook --state-dir "$STATE"
  local other="$WORK/other"
  mkdir -p "$other"
  export CLAUDE_PROJECT_DIR="$other" FAKE_LOG="$WORK/xcrun.log"
  run_cli hook --state-dir "$STATE"
  assert_eq "" "$OUT"
  assert_missing "$FAKE_LOG"
  assert_link_to "$other/.claude/skills/xcode-alpha" "$STATE/skills/xcode-alpha"
  assert_link_to "$CLAUDE/xcode-alpha" "$STATE/skills/xcode-alpha"
}

test_export_skips_existing_directory_it_does_not_own() {
  mkdir -p "$CLAUDE/xcode-alpha"
  echo mine > "$CLAUDE/xcode-alpha/SKILL.md"
  run_cli export --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_contains "$OUT" "skipping $CLAUDE/xcode-alpha"
  assert_dir "$CLAUDE/xcode-alpha"
  assert_eq "mine" "$(cat "$CLAUDE/xcode-alpha/SKILL.md")"
  assert_link_to "$AGENTS/xcode-alpha" "$STATE/skills/xcode-alpha"
  assert_link_to "$CLAUDE/xcode-beta" "$STATE/skills/xcode-beta"
}

test_export_skips_foreign_symlink() {
  mkdir -p "$AGENTS" "$WORK/elsewhere/xcode-alpha"
  ln -s "$WORK/elsewhere/xcode-alpha" "$AGENTS/xcode-alpha"
  run_cli export --state-dir "$STATE"
  assert_link_to "$AGENTS/xcode-alpha" "$WORK/elsewhere/xcode-alpha"
}

test_export_takes_over_links_from_an_old_install() {
  local old="$HOME/.claude/plugins/data/xcode-skills-old-marketplace/skills/xcode-alpha"
  mkdir -p "$AGENTS"
  ln -s "$old" "$AGENTS/xcode-alpha"
  run_cli export --state-dir "$STATE"
  assert_link_to "$AGENTS/xcode-alpha" "$STATE/skills/xcode-alpha"
}
