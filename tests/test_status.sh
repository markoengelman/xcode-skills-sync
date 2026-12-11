# `xcode-skills status`: read-only report.

test_status_reports_up_to_date_export_and_links() {
  run_cli export --state-dir "$STATE"
  run_cli status --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_contains "$OUT" "Xcode:       $WORK/Applications/Xcode.app (27.2, build 27B52)"
  assert_contains "$OUT" "Xcode 27.2 (27B52) at "
  assert_contains "$OUT" "up to date"
  assert_contains "$OUT" "Project:     $PROJECT"
  assert_contains "$OUT" "Skills:      2"
  assert_contains "$OUT" ".agents/skills: ok .claude/skills: ok"
}

test_status_reports_outdated_export() {
  run_cli export --state-dir "$STATE"
  make_xcode Xcode 27.3 27C10 >/dev/null
  run_cli status --state-dir "$STATE"
  assert_contains "$OUT" "outdated"
}

test_status_without_state_dir_asks_for_it() {
  run_cli export --state-dir "$STATE"
  run_cli status
  assert_eq 0 "$RC"
  assert_contains "$OUT" "Last export: unknown (pass --state-dir"
}

test_status_without_export() {
  run_cli status --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_contains "$OUT" "Last export: none yet"
  assert_missing "$STATE"
}

test_status_is_the_default_command() {
  run_cli
  assert_eq 0 "$RC"
  assert_contains "$OUT" "Last export:"
}

test_status_flags_missing_and_foreign_links() {
  run_cli export --state-dir "$STATE"
  rm "$AGENTS/xcode-alpha"
  rm "$CLAUDE/xcode-beta" && mkdir "$CLAUDE/xcode-beta"
  run_cli status --state-dir "$STATE"
  assert_contains "$OUT" ".agents/skills: missing"
  assert_contains "$OUT" ".claude/skills: foreign"
}

test_status_in_the_home_folder_says_nothing_is_linked() {
  run_cli export --state-dir "$STATE"
  export CLAUDE_PROJECT_DIR="$HOME"
  run_cli status --state-dir "$STATE"
  assert_contains "$OUT" "is the home folder; skills are not linked here"
  assert_not_contains "$OUT" "xcode-alpha"
}

test_status_without_xcode() {
  mkdir -p "$WORK/CommandLineTools"
  export FAKE_XCODE_SELECT="$WORK/CommandLineTools"
  run_cli status
  assert_eq 0 "$RC"
  assert_contains "$OUT" "Xcode:       not found"
}
