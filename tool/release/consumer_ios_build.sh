#!/usr/bin/env bash
# Builds a new Flutter app for iOS, with Swift Package Manager, against
# patrol_plus as it would be published.
#
# usage: consumer_ios_build.sh [<published patrol_plus version>]
# Without a version, the app gets the packages of this checkout, unpacked from
# the archives pub would upload.
set -euo pipefail

version=${1:-}
repo=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)

flutter config --enable-swift-package-manager
flutter create --platforms=ios "$work/consumer"

if [[ -z $version ]]; then
  overrides="$work/consumer/pubspec_overrides.yaml"
  echo 'dependency_overrides:' > "$overrides"
  for package in patrol_log_plus patrol_finders_plus patrol_plus; do
    # A release PR depends on versions that aren't published yet, so pub can't
    # resolve them to validate the package.
    dart pub -C "$repo/packages/$package" publish --skip-validation \
      --to-archive="$work/$package.tar.gz"
    mkdir "$work/$package"
    tar -xzf "$work/$package.tar.gz" -C "$work/$package"
    printf '  %s:\n    path: ../%s\n' "$package" "$package" >> "$overrides"
  done
fi

cd "$work/consumer"
flutter pub add "patrol_plus:${version:-any}"
flutter build ios --simulator --debug
