# `xcode-skills export`: staging, atomic swap and state.

test_export_writes_skills_into_state_dir() {
  run_cli export --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_contains "$OUT" "Exported 2 Xcode skills from Xcode 27.2 (27B52)"
  assert_dir "$STATE/skills/xcode-alpha"
  assert_dir "$STATE/skills/xcode-beta"
  assert_missing "$STATE/skills.new"
  assert_missing "$STATE/.lock"
}

test_export_records_state() {
  run_cli export --state-dir "$STATE"
  source "$SCRIPT"
  set_state_dir "$STATE"
  assert_eq "$DEV" "$(read_state developerDir)"
  assert_eq "27B52" "$(read_state build)"
  assert_eq "27.2" "$(read_state version)"
  python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' "$STATE/state.json" || fail "state.json is not valid JSON"
}

test_export_accepts_state_dir_from_environment() {
  export XCODE_SKILLS_STATE_DIR="$STATE"
  run_cli export
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_dir "$STATE/skills/xcode-alpha"
}

test_export_requires_a_state_dir() {
  run_cli export
  assert_eq 64 "$RC"
  assert_contains "$OUT" "--state-dir"
}

test_export_replaces_previous_export() {
  run_cli export --state-dir "$STATE"
  export FAKE_SKILLS="alpha gamma"
  run_cli export --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
  assert_dir "$STATE/skills/xcode-gamma"
  assert_missing "$STATE/skills/xcode-beta"
}

test_export_refuses_while_another_export_runs() {
  mkdir -p "$STATE/.lock"
  run_cli export --state-dir "$STATE"
  assert_eq 75 "$RC"
  assert_missing "$STATE/skills"
}

test_export_breaks_a_stale_lock() {
  mkdir -p "$STATE/.lock"
  touch -t 202001010000 "$STATE/.lock"
  run_cli export --state-dir "$STATE"
  assert_eq 0 "$RC" "exit code ($OUT)"
}

test_unknown_command_is_rejected() {
  run_cli frobnicate --state-dir "$STATE"
  assert_eq 64 "$RC"
}
