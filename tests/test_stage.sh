# Exporting into a staging directory and post-processing names.

test_stage_export_prefixes_skills_and_rewrites_name() {
  source "$SCRIPT"
  stage_export "$DEV" "$WORK/staging" 2>/dev/null || fail "stage_export failed"
  assert_eq "xcode-alpha
xcode-beta" "$(list_skills "$WORK/staging")"
  assert_contains "$(cat "$WORK/staging/xcode-alpha/SKILL.md")" $'\nname: xcode-alpha\n'
  assert_not_contains "$(cat "$WORK/staging/xcode-alpha/SKILL.md")" "name: alpha"
}

test_stage_export_keeps_references_and_executable_scripts() {
  source "$SCRIPT"
  stage_export "$DEV" "$WORK/staging" 2>/dev/null || fail "stage_export failed"
  assert_file "$WORK/staging/xcode-alpha/references/guide.md"
  [[ -x "$WORK/staging/xcode-beta/scripts/tool.sh" ]] || fail "script lost its executable bit"
}

test_stage_export_uses_the_resolved_xcode() {
  source "$SCRIPT"
  export FAKE_LOG="$WORK/xcrun.log"
  stage_export "$DEV" "$WORK/staging" 2>/dev/null || fail "stage_export failed"
  assert_contains "$(cat "$FAKE_LOG")" "DEVELOPER_DIR=$DEV agent skills export --output-dir $WORK/staging"
}

test_stage_export_does_not_double_prefix() {
  source "$SCRIPT"
  export FAKE_SKILLS="xcode-build"
  stage_export "$DEV" "$WORK/staging" 2>/dev/null || fail "stage_export failed"
  assert_eq "xcode-build" "$(list_skills "$WORK/staging")"
}

test_stage_export_drops_a_skill_that_clashes_with_a_prefixed_one() {
  source "$SCRIPT"
  export FAKE_SKILLS="foo xcode-foo"
  stage_export "$DEV" "$WORK/staging" 2>/dev/null || fail "stage_export failed"
  assert_eq "xcode-foo" "$(list_skills "$WORK/staging")"
  assert_missing "$WORK/staging/xcode-foo/foo"
  assert_contains "$(cat "$WORK/staging/xcode-foo/SKILL.md")" "Placeholder skill xcode-foo"
}

test_stage_export_fails_without_agent_tool() {
  source "$SCRIPT"
  export FAKE_NO_AGENT=1
  if stage_export "$DEV" "$WORK/staging" 2>/dev/null; then fail "expected failure"; fi
}

test_stage_export_fails_when_export_fails() {
  source "$SCRIPT"
  export FAKE_EXPORT_FAIL=1
  if stage_export "$DEV" "$WORK/staging" 2>/dev/null; then fail "expected failure"; fi
}

test_rewrite_name_only_touches_frontmatter() {
  source "$SCRIPT"
  local f="$WORK/SKILL.md"
  printf -- '---\nname: foo\ndescription: d\n---\nname: body line\n' > "$f"
  rewrite_name "$f" "xcode-foo" || fail "rewrite failed"
  assert_eq $'---\nname: xcode-foo\ndescription: d\n---\nname: body line' "$(cat "$f")"
}

test_rewrite_name_fails_without_frontmatter() {
  source "$SCRIPT"
  local f="$WORK/SKILL.md"
  printf -- '# No frontmatter\nname: x\n' > "$f"
  if rewrite_name "$f" "xcode-x"; then fail "expected failure"; fi
  assert_eq $'# No frontmatter\nname: x' "$(cat "$f")"
}
