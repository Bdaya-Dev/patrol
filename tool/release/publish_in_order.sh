#!/usr/bin/env bash
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
#
# Publishes every publishable package whose pubspec version is not on pub.dev
# yet, one at a time, dependencies first, by dispatching publish.yml on the
# package's release tag. Run by release-tag.yml after it pushes the tags.
# A version pub.dev already has, but whose package listing doesn't show it yet,
# is not published again: the script waits for the listing instead.
#
#   tool/release/publish_in_order.sh [--dry-run]
#
# --dry-run only prints the plan: which tags it would publish, in which
# order, and which versions it would only wait for. It runs no gh command,
# waits for nothing and changes nothing.
#
# Needs GH_TOKEN with `actions: write` (except with --dry-run), git tags
# fetched, and curl. PUB_WAIT_LIMIT sets how many seconds to wait for pub.dev
# to serve one package (default 900).
#
# Limits:
# - GitHub runs the publish.yml of the dispatched tag. A tag cut before
#   publish.yml took its request_id input can't be dispatched this way (gh
#   refuses the unknown input), and it doesn't get the resolve-from-pub.dev
#   check either. Every tag older than this script is already published.
# - A package counts as done once pub.dev serves it. If its publish run failed
#   after the upload (for example while creating the GitHub release), the
#   script warns and goes on, so that release has to be created by hand.
set -euo pipefail

usage() {
  echo "usage: tool/release/publish_in_order.sh [--dry-run]" >&2
}

# Only `--dry-run` or nothing. Anything else, a typo such as `--dryrun`
# included, stops here, before any gh command could publish for real.
dry_run=false
if [ "$#" -eq 1 ] && [ "$1" = "--dry-run" ]; then
  dry_run=true
elif [ "$#" -ne 0 ]; then
  usage
  exit 2
fi

pub_wait_limit="${PUB_WAIT_LIMIT:-900}"
if ! [[ "$pub_wait_limit" =~ ^[0-9]+$ ]]; then
  echo "::error::PUB_WAIT_LIMIT must be a number of seconds, not '${pub_wait_limit}'"
  exit 2
fi
# Bash reads a leading zero as octal.
pub_wait_limit=$((10#$pub_wait_limit))
rerun_note="Nothing was published twice; the job can be run again."

cd "$(git rev-parse --show-toplevel)"

# A package comes after every sibling package it depends on.
order="adb_plus patrol_log_plus patrol_finders_plus patrol_plus patrol_cli_plus"

for pubspec in packages/*/pubspec.yaml; do
  grep -qE '^publish_to:[[:space:]]*none' "$pubspec" && continue
  name=$(grep -m1 -E '^name:' "$pubspec" | sed -E 's/^name:[[:space:]]*//')
  case " $order " in
    *" $name "*) ;;
    *) echo "::error::$name is publishable but missing from the publish order"; exit 1 ;;
  esac
done

# Served means both the version endpoint and the package listing have it.
# `dart pub get` reads the listing, which pub.dev caches for up to 120 s, so
# the version endpoint alone can say "published" before pub get sees it.
#
# Returns 0 when pub.dev serves name@version, 1 when it isn't published (the
# version endpoint answers 404), 2 when pub.dev couldn't be asked (any other
# answer, or no answer after curl's retries), and 3 when it is uploaded but the
# listing doesn't have it yet. Only 1 may lead to a publish. The third
# argument is how often curl retries each request (default 3).
on_pub_dev() {
  local name="$1" version="$2" retries="${3:-3}" code listing
  code=$(curl -s --max-time 30 --retry "$retries" --retry-delay 5 -o /dev/null -w '%{http_code}' \
    "https://pub.dev/api/packages/${name}/versions/${version}") || code=000
  case "$code" in
    200) ;;
    404) return 1 ;;
    *) return 2 ;;
  esac
  listing=$(curl -fs --max-time 30 --retry "$retries" --retry-delay 5 "https://pub.dev/api/packages/${name}") || return 2
  grep -qF "\"version\":\"${version}\"" <<<"$listing" || return 3
}

