<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.2.1

 - Update a dependency to the latest release.

## 5.2.0

- Also ships the upstream changes listed under 3.7.0 and 3.7.1 below, including the optional `description` parameter on actions and `PatrolStepException`. They reach patrol_finders_plus for the first time in this release.
- Fix `enterText()` on web dropping the text when the field lost focus after an earlier entry. (#3540)
- Replace `custom_lint` with `leancode_lint` 28, which runs as an analyzer plugin, and fix the new lint warnings. No behavior changes. (#3523)

## 5.1.0

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))

## 5.0.2

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.0.1

 - Update a dependency to the latest release.

## 5.0.0

- Fork of `patrol_finders` as `patrol_finders_plus` for independent pub.dev publishing.
- Bump version to 5.0.0 to align with the patrol_plus ecosystem.
- Fix issues with `enterText()`. (#2202, #2111)
- Add `hideKeyboard` optional argument to `enterText()` method.

## 3.7.1

- Fix the duration in the timeout exception that `dragUntilExists()` and `dragUntilVisible()` throw after running out of iterations: it now reports the time spent dragging instead of `settleBetweenScrollsTimeout`. (#3300)
- Drop an unneeded `package:flutter/material.dart` import, which Flutter 3.47+ deprecates in favour
  of `package:material_ui`. (#3399)

## 3.7.0

- Add optional `description` parameter to Flutter actions (`tap`, `enterText`, `scrollTo`, etc.). When set, it replaces the auto-generated patrol log step text and wraps failures as `failed on: <description>`. (#3242)
- Add a regression test for finding widgets by keys containing special characters (diacritics, symbols, emoji). (#3169)
- Fix doc comments that did not match the code in `waitUntilExists()`, `scrollUntilVisible()`, `dragUntilExists()`, `dragUntilVisible()` and `WaitUntilVisibleTimeoutException`, doc code samples that did not compile, and typos. (#3302)

## 3.6.0

- Bump `patrol_log` to `^0.10.0`.

## 3.5.0

- Fix issues with `enterText()`. (#2202, #2111)
- Add `hideKeyboard` optional argument to `enterText()` method.

## 3.4.0

- Fix `at()`, `first` and `last` to wait for widget to become visible.
- Add `isAndroid`, `isIOS`, `isWeb` and `isMacOS` getters.
- Remove `dart:io`.

## 3.3.0

- Bump `patrol_log` to `^0.9.0`.

## 3.2.0

- Bump `patrol_log` to `^0.8.0`.

## 3.1.0

- Bump `patrol_log` to `0.7.0`.

## 3.0.0

- Bump `patrol_log` to `0.6.0`.

## 2.9.0

- Bump `leancode_lint` to `17.0.0`. (#2681)
- Bump minimum Dart SDK to version 3.8.0 (#2681)

## 2.8.2

- Add `alignment` argument to `tap()`, `longPress()`, `enterText()`, `scrollTo()`, `dragUntilVisible()` and `scrollUntilVisible()` methods. (#2584)

## 2.7.2

- Remove `PatrolWidgetTester` class. (#2570)

## 2.7.1

- Bump Gradle version in the example app so it's possible to build them on the
  latest JDK 23 (#2503)
- Bump `custom_lint` to `0.7.0` and `leancode_lint` to `14.3.0`. (#2574)
- Fix `$.enterText()` issues (#2570)

## 2.7.0

- Add `alignment` parameter to `waitUntilVisible` in order to improve visibility check on Row and Column widgets. (#2464)
- Add `isVisibleAt` method to check if a widget is visible at a given alignment in case `visible` fails. (#2464)
- Remove `exception` from `StepEntry`. When it was too long, it caused crash because of badly formed JSON. (#2481)
- Bump `patrol_log` version.

## 2.6.0

- Patch `enterText` into same field twice. (#2461)
- Bump `patrol_log` version.

## 2.5.1

- Disable printing logs in nested `waitUntilVisible` and `waitUntilExists` calls.

## 2.5.0

- Update `patrol_log`.

## 2.4.0

- Wrap actions on finders with patrol logs.

## 2.3.0

- Add option to disable printing patrol logs. Default value is disabled.

## 2.2.0+1

- Bump `patrol_log` version.

## 2.2.0

- Use `patrol_log` in `PatrolTester` methods.

## 2.1.3

- Bump min Flutter SDK to 3.24.0 and Dart SDK to 3.5.0 (#2371)

## 2.1.2

- Adjust `pumpWidget` to new `flutter_test` API. 
- Bump min Flutter SDK to 3.22

## 2.1.1

- Revert: Adjust `pumpWidget` to new `flutter_test` API. 

## 2.1.0

- Adjust `pumpWidget` to new `flutter_test` API. 

## 2.0.2

- Add registering text input. (#2111)

## 2.0.1+1

- Add screenshots to `pubspec.yaml` (#1917)

## 2.0.1

- Bump dependencies for Flutter 3.16 and Dart 3.2
- Populate `topics` in pubspec

## 2.0.0

- Bump minimum supported Flutter version to 3.16 to be compatible with breaking
  changes in `flutter_test`
- **BREAKING**:
  - Remove deprecated `andSettle` from all `PatrolTester` and `PatrolFinder`
    methods. Use `settlePolicy` instead (#1892)
  - The deprecated `andSettle` method has been removed from all `PatrolTester`
  and `PatrolFinder` methods like `tap()`, `enterText()`, and so on. Developers
  should now use `settlePolicy` as a replacement, which has been available since
  June (#1892)
  - The default `settlePolicy` has been changed to `trySettle` (#1892)

## 1.0.0

- Initial release as a standalone package (#1606)
