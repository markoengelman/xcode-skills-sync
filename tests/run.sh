#!/bin/bash
# Plain-bash test runner. Usage: tests/run.sh [name-filter]
# Every test_* function runs in its own subshell with a fresh temporary HOME
# and the fakes in tests/fake-bin first on PATH.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$TESTS_DIR")"
SCRIPT="$REPO_DIR/bin/xcode-skills"

# ---------- assertions ----------

fail() { echo "    ✗ $*" >&2; exit 1; }

assert_eq() { # expected actual [message]
  [[ "$1" == "$2" ]] || fail "${3:-values differ}: expected [$1], got [$2]"
}
assert_contains() { # haystack needle
  [[ "$1" == *"$2"* ]] || fail "expected output to contain [$2], got: $1"
}
assert_not_contains() { # haystack needle
  [[ "$1" != *"$2"* ]] || fail "expected output not to contain [$2], got: $1"
}
assert_file() { [[ -f "$1" ]] || fail "expected file $1"; }
assert_dir() { [[ -d "$1" && ! -L "$1" ]] || fail "expected real directory $1"; }
assert_missing() { [[ ! -e "$1" && ! -L "$1" ]] || fail "expected $1 not to exist"; }
assert_link_to() { # link expected-target
  [[ -L "$1" ]] || fail "expected symlink $1"
  assert_eq "$2" "$(readlink "$1")" "symlink target of $1"
}

# ---------- fixtures ----------

# make_xcode <name> <version> <build> → prints the Developer dir of a fake Xcode.app
make_xcode() {
  local app="$WORK/Applications/$1.app"
  mkdir -p "$app/Contents/Developer/usr/bin"
  cat > "$app/Contents/version.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>ProductBuildVersion</key><string>$3</string></dict></plist>
PLIST
  cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>$2</string></dict></plist>
PLIST
  echo "$app/Contents/Developer"
}

# run_cli <args...> → runs bin/xcode-skills, stores stdout+stderr in $OUT and exit code in $RC
run_cli() {
  OUT="$("$SCRIPT" "$@" 2>&1)"
  RC=$?
}

setup() {
  WORK="$(mktemp -d)"
  export HOME="$WORK/home"
  mkdir -p "$HOME"
  unset CLAUDE_CONFIG_DIR CLAUDE_PROJECT_DIR XCODE_SKILLS_STATE_DIR XCODE_SKILLS_DEVELOPER_DIR
  unset FAKE_SKILLS FAKE_NO_AGENT FAKE_EXPORT_FAIL FAKE_LOG
  export PATH="$TESTS_DIR/fake-bin:$PATH"
  STATE="$HOME/.claude/plugins/data/xcode-skills-xcode-skills-sync"
  PROJECT="$WORK/project"
  mkdir -p "$PROJECT"
  export CLAUDE_PROJECT_DIR="$PROJECT"
  AGENTS="$PROJECT/.agents/skills"
  CLAUDE="$PROJECT/.claude/skills"
  HOME_AGENTS="$HOME/.agents/skills"
  HOME_CLAUDE="$HOME/.claude/skills"
  DEV="$(make_xcode Xcode 27.2 27B52)"
  export FAKE_XCODE_SELECT="$DEV"
}

# ---------- tests ----------

for f in "$TESTS_DIR"/test_*.sh; do
  [[ -e "$f" ]] && source "$f"
done

# ---------- runner ----------

filter="${1:-}"
passed=0
failed=0
for t in $(declare -F | awk '{print $3}' | grep '^test_' | grep -- "$filter"); do
  if ( setup; trap 'rm -rf "$WORK"' EXIT; set -e; "$t" ) ; then
    echo "  ✓ $t"
    passed=$((passed + 1))
  else
    echo "  ✗ $t"
    failed=$((failed + 1))
  fi
done
echo
echo "$passed passed, $failed failed"
[[ $failed -eq 0 ]]
