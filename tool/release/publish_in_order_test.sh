#!/usr/bin/env bash
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
#
# Checks publish_in_order.sh without publishing anything. `gh` is replaced by
# a stub that records every call, later `curl` by a stub that plays pub.dev,
# `sleep` by one that records and moves a fake clock forward, and `date +%s`
# by one that reads that clock, so nothing waits.
# - Any argument other than `--dry-run` exits 2 with a usage message before
#   any gh command.
# - Only an HTTP 404 from pub.dev counts as "not published". Any other answer,
#   or none, stops the run.
# - A version pub.dev has but whose package listing doesn't show yet is waited
#   for and never published again.
# - A pub.dev request that keeps timing out ends in the script's own error.
# - Waiting for pub.dev ends after a time limit, with one line per try.
# - After a dispatch, the next package is only published once pub.dev serves
#   this one, whether the publish run succeeded or failed.
# - Nothing runs until `gh`, `curl`, `sleep` and `date` are confirmed to be the
#   stubs.
#   Real mode (no --dry-run) also runs in a throwaway git repository.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
script="$here/publish_in_order.sh"
stub_dir="$(mktemp -d)"
trap 'rm -rf "$stub_dir"' EXIT
# `gh` fails every call, unless $GH_WATCH is set: then a dispatch works and
# `run watch` exits with $GH_WATCH. With $GH_UPLOADS=1 the dispatched package
# counts as uploaded to pub.dev.
cat > "$stub_dir/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$GH_CALLS"
[ -n "${GH_WATCH:-}" ] || exit 1
case "$1 $2" in
  "workflow run")
    if [ "${GH_UPLOADS:-1}" = 1 ]; then touch "$UPLOADED/${5%-v*}"; fi
    ;;
  "run list") echo 42 ;;
  "run watch") exit "$GH_WATCH" ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$stub_dir/gh"
export GH_CALLS="$stub_dir/calls"
export UPLOADED="$stub_dir/uploaded"
mkdir "$UPLOADED"
export PATH="$stub_dir:$PATH"
# In case a real gh is ever reached: give it no credentials.
unset GH_TOKEN GITHUB_TOKEN
export GH_CONFIG_DIR="$stub_dir/gh-config"

# `curl` plays pub.dev. It answers the version endpoint (`-w '%{http_code}'`)
# with $CURL_CODE and the package listing with $CURL_LISTING, after $CURL_STALE
# empty (stale) listings. $CURL_CODE=uploaded answers 200 for a package `gh`
# has uploaded and 404 for any other. A request that times out moves the fake clock by the
# time real curl would have spent on it, retries included.
cat > "$stub_dir/curl" <<'STUB'
#!/usr/bin/env bash
# A request named in $CURL_HANG (version or listing) gets no answer, listing
# requests only after the first $CURL_HANG_AFTER ones. With
# --max-time, curl gives up with exit 28. Without it, the stub answers as if
# pub.dev had replied after all, so a missing limit fails the test.
kind=listing
for arg in "$@"; do [ "$arg" = "-w" ] && kind=version; done
if [ "$kind" = listing ]; then echo >> "$LISTING_CALLS"; fi
if [ "${CURL_HANG:-}" = "$kind" ] \
  && { [ "$kind" = version ] || [ "$(wc -l < "$LISTING_CALLS")" -gt "${CURL_HANG_AFTER:-0}" ]; }; then
  case " $* " in
    *" --max-time 30 "*)
      spent=135
      case " $* " in *" --retry 0 "*) spent=30 ;; esac
      echo $(($(cat "$CLOCK") + spent)) > "$CLOCK"
      if [ "$kind" = version ]; then printf '000'; fi
      exit 28
      ;;
  esac
fi
if [ "$kind" = version ] && [ "$CURL_CODE" = uploaded ]; then
  url="${!#}"
  name="${url#*/packages/}"
  if [ -e "$UPLOADED/${name%%/*}" ]; then printf 200; else printf 404; fi
  exit 0
fi
for arg in "$@"; do
  if [ "$arg" = "-w" ]; then
    printf '%s' "$CURL_CODE"
    [ "$CURL_CODE" = 000 ] && exit 7
    exit 0
  fi
done
[ "$(wc -l < "$LISTING_CALLS")" -le "${CURL_STALE:-0}" ] && exit 0
printf '%s' "$CURL_LISTING"
STUB
chmod +x "$stub_dir/curl"
export LISTING_CALLS="$stub_dir/listing_calls"

cat > "$stub_dir/sleep" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$SLEEP_CALLS"
echo $(($(cat "$CLOCK") + $1)) > "$CLOCK"
STUB
chmod +x "$stub_dir/sleep"
export SLEEP_CALLS="$stub_dir/sleep_calls"
export CLOCK="$stub_dir/clock"
echo 1000 > "$CLOCK"

