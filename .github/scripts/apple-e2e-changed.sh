#!/usr/bin/env bash
# Decide whether a pull request can affect the macOS / iOS e2e jobs.
#
# Usage: apple-e2e-changed.sh <base-sha> <head-sha>
#        apple-e2e-changed.sh --stdin   (file list on stdin, for testing)
# Prints "true" or "false" on stdout; details go to stderr.
#
# Conservative by design: a changed file triggers the Apple jobs when it
# matches a trigger pattern and no ignore pattern. If the diff cannot be
# computed the answer is "true".
set -uo pipefail

base="${1:-}"
head="${2:-}"

# File names stay NUL-delimited in a temp file: git C-quotes names that
# contain a quote, tab or backslash unless -z is used.
list=$(mktemp) || { echo true; exit 0; }
trap 'rm -f "$list"' EXIT

if [[ "$base" == "--stdin" ]]; then
  # Test mode: newline-separated file list on stdin.
  tr '\n' '\0' > "$list"
elif [[ -z "$base" || -z "$head" ]]; then
  echo "missing base/head, running Apple jobs" >&2
  echo true
  exit 0
elif ! git diff --no-renames --name-only -z "$base...$head" > "$list" 2>/dev/null; then
  echo "git diff failed, running Apple jobs" >&2
  echo true
  exit 0
fi

# Never triggers, even when it sits under a trigger path.
is_ignored() {
  case "$1" in
    *.md | *.mdx) return 0 ;;
    packages/patrol_plus/web_runner/*) return 0 ;;
    packages/patrol_cli_plus/lib/src/web/*) return 0 ;;
  esac
  return 1
}

# Can reach a macOS or iOS run.
is_trigger() {
  case "$1" in
    packages/patrol_plus/*) return 0 ;;
    packages/patrol_finders_plus/*) return 0 ;;
    packages/patrol_log_plus/*) return 0 ;;
    packages/patrol_cli_plus/lib/src/*) return 0 ;;
    packages/patrol_cli_plus/bin/*) return 0 ;;
    packages/patrol_cli_plus/lib/patrol_cli*.dart) return 0 ;;
    packages/adb_plus/*) return 0 ;;
    dev/e2e_app/*) return 0 ;;
    */ios/* | */macos/* | */darwin/*) return 0 ;;
    */Package.swift | */*.podspec) return 0 ;;
    pubspec.yaml | */pubspec.yaml | */pubspec.lock | pubspec.lock) return 0 ;;
    melos.yaml | */melos.yaml | pubspec_overrides.yaml | */pubspec_overrides.yaml) return 0 ;;
    .github/workflows/* | .github/scripts/* | .github/actions/*) return 0 ;;
  esac
  return 1
}

result=false
while IFS= read -r -d '' f; do
  [[ -z "$f" ]] && continue
  if is_ignored "$f"; then
    echo "ignored: $f" >&2
  elif is_trigger "$f"; then
    echo "trigger: $f" >&2
    result=true
  else
    echo "other:   $f" >&2
  fi
done < "$list"

echo "$result"
