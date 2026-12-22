#!/usr/bin/env bash
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
#
# Checks publish_in_order.sh without publishing anything. `gh` is replaced by
# a stub that records every call, and later `curl` by a stub that plays
# pub.dev.
# - Any argument other than `--dry-run` exits 2 with a usage message before
#   any gh command.
# - Only an HTTP 404 from pub.dev counts as "not published". Any other answer,
#   or none, stops the run.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
script="$here/publish_in_order.sh"
stub_dir="$(mktemp -d)"
trap 'rm -rf "$stub_dir"' EXIT
cat > "$stub_dir/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$GH_CALLS"
exit 1
STUB
chmod +x "$stub_dir/gh"
export GH_CALLS="$stub_dir/calls"
export PATH="$stub_dir:$PATH"

failures=0
for args in "--dryrun" "--dry_run" "-n" "--dry-run extra" "publish"; do
  : > "$GH_CALLS"
  set +e
  # shellcheck disable=SC2086
  output=$(bash "$script" $args 2>&1)
  status=$?
  set -e
  if [ "$status" -ne 2 ] || ! grep -q "usage:" <<<"$output" || [ -s "$GH_CALLS" ]; then
    echo "FAIL: '$args' -> exit $status, gh calls: $(cat "$GH_CALLS")"
    failures=$((failures + 1))
  else
    echo "ok: '$args' rejected with exit 2, no gh call"
  fi
done

# pub.dev lookups: only a 404 means "not published". A stub curl answers the
# version endpoint (`-w '%{http_code}'`) with $CURL_CODE and the package
# listing with $CURL_LISTING. All of these run with --dry-run, so none may
# call gh.
cat > "$stub_dir/curl" <<'STUB'
#!/usr/bin/env bash
for arg in "$@"; do
  if [ "$arg" = "-w" ]; then
    printf '%s' "$CURL_CODE"
    [ "$CURL_CODE" = 000 ] && exit 7
    exit 0
  fi
done
printf '%s' "$CURL_LISTING"
STUB
chmod +x "$stub_dir/curl"

repo="$(cd "$here/../.." && pwd)"
all_versions=""
for pubspec in "$repo"/packages/*/pubspec.yaml; do
  v=$(grep -m1 -E '^version:' "$pubspec" | sed -E 's/^version:[[:space:]]*([0-9][^[:space:]#]*).*/\1/')
  all_versions="$all_versions\"version\":\"$v\","
done

check_lookup() {
  local label="$1" code="$2" want_status="$3" want_text="$4" output status
  : > "$GH_CALLS"
  set +e
  output=$(CURL_CODE="$code" CURL_LISTING="$all_versions" bash "$script" --dry-run 2>&1)
  status=$?
  set -e
  if { [ "$want_status" = nonzero ] && [ "$status" -eq 0 ]; } \
    || { [ "$want_status" = 0 ] && [ "$status" -ne 0 ]; } \
    || ! grep -qF "$want_text" <<<"$output" || [ -s "$GH_CALLS" ]; then
    echo "FAIL: $label -> exit $status, output: $output"
    failures=$((failures + 1))
  else
    echo "ok: $label"
  fi
}

check_lookup "HTTP 503 stops the run" 503 nonzero "could not ask pub.dev"
check_lookup "no answer stops the run" 000 nonzero "could not ask pub.dev"
check_lookup "HTTP 200 with the version listed counts as published" 200 0 "is already on pub.dev"

: > "$GH_CALLS"
set +e
output=$(CURL_CODE=404 CURL_LISTING="" bash "$script" --dry-run 2>&1)
set -e
if grep -qF "could not ask pub.dev" <<<"$output" || grep -qF "already on pub.dev" <<<"$output"   || [ -s "$GH_CALLS" ]; then
  echo "FAIL: HTTP 404 -> $output, gh calls: $(cat "$GH_CALLS")"
  failures=$((failures + 1))
else
  echo "ok: HTTP 404 counts as not published, and --dry-run made no gh call"
fi

[ "$failures" -eq 0 ]
