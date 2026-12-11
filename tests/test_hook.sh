# `xcode-skills hook`: the SessionStart hook.

test_hook_exports_on_first_run_and_tells_the_user() {
  run_cli hook --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_eq '{"systemMessage": "xcode-skills: Exported 2 Xcode skills from Xcode 27.2 (27B52)"}' "$OUT"
  assert_link_to "$CLAUDE/xcode-alpha" "$STATE/skills/xcode-alpha"
}

test_hook_is_silent_and_skips_export_when_up_to_date() {
  run_cli hook --state-dir "$STATE"
  export FAKE_LOG="$WORK/xcrun.log"
  run_cli hook --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_eq "" "$OUT"
  assert_missing "$FAKE_LOG"
}

test_hook_re_exports_when_xcode_build_changes() {
  run_cli hook --state-dir "$STATE"
  make_xcode Xcode 27.3 27C10 >/dev/null
  run_cli hook --state-dir "$STATE"
  assert_eq '{"systemMessage": "xcode-skills: Re-exported 2 Xcode skills from Xcode 27.3 (27C10)"}' "$OUT"
}

test_hook_re_exports_when_selected_xcode_changes() {
  run_cli hook --state-dir "$STATE"
  export FAKE_XCODE_SELECT="$(make_xcode Xcode-beta 27.3 27C5)"
  run_cli hook --state-dir "$STATE"
  assert_contains "$OUT" "Re-exported 2 Xcode skills from Xcode 27.3 (27C5)"
  source "$SCRIPT"; set_state_dir "$STATE"
  assert_eq "$FAKE_XCODE_SELECT" "$(read_state developerDir)"
}

test_hook_re_exports_when_exported_files_are_missing() {
  run_cli hook --state-dir "$STATE"
  rm -rf "$STATE/skills"
  run_cli hook --state-dir "$STATE"
  assert_contains "$OUT" "Re-exported"
  assert_dir "$STATE/skills/xcode-alpha"
}

test_hook_prunes_dangling_links_when_up_to_date() {
  run_cli hook --state-dir "$STATE"
  ln -s "$HOME/.claude/plugins/data/xcode-skills-gone/skills/xcode-old" "$AGENTS/xcode-old"
  run_cli hook --state-dir "$STATE"
  assert_eq "" "$OUT"
  assert_missing "$AGENTS/xcode-old"
}

test_hook_restores_removed_links_when_up_to_date() {
  run_cli hook --state-dir "$STATE"
  rm "$CLAUDE/xcode-alpha" "$AGENTS/xcode-beta"
  export FAKE_LOG="$WORK/xcrun.log"
  run_cli hook --state-dir "$STATE"
  assert_eq "" "$OUT"
  assert_missing "$FAKE_LOG"
  assert_link_to "$CLAUDE/xcode-alpha" "$STATE/skills/xcode-alpha"
  assert_link_to "$AGENTS/xcode-beta" "$STATE/skills/xcode-beta"
}

test_hook_stays_silent_about_a_known_collision_when_up_to_date() {
  run_cli hook --state-dir "$STATE"
  rm "$CLAUDE/xcode-alpha" && mkdir "$CLAUDE/xcode-alpha"
  run_cli hook --state-dir "$STATE"
  assert_eq "" "$OUT"
  assert_dir "$CLAUDE/xcode-alpha"
}

test_hook_reports_skipped_links_with_the_export() {
  mkdir -p "$CLAUDE/xcode-alpha"
  run_cli hook --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_contains "$OUT" "Exported 2 Xcode skills from Xcode 27.2 (27B52). skipping $CLAUDE/xcode-alpha"
  python3 -I -c 'import json,sys; json.loads(sys.argv[1])' "$OUT" || fail "hook output is not valid JSON"
  assert_dir "$CLAUDE/xcode-alpha"
}

test_hook_decides_from_the_fingerprint_alone() {
  run_cli hook --state-dir "$STATE"
  assert_file "$STATE/fingerprint"
  rm "$STATE/state.json"
  export FAKE_LOG="$WORK/xcrun.log"
  run_cli hook --state-dir "$STATE"
  assert_eq "" "$OUT"
  assert_missing "$FAKE_LOG"
}

test_hook_re_exports_when_the_fingerprint_is_missing() {
  run_cli hook --state-dir "$STATE"
  rm "$STATE/fingerprint"
  run_cli hook --state-dir "$STATE"
  assert_contains "$OUT" "Re-exported"
  assert_file "$STATE/fingerprint"
}

test_hook_detects_an_update_within_the_same_second() {
  run_cli hook --state-dir "$STATE"
  make_xcode Xcode 27.3 27C10 >/dev/null
  run_cli hook --state-dir "$STATE"
  assert_contains "$OUT" "Re-exported 2 Xcode skills from Xcode 27.3 (27C10)"
}

test_hook_never_fails_and_warns_once_per_problem() {
  export FAKE_EXPORT_FAIL=1
  run_cli hook --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_contains "$OUT" '"systemMessage": "xcode-skills: xcrun agent skills export failed'
  run_cli hook --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_eq "" "$OUT"
}

test_hook_warns_again_after_a_successful_run() {
  export FAKE_EXPORT_FAIL=1
  run_cli hook --state-dir "$STATE"
  unset FAKE_EXPORT_FAIL
  run_cli hook --state-dir "$STATE"
  make_xcode Xcode 27.3 27C10 >/dev/null
  export FAKE_EXPORT_FAIL=1
  run_cli hook --state-dir "$STATE"
  assert_contains "$OUT" "export failed"
}

test_hook_without_state_dir_does_not_fail() {
  run_cli hook --state-dir ""
  assert_eq 0 "$RC"
  assert_contains "$OUT" "no plugin data directory"
}

test_hook_stays_quiet_while_another_export_runs() {
  mkdir -p "$STATE/.lock"
  run_cli hook --state-dir "$STATE"
  assert_eq 0 "$RC"
  assert_eq "" "$OUT"
}

test_hook_config_runs_the_hook_subcommand() {
  local cfg; cfg="$(cat "$REPO_DIR/hooks/hooks.json")"
  assert_contains "$cfg" '"SessionStart"'
  assert_contains "$cfg" '"matcher": "startup"'
  assert_contains "$cfg" 'bin/xcode-skills\" hook --state-dir \"${CLAUDE_PLUGIN_DATA}\"'
  python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' "$REPO_DIR/hooks/hooks.json" || fail "hooks.json is not valid JSON"
}
