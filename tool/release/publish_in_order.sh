#!/usr/bin/env bash
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
#
# Publishes every publishable package whose pubspec version is not on pub.dev
# yet, one at a time, dependencies first, by dispatching publish.yml on the
# package's release tag. Run by release-tag.yml after it pushes the tags.
#
#   tool/release/publish_in_order.sh [--dry-run]
#
# --dry-run only prints the plan: which tags it would publish, in which
# order. It runs no gh command and changes nothing.
#
# Needs GH_TOKEN with `actions: write` (except with --dry-run), git tags
# fetched, and curl.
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
on_pub_dev() {
  local name="$1" version="$2"
  curl -fs --retry 3 --retry-delay 5 -o /dev/null \
    "https://pub.dev/api/packages/${name}/versions/${version}" || return 1
  curl -fs --retry 3 --retry-delay 5 "https://pub.dev/api/packages/${name}" \
    | grep -qF "\"version\":\"${version}\""
}

# Polls until pub.dev serves name@version; at most 20 tries, 30 s apart.
wait_for_pub_dev() {
  local name="$1" version="$2"
  for _ in $(seq 1 20); do
    on_pub_dev "$name" "$version" && return 0
    sleep 30
  done
  return 1
}

for name in $order; do
  version=$(grep -m1 -E '^version:' "packages/$name/pubspec.yaml" | sed -E 's/^version:[[:space:]]*([0-9][^[:space:]#]*).*/\1/')
  tag="${name}-v${version}"

  if on_pub_dev "$name" "$version"; then
    echo "$name $version is already on pub.dev."
    continue
  fi
  git rev-parse -q --verify "refs/tags/${tag}" >/dev/null || { echo "::error::missing tag ${tag}"; exit 1; }

  if [ "$dry_run" = true ]; then
    echo "Would publish ${tag} (dispatch publish.yml --ref ${tag}, then wait for pub.dev)."
    continue
  fi

  echo "Publishing ${tag}"
  since=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  gh workflow run publish.yml --ref "${tag}"
  run_id=""
  for _ in $(seq 1 30); do
    run_id=$(gh run list --workflow publish.yml --event workflow_dispatch --branch "${tag}" -L 5 \
      --json databaseId,createdAt -q "[.[] | select(.createdAt >= \"${since}\")][0].databaseId // empty")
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
    echo "::error::publish.yml run ${run_id} for ${tag} failed and ${name} ${version} is not on pub.dev"
    exit 1
  fi

  wait_for_pub_dev "$name" "$version" || { echo "::error::${name} ${version} is not on pub.dev after publishing"; exit 1; }
done