cat > "$stub_dir/date" <<'STUB'
#!/usr/bin/env bash
if [ "$*" = "+%s" ]; then
  cat "$CLOCK"
  exit 0
fi
PATH="${PATH#*:}" exec date "$@"
STUB
chmod +x "$stub_dir/date"

# The script may only ever reach the stubs. Ask a new bash, as the script gets.
for cmd in gh curl sleep date; do
  found=$(bash -c "command -v $cmd") || found=""
  if [ "$found" != "$stub_dir/$cmd" ]; then
    echo "FAIL: $cmd resolves to '$found', not the stub; not running the script"
    exit 1
  fi
done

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

# pub.dev lookups: only a 404 means "not published". All of these run with
# --dry-run, so none may call gh.
repo="$(cd "$here/../.." && pwd)"
all_versions=""
for pubspec in "$repo"/packages/*/pubspec.yaml; do
  v=$(grep -m1 -E '^version:' "$pubspec" | sed -E 's/^version:[[:space:]]*([0-9][^[:space:]#]*).*/\1/')
  all_versions="$all_versions\"version\":\"$v\","
done

check_lookup() {
  local label="$1" code="$2" want_status="$3" want_text="$4" output status
  : > "$GH_CALLS"
  : > "$LISTING_CALLS"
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

# A stale listing, and real mode. These run in a copy of the pubspecs with its
# own release tags, so they don't depend on the tags of this checkout.

fixture="$stub_dir/repo"
first_tag=""
git init -q "$fixture"
for name in adb_plus patrol_log_plus patrol_finders_plus patrol_plus patrol_cli_plus; do
  mkdir -p "$fixture/packages/$name"
  cp "$repo/packages/$name/pubspec.yaml" "$fixture/packages/$name/"
done
git -C "$fixture" -c user.name=test -c user.email=test@example.invalid \
  -c commit.gpgsign=false commit -q --allow-empty -m fixture
for pubspec in "$fixture"/packages/*/pubspec.yaml; do
  name=$(basename "$(dirname "$pubspec")")
  v=$(grep -m1 -E '^version:' "$pubspec" | sed -E 's/^version:[[:space:]]*([0-9][^[:space:]#]*).*/\1/')
  git -C "$fixture" -c tag.gpgsign=false tag "${name}-v${v}"
  if [ "$name" = adb_plus ]; then first_tag="${name}-v${v}"; fi
done

# check_publish label code stale want_status want_text want_gh want_sleeps [args]
# want_gh is the start of the only gh call expected, or empty for none.
check_publish() {
  local label="$1" code="$2" stale="$3" want_status="$4" want_text="$5"
  local want_gh="$6" want_sleeps="$7" output status gh_calls sleeps
  shift 7
  : > "$GH_CALLS"
  : > "$LISTING_CALLS"
  : > "$SLEEP_CALLS"
  rm -f "$UPLOADED"/*
  echo 1000 > "$CLOCK"
  set +e
  output=$(cd "$fixture" && CURL_CODE="$code" CURL_STALE="$stale" \
    CURL_LISTING="$all_versions" bash "$script" "$@" 2>&1)
  status=$?
  set -e
  last_output="$output"
  gh_calls=$(cat "$GH_CALLS")
  sleeps=$(wc -l < "$SLEEP_CALLS")
  if { [ "$want_status" = nonzero ] && [ "$status" -eq 0 ]; } \
    || { [ "$want_status" = 0 ] && [ "$status" -ne 0 ]; } \
    || ! grep -qF "$want_text" <<<"$output" \
    || { [ -z "$want_gh" ] && [ -n "$gh_calls" ]; } \
    || { [ -n "$want_gh" ] && [[ "$gh_calls" != "$want_gh"* ]]; } \
    || [ "$sleeps" -ne "$want_sleeps" ]; then
    echo "FAIL: $label -> exit $status, $sleeps sleeps, gh calls: $gh_calls, output: $output"
    failures=$((failures + 1))
  else
    echo "ok: $label"
  fi
}

# check_output label text: the last run also printed text.
check_output() {
  if grep -qF "$2" <<<"$last_output"; then
    echo "ok: $1"
  else
    echo "FAIL: $1 -> $last_output"
    failures=$((failures + 1))
  fi
}

check_publish "stale listing, dry run: reported, no wait, no gh call" \
  200 1000 0 "not in the package listing yet; would wait" "" 0 --dry-run
check_publish "stale listing that catches up: goes on without publishing" \
  200 3 0 "patrol_cli_plus" "" 2
check_publish "stale listing that never catches up: fails without publishing" \
  200 1000 nonzero "still not in pub.dev's package listing" "" 30
check_output "that failure says the job can be run again" \
  "Nothing was published twice; the job can be run again."
check_publish "listing that appears just before the limit: goes on" \
  200 30 0 "870s of 900s, last status: listed" "" 29
check_output "one line per try, naming what it waits for" \
  "waiting for ${first_tag%-v*} ${first_tag##*-v}: 0s of 900s, last status: uploaded, not in the package listing"
if [ "$(grep -c "^waiting for " <<<"$last_output")" -eq 30 ]; then
  echo "ok: 30 tries, 30 lines"
else
  echo "FAIL: 30 tries, but: $last_output"
  failures=$((failures + 1))
fi
CURL_HANG=listing CURL_HANG_AFTER=1 check_publish "listing that always hangs while waiting: stops at the limit" \
  200 1 nonzero "930s of 900s, last status: pub.dev could not be asked" "" 15
PUB_WAIT_LIMIT=60 check_publish "PUB_WAIT_LIMIT sets the limit" \
  200 1000 nonzero "60s of 60s" "" 2
PUB_WAIT_LIMIT=0060 check_publish "a PUB_WAIT_LIMIT with leading zeros is decimal" \
  200 1000 nonzero "60s of 60s" "" 2
PUB_WAIT_LIMIT=15m check_publish "a PUB_WAIT_LIMIT that is not a number is refused" \
  200 1000 nonzero "PUB_WAIT_LIMIT must be a number of seconds" "" 0
check_publish "HTTP 404 in real mode dispatches publish.yml" \
  404 0 nonzero "Publishing $first_tag" "workflow run publish.yml --ref $first_tag " 0

CURL_HANG=version check_publish "version request that keeps timing out: the script's error" \
  200 0 nonzero "could not ask pub.dev" "" 0
CURL_HANG=listing check_publish "listing request that keeps timing out: the script's error" \
  200 0 nonzero "could not ask pub.dev" "" 0

# The two paths after a dispatch.
order="adb_plus patrol_log_plus patrol_finders_plus patrol_plus patrol_cli_plus"
first="${first_tag%-v*} ${first_tag##*-v}"
rerun="Nothing was published twice; the job can be run again."

# check_dispatched label names...: the packages the last run dispatched, in
# order.
check_dispatched() {
  local label="$1" got
  shift
  got=$(sed -nE 's/^workflow run publish.yml --ref (.*)-v[^ ]* .*/\1/p' "$GH_CALLS" | tr '\n' ' ')
  if [ "$got" = "$* " ]; then
    echo "ok: $label"
  else
    echo "FAIL: $label -> dispatched: $got"
    failures=$((failures + 1))
  fi
}

# check_in_order label text text: the last run printed the first text before
# the second.
check_in_order() {
  local a b
  a=$(grep -nF -m1 "$2" <<<"$last_output" | cut -d: -f1) || a=""
  b=$(grep -nF -m1 "$3" <<<"$last_output" | cut -d: -f1) || b=""
  if [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; then
    echo "ok: $1"
  else
    echo "FAIL: $1 -> $last_output"
    failures=$((failures + 1))
  fi
}

dispatch="workflow run publish.yml --ref $first_tag "

GH_WATCH=0 check_publish "run succeeds: waits for the listing, then goes on" \
  uploaded 2 0 "Publishing $first_tag" "$dispatch" 2
# shellcheck disable=SC2086
check_dispatched "every package is dispatched once, in order" $order
check_in_order "the next package waits until this one is listed" \
  "waiting for $first: 60s of 900s, last status: listed" "Publishing patrol_log_plus-v"

GH_WATCH=0 check_publish "run succeeds but the version is never listed: stops" \
  uploaded 1000 nonzero \
  "::error::$first is not served by pub.dev after publishing. $rerun" "$dispatch" 30
check_dispatched "nothing is dispatched after it" adb_plus

GH_WATCH=1 GH_UPLOADS=0 check_publish "run fails without uploading: stops" \
  uploaded 0 nonzero \
  "::error::publish.yml run 42 for $first_tag failed and $first is not served by pub.dev. $rerun" \
  "$dispatch" 30
check_dispatched "nothing is dispatched after the failed run" adb_plus

GH_WATCH=1 check_publish "run fails after uploading, never listed: stops" \
  uploaded 1000 nonzero \
  "::error::publish.yml run 42 for $first_tag failed and $first is not served by pub.dev. $rerun" \
  "$dispatch" 30
check_dispatched "nothing is dispatched after it either" adb_plus

GH_WATCH=1 check_publish "run fails after uploading, then listed: goes on" \
  uploaded 2 0 \
  "::warning::publish.yml run 42 for $first_tag failed, but $first is on pub.dev; continuing." \
  "$dispatch" 2
# shellcheck disable=SC2086
check_dispatched "each package is still dispatched only once" $order

[ "$failures" -eq 0 ]
