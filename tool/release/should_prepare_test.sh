#!/usr/bin/env bash
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
#
# Checks should_prepare.sh with a stub `gh` that answers `pr list` from JSON
# files and records every call.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
script="$here/should_prepare.sh"
stub_dir="$(mktemp -d)"
trap 'rm -rf "$stub_dir"' EXIT
cat > "$stub_dir/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/calls"
[ "${GH_FAILS:-}" = 1 ] && exit 1
case " $* " in
  *" --state merged "*) cat "$STUB_DIR/merged.json" ;;
  *" --state open "*) cat "$STUB_DIR/open.json" ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$stub_dir/gh"
export STUB_DIR="$stub_dir"
export PATH="$stub_dir:$PATH"
if [ "$(command -v gh)" != "$stub_dir/gh" ]; then
  echo "the stub gh is not first on PATH: $(command -v gh)"
  exit 1
fi

failures=0
# check <name> <event> <open json> <merged json> <expected output, or "error">
check() {
  echo "$3" > "$stub_dir/open.json"
  echo "$4" > "$stub_dir/merged.json"
  : > "$stub_dir/calls"
  set +e
  output=$(GITHUB_REPOSITORY=o/r EVENT_NAME="$2" PUSH_SHA=abc bash "$script" 2>/dev/null)
  status=$?
  set -e
  if [ "$5" = error ]; then
    [ "$status" -ne 0 ] && ! grep -q should_run <<<"$output" && { echo "ok: $1"; return; }
  else
    [ "$status" -eq 0 ] && [ "$output" = "should_run=$5" ] && { echo "ok: $1"; return; }
  fi
  echo "FAIL: $1 -> exit $status, output: $output"
  failures=$((failures + 1))
}

release='{"headRefName":"release-1","isCrossRepository":false,"mergeCommit":{"oid":"abc"}}'
feature='{"headRefName":"fix/release-notes","isCrossRepository":false,"mergeCommit":{"oid":"def"}}'
fork='{"headRefName":"release-1","isCrossRepository":true,"mergeCommit":null}'

check "no open release PR" push "[$feature]" "[]" true
check "a release PR is open" push "[$feature,$release]" "[]" false
check "a release PR is open, manual run" workflow_dispatch "[$release]" "[]" false
check "a fork's release- branch does not count" push "[$fork]" "[]" true
check "the push is a release PR's merge" push "[]" "[$release]" false
check "the push is another PR's merge" push "[]" "[$feature]" true
check "gh returns something that is not JSON" push "" "[]" error
export GH_FAILS=1
check "gh fails" workflow_dispatch "[]" "[]" error
unset GH_FAILS

# `gh pr list --search` returned nothing in CI for an open release PR.
: > "$stub_dir/calls"
echo "[]" > "$stub_dir/open.json"
GITHUB_REPOSITORY=o/r EVENT_NAME=workflow_dispatch PUSH_SHA=abc bash "$script" >/dev/null 2>&1 || true
if ! grep -q -e "--state open" "$stub_dir/calls" || grep -q -e "--search" "$stub_dir/calls"; then
  echo "FAIL: the open PRs must be listed, not searched: $(cat "$stub_dir/calls")"
  failures=$((failures + 1))
else
  echo "ok: open PRs are listed, not searched"
fi

[ "$failures" -eq 0 ]
