#!/usr/bin/env bash
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
#
# Prints should_run=true or should_run=false for release-prepare.yml. Reads
# GITHUB_REPOSITORY, EVENT_NAME, PUSH_SHA and GH_TOKEN. Any failed or
# unreadable query fails the script, so a release is never prepared on an
# answer that could not be read.
#
# Release PRs are recognised by their head branch (release-*), not by title or
# commit message: the merge commit's message depends on how the PR was merged.
# Open PRs are listed, not searched: `gh pr list --search "chore(release)"`
# uses advanced search on the runners, which reads the parentheses as syntax
# and found nothing.
set -euo pipefail

releases='[.[] | select((.headRefName | startswith("release-")) and (.isCrossRepository | not))]'

if [ "$EVENT_NAME" = "push" ]; then
  merged=$(gh pr list --repo "$GITHUB_REPOSITORY" --state merged --base master --limit 10 \
    --json headRefName,isCrossRepository,mergeCommit)
  is_release_merge=$(jq -e --arg sha "$PUSH_SHA" \
    "$releases | map(select(.mergeCommit.oid == \$sha)) | length" <<<"$merged")
  if [ "$is_release_merge" -gt 0 ]; then
    echo "This push is a release PR's own merge commit ($PUSH_SHA); skipping." >&2
    echo "should_run=false"
    exit 0
  fi
fi

open=$(gh pr list --repo "$GITHUB_REPOSITORY" --state open --base master --limit 200 \
  --json headRefName,isCrossRepository)
open_count=$(jq -e "$releases | length" <<<"$open")
if [ "$open_count" -gt 0 ]; then
  echo "A release PR is already open; skipping." >&2
  echo "should_run=false"
else
  echo "should_run=true"
fi
