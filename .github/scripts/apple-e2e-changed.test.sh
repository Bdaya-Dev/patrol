#!/usr/bin/env bash
# Tests for apple-e2e-changed.sh. Run from anywhere.
set -uo pipefail
script="$(cd "$(dirname "$0")" && pwd)/apple-e2e-changed.sh"
fail=0

check() { # name expected files...
  local name="$1" expected="$2"; shift 2
  local got
  got=$(printf '%s\n' "$@" | "$script" --stdin 2>/dev/null)
  if [[ "$got" != "$expected" ]]; then
    echo "FAIL $name: expected $expected, got $got"; fail=1
  else
    echo "ok   $name"
  fi
}

check web-only false packages/patrol_plus/web_runner/tests/a.ts packages/patrol_cli_plus/lib/src/web/x.dart packages/patrol_plus/CHANGELOG.md
check darwin true packages/patrol_plus/darwin/patrol_plus/Sources/a.swift
check cli-shared true packages/patrol_cli_plus/lib/src/commands/test.dart
check barrel true packages/patrol_cli_plus/lib/patrol_cli.dart
check adb true packages/adb_plus/lib/src/a.dart
check workflow true .github/workflows/test-e2e.yml
check script true .github/scripts/apple-e2e-changed.sh
check mixed true packages/patrol_plus/web_runner/a.ts packages/patrol_plus/lib/src/binding.dart
check non-ascii true "packages/patrol_plus/darwin/ü/a.swift"
check unrelated false docs/readme.txt
check empty false

# Real git diffs: renames and deletes must expose the old path.
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
(
  cd "$tmp" || exit 1
  git init -q . && git config user.email t@t && git config user.name t
  mkdir -p packages/patrol_plus/darwin packages/patrol_plus/web_runner
  echo a > packages/patrol_plus/darwin/a.swift
  echo b > "packages/patrol_plus/darwin/ü.swift"
  echo c > packages/patrol_plus/web_runner/c.ts
  git add -A && git commit -q -m base
  git mv packages/patrol_plus/darwin/a.swift packages/patrol_plus/web_runner/a.swift
  git commit -q -am rename
  git rm -q "packages/patrol_plus/darwin/ü.swift" && git commit -q -m delete
  mkdir -p packages/patrol_cli_plus/lib/src/common
  echo d > "packages/patrol_cli_plus/lib/src/common/ü.dart"
  git add -A && git commit -q -m add-nonascii-cli
  echo e > 'packages/patrol_cli_plus/lib/src/common/q"uote.dart'
  git add -A && git commit -q -m add-quote
) >/dev/null 2>&1
base=$(git -C "$tmp" rev-list --max-parents=0 HEAD)
first=$(git -C "$tmp" rev-parse HEAD~3)
second=$(git -C "$tmp" rev-parse HEAD~2)
third=$(git -C "$tmp" rev-parse HEAD~1)
head=$(git -C "$tmp" rev-parse HEAD)
run() { (cd "$tmp" && "$script" "$1" "$2" 2>/dev/null); }
[[ "$(run "$base" "$first")" == true ]] && echo "ok   rename out of darwin" || { echo "FAIL rename out of darwin"; fail=1; }
[[ "$(run "$first" "$second")" == true ]] && echo "ok   delete non-ASCII darwin file" || { echo "FAIL delete non-ASCII"; fail=1; }
# Only core.quotePath=false makes this path match the lib/src trigger.
[[ "$(run "$second" "$third")" == true ]] && echo "ok   non-ASCII file under cli lib/src" || { echo "FAIL non-ASCII file under cli lib/src"; fail=1; }
# git C-quotes a name with a double quote even with core.quotePath=false.
[[ "$(run "$third" "$head")" == true ]] && echo "ok   quote in file name" || { echo "FAIL quote in file name"; fail=1; }
[[ "$(run "" "")" == true ]] && echo "ok   missing SHAs run jobs" || { echo "FAIL missing SHAs"; fail=1; }

exit $fail