# Polls until pub.dev serves name@version, every 30 s until $pub_wait_limit
# seconds have passed by the clock. The loop is the retry, so each request is
# tried once; the last try can end up to a minute after the limit. A failed
# lookup or a listing without the version counts as "not yet".
wait_for_pub_dev() {
  local name="$1" version="$2" start status elapsed left last
  start=$(date +%s)
  while true; do
    status=0
    on_pub_dev "$name" "$version" 0 || status=$?
    case "$status" in
      0) last="listed" ;;
      1) last="not published" ;;
      3) last="uploaded, not in the package listing" ;;
      *) last="pub.dev could not be asked" ;;
    esac
    elapsed=$(($(date +%s) - start))
    echo "waiting for ${name} ${version}: ${elapsed}s of ${pub_wait_limit}s, last status: ${last}"
    [ "$status" -eq 0 ] && return 0
    left=$((pub_wait_limit - elapsed))
    [ "$left" -le 0 ] && return 1
    sleep $((left < 30 ? left : 30))
  done
}

for name in $order; do
  version=$(grep -m1 -E '^version:' "packages/$name/pubspec.yaml" | sed -E 's/^version:[[:space:]]*([0-9][^[:space:]#]*).*/\1/')
  tag="${name}-v${version}"

  status=0
  on_pub_dev "$name" "$version" || status=$?
  case "$status" in
    0) echo "$name $version is already on pub.dev."; continue ;;
    1) ;;
    3)
      if [ "$dry_run" = true ]; then
        echo "$name $version is uploaded to pub.dev but not in the package listing yet; would wait for it, not publish."
        continue
      fi
      echo "$name $version is uploaded to pub.dev but not in the package listing yet; waiting."
      wait_for_pub_dev "$name" "$version" || { echo "::error::${name} ${version} is uploaded but still not in pub.dev's package listing. ${rerun_note}"; exit 1; }
      continue
      ;;
    *) echo "::error::could not ask pub.dev whether ${name} ${version} is published"; exit 1 ;;
  esac
  git rev-parse -q --verify "refs/tags/${tag}" >/dev/null || { echo "::error::missing tag ${tag}"; exit 1; }

  if [ "$dry_run" = true ]; then
    echo "Would publish ${tag} (dispatch publish.yml --ref ${tag}, then wait for pub.dev)."
    continue
  fi

  echo "Publishing ${tag}"
  # publish.yml puts request_id in its run name, so the run found below is the
  # one this dispatch started, not another run of the same tag.
  request_id="$(date -u +%Y%m%dT%H%M%SZ)-${RANDOM}${RANDOM}"
  gh workflow run publish.yml --ref "${tag}" -f request_id="${request_id}"
  run_id=""
  for _ in $(seq 1 30); do
    # A failed lookup is retried like an empty one instead of ending the step.
    run_id=$(gh run list --workflow publish.yml --event workflow_dispatch --branch "${tag}" -L 20 \
      --json databaseId,displayTitle \
      -q "[.[] | select(.displayTitle | contains(\"[${request_id}]\"))][0].databaseId // empty") || run_id=""
    [ -n "${run_id}" ] && break
    sleep 10
  done
  [ -n "${run_id}" ] || { echo "::error::publish.yml run for ${tag} did not start"; exit 1; }

  if ! gh run watch "${run_id}" --interval 60 --exit-status; then
    # The upload may have gone through before a later step (the GitHub
    # release) failed. Then the version is published and the order holds.
    if wait_for_pub_dev "$name" "$version"; then
      echo "::warning::publish.yml run ${run_id} for ${tag} failed, but ${name} ${version} is on pub.dev; continuing."
      continue
    fi
    echo "::error::publish.yml run ${run_id} for ${tag} failed and ${name} ${version} is not served by pub.dev. ${rerun_note}"
    exit 1
  fi

  wait_for_pub_dev "$name" "$version" || { echo "::error::${name} ${version} is not served by pub.dev after publishing. ${rerun_note}"; exit 1; }
done
