<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.2.0

 - **FIX**(patrol_cli_plus,patrol_log_plus): name unfinished tests and point --verbose to --show-flutter-logs. ([1d019bed](https://github.com/Bdaya-Dev/patrol/commit/1d019bed0f1e4c0e94deff04e4013d3e74f90b63))
 - **FIX**: handle the review findings on --results-json and runtime skips. ([09ddd184](https://github.com/Bdaya-Dev/patrol/commit/09ddd184d5cd7aebbd7e56c3ca4eada71d9eb745))
 - **FIX**(patrol_log_plus): pair each skip with the run that started it. ([2bb9e7e9](https://github.com/Bdaya-Dev/patrol/commit/2bb9e7e929c584e5037b78f302569c8e43c8400f))
 - **FIX**(patrol_plus): count a runtime skip once and carry its reason. ([09afd903](https://github.com/Bdaya-Dev/patrol/commit/09afd90327a14f27f559ca43f5e2270799f4738f))
 - **FEAT**(patrol_cli_plus): write --results-json, and check the runtime-skip probe end to end. ([7b5b61d3](https://github.com/Bdaya-Dev/patrol/commit/7b5b61d3bb4f0b839c88f46c043d0c5c7c343b98))

- **FIX**(patrol_log_plus): the test summary counted a test that started but never finished, for
  example one ended by a timeout or a crash, in `Total` and nowhere else. It is now counted and
  named under `Incomplete`.
- **FEAT**(patrol_log_plus): add `PatrolLogReader.toResultsJson()` and
  `buildTestResultsJson`, the document `patrol_plus test --results-json` writes: each
  test with its outcome (`passed`, `failed`, `skipped` or `unfinished`) and the totals.

## 5.1.1

 - **FIX**: adapt fork code to the upstream sync. ([03a236ff](https://github.com/Bdaya-Dev/patrol/commit/03a236ff1adad0a22cd086b5febc30dd2f478ebf))

- Also ships the upstream changes listed under 0.10.2 below. They reach patrol_log_plus for the first time in this release.
- Replace `custom_lint` with `leancode_lint` 28, which runs as an analyzer plugin, and fix the new lint warnings. No behavior changes. (#3523)

## 5.1.0

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))

## 5.0.2

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.0.1

 - **FIX**(patrol_log_plus): stop dropping unmatched lines in verbose (--show-flutter-logs) mode. ([991f6c9c](https://github.com/Bdaya-Dev/patrol/commit/991f6c9cefb7ee0d9cbe8d89b0e485b7f68909de))

## 5.0.0

- Fork of `patrol_log` as `patrol_log_plus` for independent pub.dev publishing.
- Bump version to 5.0.0 to align with the patrol_plus ecosystem.

## 0.10.2

- Allow `equatable` 3.x by widening the constraint to `>=2.1.0 <4.0.0`. Apps still on `equatable` 2.x keep resolving. (#3322)
- Add an example that pipes `PatrolLogWriter` output into `PatrolLogReader`. (#3324)
- Remove `@override` from `Entry` subclasses' `fromJson` factories, which Dart 3.13 reports as `invalid_annotation_target`. (#3324)

## 0.10.1

- Fix first word of a test description being displayed as the test file name when the finished test entry name has no file prefix. (#3167)

## 0.10.0

- Bump `equatable` to `^2.1.0` and migrate log `Entry` types from deprecated `EquatableMixin` to `with Equatable`.

## 0.9.1

- Fix `PatrolLogReader` crash when step or log entries arrive without a matching open test start entry.

## 0.9.0

- **Breaking:** Move `PatrolLogReader` to a separate `package:patrol_log/patrol_log_reader.dart` export, removing the transitive `dart:io` dependency from the main barrel file.

## 0.8.0

- Add `onLogEntry` callback to `PatrolLogReader`.
- Add `developCompletedKey` to `ConfigEntry`.

## 0.7.1

- Take the test name into account in the log entries. (#2955)

## 0.7.0

- Show Flutter test framework output on iOS in `patrol develop`. (#2904)

## 0.6.0

- Update `TestEntry.nameWithPath` to use actual test directory. (#2728)
- Add support for reading web-related logs. (#2789)

## 0.5.0

- Bump `leancode_lint` to `17.0.0`. (#2680)
- Bump minimum Dart SDK to version 3.8.0 (#2680)

## 0.4.0

- Bump `custom_lint` to `0.7.0` and `leancode_lint` to `14.3.0`. (#2574)
- Format the test duration to show it in minutes and hours instead of seconds. (#2599)
- Fix gray text color in the terminal. (#2606)
- Add support for reading logs on iOS devices in release. (#2569)

## 0.3.0

- Remove `exception` from `StepEntry`. When it was too long, it caused crash because of badly formed JSON. (#2481)

## 0.2.2

- Don't pass `ConfigEntry` on start, if it's empty. (#2466)

## 0.2.1

- Fix skipping first word in started TestEntry. (#2433)

## 0.2.0

- Fix report path when path contain spaces. (#2426)
- Fix path to the test file on the failed test list in summary. (#2426)
- Add `ConfigEntry`. (#2426)

## 0.1.0

- Add option to not clear test steps.
- Display test path only in finished test logs.

## 0.0.1+2

- Remove flutter from dependencies.

## 0.0.1+1

- Reset step counter in develop.

## 0.0.1

- Initial release as a standalone package.
