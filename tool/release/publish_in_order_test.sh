#!/usr/bin/env bash
# Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
#
# Checks that publish_in_order.sh only runs for real with no argument: any
# argument other than `--dry-run` exits 2 with a usage message before any gh
# command. `gh` is replaced by a stub that records every call.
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

: > "$GH_CALLS"
bash "$script" --dry-run > /dev/null
if [ -s "$GH_CALLS" ]; then
  echo "FAIL: --dry-run called gh: $(cat "$GH_CALLS")"
  failures=$((failures + 1))
else
  echo "ok: --dry-run made no gh call"
fi

[ "$failures" -eq 0 ]
