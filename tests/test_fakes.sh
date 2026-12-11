# Sanity checks for the test doubles themselves.

test_fake_xcrun_exports_placeholder_skills() {
  local out="$WORK/out"
  xcrun agent skills export --output-dir "$out" >/dev/null
  assert_file "$out/alpha/SKILL.md"
  assert_file "$out/beta/scripts/tool.sh"
}

test_fake_xcode_select_prints_active_developer_dir() {
  assert_eq "$DEV" "$(xcode-select -p)"
}
