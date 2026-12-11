# Resolving which Xcode to export from.

test_resolve_dev_uses_xcode_select() {
  source "$SCRIPT"
  assert_eq "$DEV" "$(resolve_dev)"
}

test_resolve_dev_prefers_override() {
  source "$SCRIPT"
  local beta; beta="$(make_xcode Xcode-beta 27.3 27C5)"
  XCODE_SKILLS_DEVELOPER_DIR="$beta/"
  export XCODE_SKILLS_DEVELOPER_DIR
  assert_eq "$beta" "$(resolve_dev)"
}

test_resolve_dev_rejects_command_line_tools() {
  source "$SCRIPT"
  mkdir -p "$WORK/CommandLineTools"
  export FAKE_XCODE_SELECT="$WORK/CommandLineTools"
  if resolve_dev 2>/dev/null; then fail "expected failure"; fi
}

test_resolve_dev_rejects_missing_xcode() {
  source "$SCRIPT"
  export FAKE_XCODE_SELECT="$WORK/Applications/Gone.app/Contents/Developer"
  if resolve_dev 2>/dev/null; then fail "expected failure"; fi
}

test_reads_build_and_version() {
  source "$SCRIPT"
  assert_eq "27B52" "$(xcode_build "$DEV")"
  assert_eq "27.2" "$(xcode_version "$DEV")"
  assert_eq "$WORK/Applications/Xcode.app" "$(xcode_app "$DEV")"
}
