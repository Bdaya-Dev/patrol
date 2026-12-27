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
trap 'rm -rf "$work"' EXIT

# For this process only: `flutter config` would change the machine's settings,
# and a self-hosted runner is someone's Mac.
export FLUTTER_SWIFT_PACKAGE_MANAGER=true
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

# A plugin with no usable Package.swift is built from its podspec through
# CocoaPods instead, which would hide the break. A `pod` that always fails, in
# front of the runner's, takes that way out.
mkdir "$work/no-pod"
printf '#!/bin/sh\necho "pod is disabled: patrol_plus must build through SwiftPM" >&2\nexit 1\n' \
  > "$work/no-pod/pod"
chmod +x "$work/no-pod/pod"
export PATH="$work/no-pod:$PATH"

flutter pub add "patrol_plus:${version:-any}"
flutter build ios --simulator --debug

manifest=ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage/Package.swift
if ! grep -qF '.product(name: "patrol-plus", package: "patrol_plus")' "$manifest"; then
  echo "error: $manifest doesn't list patrol_plus, so it wasn't built through SwiftPM" >&2
  exit 1
fi
if [[ -e ios/Podfile || -e ios/Pods ]]; then
  echo 'error: CocoaPods was set up, so a plugin was not built through SwiftPM' >&2
  exit 1
fi
