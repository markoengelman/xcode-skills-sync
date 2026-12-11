# A failed export must never remove or change the previous export.

# Exports once, then asserts the export and its links survive a failing run.
assert_failed_export_keeps_previous() {
  assert_eq 1 "$RC" "exit code ($OUT)"
  assert_dir "$STATE/skills/xcode-alpha"
  assert_dir "$STATE/skills/xcode-beta"
  assert_link_to "$CLAUDE/xcode-alpha" "$STATE/skills/xcode-alpha"
  assert_link_to "$AGENTS/xcode-beta" "$STATE/skills/xcode-beta"
  assert_missing "$STATE/skills.new"
  assert_missing "$STATE/.lock"
  source "$SCRIPT"; set_state_dir "$STATE"
  assert_eq "27B52" "$(read_state build)"
}

test_no_xcode_app_keeps_previous_export() {
  run_cli export --state-dir "$STATE"
  mkdir -p "$WORK/CommandLineTools"
  export FAKE_XCODE_SELECT="$WORK/CommandLineTools"
  run_cli export --state-dir "$STATE"
  assert_contains "$OUT" "not an Xcode.app"
  assert_failed_export_keeps_previous
}

test_xcode_without_agent_tool_keeps_previous_export() {
  run_cli export --state-dir "$STATE"
  export FAKE_XCODE_SELECT="$(make_xcode Xcode-26 26.4 17E100)" FAKE_NO_AGENT=1
  run_cli export --state-dir "$STATE"
  assert_contains "$OUT" "Xcode 27 or later"
  assert_failed_export_keeps_previous
}

test_failing_exporter_keeps_previous_export() {
  run_cli export --state-dir "$STATE"
  export FAKE_EXPORT_FAIL=1
  run_cli export --state-dir "$STATE"
  assert_contains "$OUT" "export failed"
  assert_failed_export_keeps_previous
}

test_empty_export_keeps_previous_export() {
  run_cli export --state-dir "$STATE"
  export FAKE_SKILLS=""
  run_cli export --state-dir "$STATE"
  assert_contains "$OUT" "exported no skills"
  assert_failed_export_keeps_previous
}

test_unreadable_build_number_keeps_previous_export() {
  run_cli export --state-dir "$STATE"
  rm "$WORK/Applications/Xcode.app/Contents/version.plist"
  run_cli export --state-dir "$STATE"
  assert_contains "$OUT" "build number"
  assert_failed_export_keeps_previous
}
