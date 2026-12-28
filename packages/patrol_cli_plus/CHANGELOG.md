<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 6.1.0

 - **FIX**(patrol_cli_plus): mask define values only where Patrol prints. ([ed7ce502](https://github.com/Bdaya-Dev/patrol/commit/ed7ce50283a18c0a5e5963e1ea6155e351de8356))
 - **FIX**(patrol_cli_plus): hide define values in failed commands and in any build output. ([5bc4637e](https://github.com/Bdaya-Dev/patrol/commit/5bc4637e11b90eda11447c2532704659e383cd6b))
 - **FIX**(patrol_cli_plus): --results-json says where its outcomes come from. ([2b996edf](https://github.com/Bdaya-Dev/patrol/commit/2b996edfce6ea4680999d0e5da5b05142bda0134))
 - **FIX**(patrol_cli_plus): hide --dart-define values in --verbose and build output. ([4782822f](https://github.com/Bdaya-Dev/patrol/commit/4782822fca25b5a90a0b72f3e0d07bfe6cb104b2))
 - **FIX**(patrol_cli_plus): limit the --verbose hint and summary notes to Android, iOS and web, and test the wiring. ([4a7837b3](https://github.com/Bdaya-Dev/patrol/commit/4a7837b3e7e89e6fee1b6d530b9decad8d7e5a36))
 - **FIX**(patrol_cli_plus,patrol_log_plus): name unfinished tests and point --verbose to --show-flutter-logs. ([1d019bed](https://github.com/Bdaya-Dev/patrol/commit/1d019bed0f1e4c0e94deff04e4013d3e74f90b63))
 - **FIX**: correct the --web-error-expect help and refuse a title @tag that two tests share. ([3474e701](https://github.com/Bdaya-Dev/patrol/commit/3474e701197b216fc806f62b7b59fbf0b8b24cd4))
 - **FIX**: handle the review findings on --results-json and runtime skips. ([09ddd184](https://github.com/Bdaya-Dev/patrol/commit/09ddd184d5cd7aebbd7e56c3ca4eada71d9eb745))
 - **FIX**(patrol_cli_plus): write the iOS --results-json file from the .xcresult. ([57bc6959](https://github.com/Bdaya-Dev/patrol/commit/57bc6959bd88b7b046eb2cc1b00ef859788395e0))
 - **FIX**(patrol_cli_plus): take --results-json from Playwright's results on web. ([4e09c69a](https://github.com/Bdaya-Dev/patrol/commit/4e09c69add28f34e8bac43d35fe732bb5bfe158d))
 - **FIX**(patrol_cli_plus): print the results even when the results JSON can't be written. ([8f0237c9](https://github.com/Bdaya-Dev/patrol/commit/8f0237c9a6c9748e41978b1b59662ab91bde0e15))
 - **FIX**(patrol_cli_plus): fail instead of hanging when the results JSON can't be written. ([38def3c5](https://github.com/Bdaya-Dev/patrol/commit/38def3c56c2d33d7bfecf2aed496a999846b62c9))
 - **FIX**(patrol_cli_plus): hide Dart define values in printed Flutter output. ([06c02f29](https://github.com/Bdaya-Dev/patrol/commit/06c02f296e0da6c84c7c1657efe074ead38eac68))
 - **FIX**(patrol_cli_plus): don't run flutter for analytics that are not sent. ([d3e712db](https://github.com/Bdaya-Dev/patrol/commit/d3e712db6d045ed8986fc644157ee649e8902ec9))
 - **FIX**(patrol_cli_plus): print why a web run failed. ([253aa1f0](https://github.com/Bdaya-Dev/patrol/commit/253aa1f097caeddc1c57b365d9ebec6c9044e2bb))
 - **FIX**(patrol_cli_plus): --coverage logs one correct warning when it can't reach the app. ([f49e2094](https://github.com/Bdaya-Dev/patrol/commit/f49e2094342fbea25b7f27c97092039eac67d355))
 - **FIX**(patrol_cli_plus): print Dart test names in the .xcresult summary. ([443039ae](https://github.com/Bdaya-Dev/patrol/commit/443039aee8510958ee48f5052ea59195e2ed7eca))
 - **FIX**(patrol_cli_plus): count the iOS test summary from the .xcresult. ([30c5fd78](https://github.com/Bdaya-Dev/patrol/commit/30c5fd78277f123de53168109792193b081dd372))
 - **FEAT**(patrol_cli_plus,patrol_plus): add --web-storage-partitioning for web tests. ([f8a07700](https://github.com/Bdaya-Dev/patrol/commit/f8a077001482429eb4dedd9de28c137d7c2513db))
 - **FEAT**(patrol_cli_plus): write --results-json, and check the runtime-skip probe end to end. ([7b5b61d3](https://github.com/Bdaya-Dev/patrol/commit/7b5b61d3bb4f0b839c88f46c043d0c5c7c343b98))
 - **FEAT**(web): test-scoped expected web errors (--web-error-expect). ([d97cb61f](https://github.com/Bdaya-Dev/patrol/commit/d97cb61f9082dc8595af0f2b197f86c80df6a341))

- **FIX**(patrol_cli_plus): the test summary on Android, iOS and web now counts and names,
  under `Incomplete`, the tests that started but never finished. On web they are no longer counted
  as skipped, and a run that left a test unfinished fails even when Playwright wrote no report.
- **FIX**(patrol_cli_plus): on Android, iOS and web, `--verbose` doesn't show the app's own
  output, and nothing said so. `patrol_plus test` and `test-without-building` now point to
  `--show-flutter-logs`, and that flag's help says the two are independent.
- **FIX**(patrol_cli_plus): on web, `--results-json` now takes each test's outcome from
  Playwright, like the summary and the exit code. A test failed by `--web-error-detection` after
  its Dart code passed is no longer `passed` there.
- **FEAT**(patrol_cli_plus): add `--web-error-expect` to `patrol_plus test`. While
  `--web-error-detection` is on, one test can expect one response status from one endpoint, for
  example a 404 it causes on purpose. Every other browser error still fails the test.
- **FEAT**(patrol_cli_plus): add `--results-json <path>` to `patrol_plus test`. It writes
  each test and whether it passed, failed or was skipped, plus the totals, as JSON (schema
  `patrol.test_results/1`), whether the run passed or not, so CI can read the outcome
  without parsing the printed summary. Supported on Android, iOS, web, Linux and Windows;
  not on macOS yet. If the file can't be written, the command fails. On iOS it is read from
  the `.xcresult` bundle; without it (before Xcode 16) it comes from the device log, which can
  drop lines, and the file's `source` says which of the two it is. A relative path counts
  from the project root, and an earlier run's file there is deleted first. With
  `--record-video`, the video of a test that skips itself while running ends with it.
- **FIX**(patrol_cli_plus): a failed web run now prints why it failed. Playwright's message is
  printed for every failed test and for errors raised before any test ran, so a page-setup
  timeout or a failed test discovery no longer ends in a bare `Failed: 1` or `Total: 0`. When
  `flutter run` exits or times out before serving the app, the end of its output (usually the
  compile error) is printed without `--verbose`, with the
  values of Dart defines replaced by `***`.
- **FIX**(patrol_cli_plus): `--coverage` no longer logs a second, wrong "not registered" warning
  when waiting for or calling `ext.patrol.coverageReady` failed, or when the answer had no
  `mainIsolateId`.
- **FIX**(patrol_cli_plus): don't run `flutter --version` for analytics that are not sent. A command
  such as `patrol_plus build android` could fail with `FormatException: Unexpected character` when
  that extra Flutter call printed nothing.
- **FEAT**(patrol_cli_plus): add `--web-storage-partitioning` to `patrol_plus test` (off by
  default). Playwright turns off Chromium's third-party storage partitioning, so in a web test a
  cross-site iframe reaches first-party `localStorage` and `BroadcastChannel`, which Chrome
  does not allow. With the flag the browser behaves like Chrome. Needs a `patrol_plus` that
  supports it; the command fails otherwise.
- **FIX**(patrol_cli_plus): the iOS test summary could count fewer tests than ran, for example
  `Total: 15, Successful: 13` for 16 passed tests, because it was counted from the device log,
  which drops lines. `patrol_plus test` and `test-without-building` now count the tests from the
  `.xcresult` bundle (Xcode 16+), and list tests that have no result as `Incomplete`. When the
  bundle can't be read, it warns and counts from the device log as before.
  ([#72](https://github.com/Bdaya-Dev/patrol/issues/72))

## 6.0.0

- **BREAKING**(patrol_cli_plus): with `--web-reporter json` or `junit`, the reports are now
  written next to the html report folder instead of inside it. The html reporter clears its own
  folder when it finishes, which used to delete them.
  Migration: `<report-dir>/results.json` is now `<report-dir>-machine-reports/results.json`, and
  `<report-dir>/results.xml` is now `<report-dir>-machine-reports/results.xml`. With the default
  report folder, read `playwright-report-machine-reports/` instead of `playwright-report/`.

 - **FIX**(adb_plus,patrol_cli_plus): on Linux, also kill what adb left behind when it exited. ([478d1e0c](https://github.com/Bdaya-Dev/patrol/commit/478d1e0cb6759bf041b7c8dd0811c7748ba753cb))
 - **FIX**(adb_plus): say when only adb could be killed, and list the new export. ([9b069c7a](https://github.com/Bdaya-Dev/patrol/commit/9b069c7acf32e2420250c7bed4c9e1710893b03f))
 - **FIX**(patrol_cli_plus): filter the iOS simulator log stream to the lines patrol reads. ([ace063ac](https://github.com/Bdaya-Dev/patrol/commit/ace063ace3af8d1acac88f314d8b2e35b4374462))
 - **FIX**(adb_plus,patrol_cli_plus): kill adb's process tree, type the timeout, bound prebuilt installs. ([4eac13bf](https://github.com/Bdaya-Dev/patrol/commit/4eac13bf4712d0cfff97b7a16e16ff3313827a95))
 - **FIX**(patrol_plus): clear the boot test timer, and document a timeout of 0. ([700be075](https://github.com/Bdaya-Dev/patrol/commit/700be07525b7294693126fcbb04b704070d4aba5))
 - **FIX**(patrol_plus): retry a failed redaction registration; mask loaded iframes. ([20a35806](https://github.com/Bdaya-Dev/patrol/commit/20a358066c11efa0f075c46e122309176581adb1))
 - **FIX**(patrol_cli_plus): review follow-ups for the report-dir fix. ([b7b97c37](https://github.com/Bdaya-Dev/patrol/commit/b7b97c37270633828061bc4a2efd7596f01b31e9))
 - **FIX**(adb_plus,patrol_cli_plus): kill timed-out service checks, warn on pre-run uninstall. ([0ee16f8f](https://github.com/Bdaya-Dev/patrol/commit/0ee16f8fe3d11618b9cd406ad1f8811ad9bf67e6))
 - **FIX**(patrol_plus,patrol_cli_plus): redact every page of the context and close audit gaps. ([aa5cf829](https://github.com/Bdaya-Dev/patrol/commit/aa5cf8291df067607acb1b140af6d98ee3ad6b83))
 - **FIX**(patrol_cli_plus,patrol_plus): keep machine reports out of a report dir with a trailing slash. ([28d7fe20](https://github.com/Bdaya-Dev/patrol/commit/28d7fe206f59a60850834393f2770f2435fe71c4))
 - **FIX**(adb_plus,patrol_cli_plus): don't fail a green run on a hung uninstall check. ([45246b2a](https://github.com/Bdaya-Dev/patrol/commit/45246b2a1f76a14cd3485a1afb94eb7f3bee5797))
 - **FIX**(patrol_cli_plus): address the coverage-wait review advisories. ([3c1134ca](https://github.com/Bdaya-Dev/patrol/commit/3c1134ca718676a61bcb57831cd0b75e5cd5ba5f))
 - **FIX**(patrol_cli_plus): wait for ext.patrol.coverageReady by event instead of polling the VM service. ([68672a72](https://github.com/Bdaya-Dev/patrol/commit/68672a72cd74eb43051cc0b6d70acdb87cc126a1))
 - **FIX**(patrol_cli_plus): test the [#61](https://github.com/Bdaya-Dev/patrol/issues/61) pass/fail decision; type-check web_runner in CI. ([479584f0](https://github.com/Bdaya-Dev/patrol/commit/479584f09622c7e32cc820a549ade66b40dfe251))
 - **FIX**(patrol_plus,patrol_cli_plus): repeatable --web-redact-selector; keep the password out of report step titles. ([2b80c440](https://github.com/Bdaya-Dev/patrol/commit/2b80c4400711726704349ebed61590c1179a9727))
 - **FIX**(patrol_cli_plus): always install the Playwright browser; document the report move. ([6c108b7b](https://github.com/Bdaya-Dev/patrol/commit/6c108b7be24d8dc7ec57cb55d247804411759213))
 - **FIX**: adapt fork code to the upstream sync. ([03a236ff](https://github.com/Bdaya-Dev/patrol/commit/03a236ff1adad0a22cd086b5febc30dd2f478ebf))
 - **FIX**(patrol_plus): redact the deployed-URL smoke path, extend trace warning. ([d83894b3](https://github.com/Bdaya-Dev/patrol/commit/d83894b3742fa0f94c859d409cee009fbc561fc7))
 - **FIX**(patrol_cli_plus): deliver Android dart-defines via Gradle init-script, fix file/CLI merge order. ([f19495e4](https://github.com/Bdaya-Dev/patrol/commit/f19495e4c23ab70b06e108a485b70e4f985be2d3))
 - **FIX**(patrol_plus): fail closed per-selector, narrow trace redaction claims. ([cfb5e403](https://github.com/Bdaya-Dev/patrol/commit/cfb5e403f77b2b10dbcf3139928759e65fcc664d))
 - **FIX**(patrol_cli_plus): deliver dart-defines to Gradle via environment, and forward the implicit .patrol.env file by path too. ([182aa424](https://github.com/Bdaya-Dev/patrol/commit/182aa424512b2f647e571f2de01fb1ca86424f83))
 - **FIX**(patrol_cli_plus,patrol_plus): results/report dirs resolve to the caller's cwd, json/junit reporters no longer collide with html, skip redundant npm/playwright installs. ([952d8fb8](https://github.com/Bdaya-Dev/patrol/commit/952d8fb8476bb131c43be5e163e5bb3df568c56f))
 - **FIX**(patrol_cli_plus): stop leaking --dart-define-from-file secrets onto the flutter/gradle command line. ([552768a7](https://github.com/Bdaya-Dev/patrol/commit/552768a7417135e4eefcce848edad36d5ec939ee))
 - **FIX**(patrol_plus,patrol_cli_plus): derive web test summary from real per-test results ([#61](https://github.com/Bdaya-Dev/patrol/issues/61)). ([31079adc](https://github.com/Bdaya-Dev/patrol/commit/31079adc874c24a11229a95c699df31f2a996216))
 - **FEAT**(patrol_cli_plus): log duration and size of each coverage.collect(). ([753b8a2a](https://github.com/Bdaya-Dev/patrol/commit/753b8a2a8d1e9b8499e94e2fdfe01f773c2ece74))
 - **FEAT**(patrol_plus,patrol_cli_plus): on-by-default artifact secret redaction. ([c56de2f2](https://github.com/Bdaya-Dev/patrol/commit/c56de2f2582dda0a23e943cf8076b208c6b54aca))
 - **DOCS**(patrol_cli_plus): say what the log stream predicate saves and what it doesn't. ([12d474fd](https://github.com/Bdaya-Dev/patrol/commit/12d474fd056757dcc35c73102f9b925ca4473f3a))

- Also ships the upstream Patrol CLI changes listed under 4.8.0, 4.9.0 and 4.10.0 below, including the new `coverage pull` command. They reach patrol_cli_plus for the first time in this release. 4.8.0 renames every native test that experimental build-time test discovery generates; regenerate saved shard lists, native test filters and dashboard mappings.
- **FIX**(patrol_cli_plus): on an iOS simulator, `patrol_plus test` and `develop` piped the
  simulator's whole unified log (`log stream` with no predicate, 2,000+ lines a second on a CI
  runner) into patrol to find its `PATROL_LOG` entries. On a loaded CI host the stream dropped
  lines, so tests went missing from the summary (`Total: 14, Successful: 13` for 16 passed
  tests). The stream now has a predicate that passes only `PATROL_LOG` entries and the "Dart VM
  service is listening on" line, plus the app's `flutter:` lines with `--show-flutter-logs`.
  Only the pipe into patrol gets smaller: the simulator's logging daemons still process every
  message, so the load they put on the host is unchanged. With `--show-flutter-logs`, other
  simulator messages are no longer printed.
- **FIX**(patrol_cli_plus): `adb install` of prebuilt APKs, in `test-without-building` and the
  `--use-prebuilt-apks` runs, could wait forever. It is now killed after 10 minutes, with a
  message saying whether `adb` was still running and what `adb devices -l` reports.
- **FIX**(patrol_cli_plus): `patrol_plus test` exited 1 after a green run when the uninstall
  after the tests failed (for example `AdbTimeout: The package service on emulator-5554 was not
  ready after 120 s`), and in `patrol_plus develop` that error replaced the error of a failed
  run. The uninstall after a run only tidies the device: the next run with `--uninstall`
  removes the apps before it installs them anyway. Both commands now log a failed uninstall as
  a warning, and the test result decides the exit code. A failed uninstall before the tests,
  which used to be ignored silently, is now a warning too.
- **FEAT**(patrol_cli_plus): add `--web-redact-artifacts` (default on;
  disable with `--no-web-redact-artifacts`), `--web-redact-selector`
  (a JSON array; repeat the flag and the arrays are combined), and
  `--web-redact-color`. See the matching entry in `patrol_plus`'s changelog for this release for what artifact secret redaction does and why.
- **FIX**(patrol_cli_plus): `--web-report-dir` with a trailing `/` or `\` put the json and
  junit reports inside the html report folder (`/ci/report/-machine-reports`), and the html
  reporter clears that folder when it finishes. Trailing separators are now dropped, so the
  reports go to `/ci/report-machine-reports`. The temporary Gradle init script for
  dart-defines is also deleted when the command ends.
- **FIX**(patrol_cli_plus): `patrol_plus test --coverage` no longer polls the VM service
  (`getVM` plus `getIsolate` on every isolate, every 500 ms) while a test runs. It waits for the
  app's `ServiceExtensionAdded` event for `ext.patrol.coverageReady` instead. The polling gave up
  after 15 s, so a test that runs longer never had its coverage collected, and its traffic over
  the adb forward ran during the test itself. The wait ends when the app exits, or after 30 min.
- **FEAT**(patrol_cli_plus): with `--verbose`, each `coverage.collect()` logs its duration, the
  number of scripts and hit entries, and the size of the report as JSON, and a failed collect
  logs how long it ran before failing.

- **FIX**(patrol_cli_plus): fix #61 — derive the web test summary and
  pass/fail decision from Playwright's own ground-truth JSON reporter
  output (`stats.{expected,unexpected,flaky,skipped}`) instead of
  `PATROL_LOG`-derived counts alone. See the matching entry in `patrol_plus`'s changelog for this release for the full rationale and live repro.
- **FIX**(patrol_cli_plus): a relative `--web-results-dir` or `--web-report-dir` now resolves
  against the directory you run `patrol_plus test` from. Before, Playwright resolved it against
  its own `web_runner/` directory inside the pub cache.
- **FIX**(patrol_cli_plus): `npm install` in the web runner is skipped when its
  `package-lock.json` is unchanged since the last successful install.
  `npx playwright install chromium` still runs every time; it returns at once when the browser
  is already installed.
- Fix the generated test bundle not compiling when a test file is named after a Dart keyword or a name the bundle uses, e.g. `main.dart` or `Future.dart` with `test_file_suffix: .dart`. (#3328)
- Replace `custom_lint` with `leancode_lint` 28, which runs as an analyzer plugin, and fix the new lint warnings. No behavior changes. (#3523)
- When Chromium cannot be installed for web tests because the OS is newer than the Playwright
  bundled with `patrol`, the error now says to update `patrol` and, on Ubuntu, which
  `PLAYWRIGHT_HOST_PLATFORM_OVERRIDE` value works as a fallback. On an Ubuntu older than 20.04 it
  says the OS is too old instead.
- Add native screenshots on iOS, collected by `patrol test` from the `.xcresult` into
  `<test-directory>/screenshots`. Requires Xcode 16 or newer. See the
  [docs](https://patrol.leancode.co/cli-commands/test#on-ios). (#3271)
- Add `--record-video` on physical iOS devices: `patrol test` takes each test's recording from the
  `.xcresult`, named and placed like on Android, on simulators too. Requires Xcode 16 or newer and
  iOS 17 or newer; otherwise simulators are still recorded with `simctl`. `patrol develop` still
  records simulators only. (#3289)
- Warn when `--video-size` or `--video-bit-rate` is passed on iOS, where they have no effect. (#3289)
- `patrol test-without-building` on Android now installs the `androidTestUtil` APKs (orchestrator,
  test-services) from the last `patrol build android`, so tools that write through `TestStorage`,
  such as allure-android, work on a fresh device. (#3427)
- Fix Ctrl+C during a web `patrol test` being ignored until the web app finished building, after
  which the run hung. It now stops the Flutter web server and exits at any phase of the run. (#3339)
- Report a dead `flutter attach` or `flutter logs` in `patrol develop`. (#3234)

## 5.7.0

 - **FEAT**(patrol_plus,patrol_cli_plus): auto-enable CanvasKit semantics for every web test ([#64](https://github.com/Bdaya-Dev/patrol/issues/64)). ([74406bfe](https://github.com/Bdaya-Dev/patrol/commit/74406bfe46346395c08401bb732273c3e6f0e35a))
 - **FEAT**(patrol_plus,patrol_cli_plus): deployed-URL smoke mode (--web-base-url) ([#62](https://github.com/Bdaya-Dev/patrol/issues/62)). ([5fc9cf7d](https://github.com/Bdaya-Dev/patrol/commit/5fc9cf7db899d9f13aecf5288224483fceb63c59))

- **FEAT**(patrol_cli_plus): deployed-URL smoke mode (F-URL) — add
  `--web-base-url` and `--web-smoke-flow-module`. `--web-base-url` skips
  building and serving a local Flutter web app and runs `patrol test` web
  runs directly against the given, already-deployed URL instead; mutually
  exclusive with `--coverage` (there is no local build to source-map).
  `--web-smoke-flow-module` names a Node/TS module driving app-specific
  assertions against it. See `patrol_plus`'s 5.8.0 entry for the full
  rationale and the new `tests/smokeTest.spec.ts` web-runner spec this
  selects instead of the normal, Patrol-instrumented one.
- **FEAT**(patrol_cli_plus): add `--web-auto-semantics` (default on; disable
  with `--no-web-auto-semantics`) — see `patrol_plus`'s matching 5.8.0
  entry for what it does and why.

## 5.6.0

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))
 - **FEAT**(patrol_plus): native screenshot and screen recording on Android ([#48](https://github.com/Bdaya-Dev/patrol/issues/48)). ([1b878565](https://github.com/Bdaya-Dev/patrol/commit/1b87856572c722d74e756f1812ef733c5e9235fd))

## 5.5.2

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.5.1

 - **FIX**(patrol_cli_plus): don't await close() on a listenerless VM-connection controller ([#46](https://github.com/Bdaya-Dev/patrol/issues/46)). ([634b964e](https://github.com/Bdaya-Dev/patrol/commit/634b964eab4104a33b10a6f603b0772e144b5681))

## 5.5.0

 - **FIX**(patrol_cli_plus): fail a run that executed zero tests ([#42](https://github.com/Bdaya-Dev/patrol/issues/42)). ([cf2fcc8b](https://github.com/Bdaya-Dev/patrol/commit/cf2fcc8b1f866ec0869204bced5b4778cf240bc6))
 - **FEAT**(patrol_cli_plus): serve web tests over https at a real hostname ([#44](https://github.com/Bdaya-Dev/patrol/issues/44)). ([59a3f5ae](https://github.com/Bdaya-Dev/patrol/commit/59a3f5ae2d9c4629ae4a0093bbabcb2b283d77fc))

## 5.4.1

 - **FIX**(patrol_cli_plus): make xcodebuild -destination-timeout configurable (default 30s). ([0d46094d](https://github.com/Bdaya-Dev/patrol/commit/0d46094dc155dbd6b456092e4fe8836cf158000c))

## 5.4.0

 - **FIX**(patrol_plus): address CodeRabbit findings on PR [#34](https://github.com/Bdaya-Dev/patrol/issues/34). ([b40c18e0](https://github.com/Bdaya-Dev/patrol/commit/b40c18e0c263b3102dca72267e22e203e21e680f))
 - **FEAT**(patrol_plus): --web-auth-flow-module registration escape hatch (F-A). ([cd63e926](https://github.com/Bdaya-Dev/patrol/commit/cd63e92660f7ae5f0a0cc15b0ac9cdc8bbc08fad))
 - **FEAT**(patrol_plus): fix auth-prelude boot timing + session-cache reuse (F-A phase 1 fix). ([eeb075bd](https://github.com/Bdaya-Dev/patrol/commit/eeb075bdb35a5b2f10f640a785dc2c0c3c933499))

## 5.3.0

 - **FEAT**(patrol_plus): cross-origin auth prelude (--web-auth-flow) (F-A phase 1) ([#31](https://github.com/Bdaya-Dev/patrol/issues/31)). ([b74a56d1](https://github.com/Bdaya-Dev/patrol/commit/b74a56d10e63efdc2da5cd3f3bd8eb594c87a413))

## 5.2.0

 - **FEAT**(patrol_plus): web error gate (--web-error-detection) ([#21](https://github.com/Bdaya-Dev/patrol/issues/21)). ([35fa4e91](https://github.com/Bdaya-Dev/patrol/commit/35fa4e912bf8d15f045695b9b451998e02eb5b64))

## 5.1.0

 - **FEAT**(patrol_cli_plus): forward `--tags`/`--exclude-tags` to the web runner as `PATROL_WEB_GREP`/`PATROL_WEB_GREP_INVERT`, so web test runs can be filtered by tag like native runs already are. ([77896d10](https://github.com/Bdaya-Dev/patrol/commit/77896d10a5b77bd54ff562e85a7e47d32b7dc754))

## 5.0.3

 - **FIX**(patrol_cli_plus): target iOS simulators by UDID in test-without-building. ([1e565329](https://github.com/Bdaya-Dev/patrol/commit/1e5653298e1628b81e5477aceff5d35edec93572))

## 5.0.2

 - Version bump to stay in lockstep with `patrol_plus` 5.0.2, which fixes the web `$dartRunMain` detection timeout that masked real init failures as "Total: 0" (Fixes #6) and makes web `--web-shard` deterministic. No CLI behaviour change; published together so consumers pin a single 5.0.2 line.

## 5.0.1

 - **FIX**(patrol_cli_plus): compatibility checker no longer kills `flutter pub deps` before reading it on large projects. ([64c27d81](https://github.com/Bdaya-Dev/patrol/commit/64c27d8104e09ee60674713041173165a122519a))

## 5.0.0

- Fork of `patrol_cli` as `patrol_cli_plus` for independent pub.dev publishing.
- Bump version to 5.0.0 to align with the patrol_plus ecosystem.
- Depends on `adb_plus` and `patrol_log_plus`.
- Executable renamed to `patrol_plus`.

## 4.10.0

- Read coverage from runs with the test orchestrator's `clearPackageData:true` in
  `patrol coverage pull`: it merges the per-test runs that `patrol` 4.12.0 or newer writes on
  Android 12+, and no longer refuses those BrowserStack builds. A session that kept only the first
  test's run (older Android) still fails. (#3359)
- Fix `patrol develop --use-prebuilt-apks` failing with `flutter build bundle failed with code 64`
  on projects with a flavor and a fresh checkout (as on CI): `--flavor` is no longer passed to
  `flutter build bundle`, which has no such option. (#3297)

## 4.9.0

- Add `patrol coverage pull`, which splits the JaCoCo `.ec` coverage of a patrol Android run into a
  standard `jacoco.exec` and a Dart `patrol_lcov.info`, merging duplicate records across tests and
  shards. `--input <file or directory>` reads local `.ec` files (e.g. emulator.wtf or Firebase Test
  Lab outputs), and `--browserstack-build-id` downloads them from BrowserStack. The Dart coverage
  comes from `patrol` 4.11.0 or newer. See the
  [docs](https://patrol.leancode.co/cli-commands/coverage). (#3066)
- Run a server on the host during iOS simulator runs, which the experimental
  `$.platform.ios.setFoldPosture` uses to fold a foldable simulator such as the iPhone Duo. Requires
  `patrol` 4.11.0 or newer. (#3336)
- Allow `equatable` 3.x by widening the constraint to `>=2.1.0 <4.0.0`, and require `patrol_log`
  ^0.10.2, which allows it too. Resolution stays on 2.x until `cli_completion` supports 3.x. (#3322)
- Fix `idevicesyslog` not being scoped to the device under test, so concurrent runs on a host with
  several real iOS devices attached all streamed the same device's log, corrupting the step
  display, `--show-flutter-logs` output and the test summary. (#3246)
- Fix `--flutter-command` and `PATROL_FLUTTER_COMMAND` splitting quoted text on spaces, so a quoted
  Flutter path with spaces works. Add `splitCommandLine` to the public API. (#3315)
- Fix `patrol test` on web timing out when the Flutter web server serves https (set up with
  `web_dev_config.yaml`): the server URL is now detected, and the readiness check accepts a
  self-signed certificate from that server. (#3314)

## 4.8.0

- Build-time test discovery (experimental) now generates one native test class per Dart test file,
  which renames every generated native test — regenerate any saved shard lists, native test filters
  or dashboard mappings. Requires `patrol` 4.10.0 or newer. See the
  [docs](https://patrol.leancode.co/documentation/ci/build-time-test-discovery).
- Add `patrol build android --develop`, which builds the APKs a develop session needs so they can
  be handed to another machine. (#3266)
- Add `patrol develop --use-prebuilt-apks <dir>` (Android only), which runs a develop session
  against those APKs instead of building with Gradle. (#3266)
- Add support for a test file path in `--only`, which runs the whole file.
- Add native screenshots on Android, enabled with `screenshot_on_failure` in the pubspec's `patrol`
  section and collected by `patrol test` into `<test-directory>/screenshots`. Requires `patrol`
  4.10.0 or newer. See the [docs](https://patrol.leancode.co/cli-commands/test#screenshots). (#3222)
- Allow the latest `package_config`, `cli_completion` and `pub_updater`. (#3225)
- Constrain `platform` below 3.2.0, which ships a non-backwards-compatible API. (#3288)
- Report `--only` entries that match nothing instead of dropping them silently.
- Report a `RunnerUITests.m` that disagrees with the build-time discovery setting, instead of
  failing the build on a missing `.inc`.
- Fix `patrolTargetPlatform` reporting the host's platform during build-time discovery. (#3241)
- Fix `patrol develop` ignoring build-time test discovery.
- Fix looking for the `.xctestrun` file in the wrong place when building iOS tests from outside the
  project root. (#3250)
- Fix hot restart dying on flavored `patrol develop`, which regressed in 4.6.1. (#3223)
- Fix flavored iOS `patrol develop` losing logs on devices and failing on simulators. (#2465, #3279)
- Fix `patrol develop` crashing on hosts whose terminal modes can't be changed. (#3278)

## 4.7.0

- **Requires `patrol` 4.9.0 or newer.**
- Pass `-Ppatrol-enabled=true` to Android Gradle builds so apps can detect a Patrol build.
- Support running Patrol tests on multiple iOS simulators in parallel, by reading the native automation ports at runtime in the generated test bundle. See the [Marathon integration guide](https://patrol.leancode.co/documentation/integrations/marathon).
- Add experimental build-time test discovery, enabled with `patrol.emit_test_manifest` in
  pubspec.yaml (or `--emit-test-manifest`): Dart tests are discovered while building and each
  one becomes a real, individually-selectable native test, which makes per-test sharding on
  device farms possible. (#3197)
- Add `patrol test-without-building`, which runs the tests from a previous `patrol build`
  without rebuilding, optionally just one of them with `--only`. Requires build-time test
  discovery. (#3197)
- Add `--record-video` flag to `patrol test` and `patrol develop` to record a video per test case (Android and iOS simulators). (#2741)
- Fix `patrol test`/`patrol develop` not reading logs from iOS simulators, by streaming the simulator's log via `simctl spawn`. (#3198)

## 4.6.1

- Fix `patrol develop` printing "You must specify a --flavor option" on iOS/macOS projects with schemes, by passing the flavor to `flutter attach`.
- Fail fast with a clear error instead of hanging on gradlew when the Android SDK can't be located (`sdk.dir` missing from `android/local.properties` after the config-only build). (#3168)

## 4.6.0

- Download only Chromium instead of all default Playwright browsers during web runner setup. (#3156)
- Fix `patrol develop` not reporting completion when the app shuts down before the tests finish, causing `patrol_mcp` to hang until its timeout. The backend exit is now detected independently of `flutter attach`.
- Fix `patrol test -d chrome` failing with `No devices attached` on machines without a system Chrome installation. (#3172)
- Add browser launch and context options for web tests: (#3155)
  - `--web-channel`
  - `--web-executable-path`
  - `--web-slow-mo`
  - `--web-chromium-sandbox`
  - `--web-downloads-path`
  - `--web-ignore-default-args`
  - `--web-proxy`
  - `--web-browser-timeout`
  - `--web-traces-dir`
  - `--web-bypass-csp`
  - `--web-ignore-https-errors`
  - `--web-offline`
  - `--web-http-credentials`
  - `--web-extra-http-headers`
  - `--web-screenshot`
  - `--web-trace`
  - `--web-storage-state`
  - `--web-accept-downloads`
- Convert `--web-headless` to a flag. Use `--web-headless`/`--no-web-headless` instead of `--web-headless true/false`. The old syntax still works, but is deprecated and will be removed in a future release. (#3155)
- Fix `--web-*` options being silently overridden by a same-named variable already set in the host shell environment when running web tests. (#3155)
- Add `patrol test --coverage` support for the web platform, producing the same `coverage/patrol_lcov.info` report as mobile. Requires a debug build (the default); Chromium only.

## 4.5.1

- Add a Swift Package Manager support note to the README.

## 4.5.0

- Add `-weak_framework XCTest` linker flags to iOS and macOS `build-for-testing` to support Swift Package Manager integration.
- Fix `patrol develop` on iOS Simulator timing out after ~6 minutes with "Test runner never began executing tests after launching". Requires a matching `patrol` version that enables the develop-specific native test runner path. (#3139)
- Fix `patrol test`/`patrol develop` hanging on Windows at `gradlew :app:dependencies` by also draining the gradle process stderr stream during orchestrator-version detection. (#2565)
- Fix `--exclude` not working. (#2990)
- Fix `--clear-permissions` being ignored by `patrol build ios`. The flag was wired into `patrol test` but dropped from `build ios`, so prebuilt iOS test bundles (e.g. for BrowserStack/Firebase Test Lab) never had `CLEAR_PERMISSIONS` enabled.
- Fix wrong import path being generated on Windows for commands like `patrol test -t .\patrol_test\example_test.dart`.
- Fix `test_bundle.dart` generating a broken absolute import (and an invalid import alias containing characters such as `-`) when the test target lives outside the configured `test_directory`. The import is now computed relative to the bundle and the alias is sanitized. (#3104)
- Don't listen for `SIGTERM` on Windows, where it is not supported and throws an unhandled `SignalException`. (#3035)
- Bump `equatable` to `^2.1.0` and migrate `PatrolPubspecConfig` and related config classes from deprecated `EquatableMixin` to `with Equatable`.
- Bump `patrol_log` to `^0.10.0`.

This version requires version `4.7.0` of `patrol` package.

## 4.4.0

- Fix iOS Simulator test crash on Xcode 26.4+ caused by missing platform frameworks path in xctestrun.
- Bump `patrol_log` to `^0.9.0`.
- Add `--app-name` flag to override `app_name` from pubspec.yaml. (#2557)
- Fix `patrol test --coverage` crashing with `PathNotFoundException` in Pub workspaces by resolving `.dart_tool/package_config.json` from the workspace root. (#2844)
- Add `--coverage-workspace` flag to include every package declared under the workspace root's `workspace:` key in the coverage report.
- Fix a bug when running tests with iOS and Android specific flavors based on the configuration in pubspec. (#3046)

## 4.3.1

- Update dependencies.

## 4.3.0

- Bump `patrol_log` to `^0.8.0`.
- Refactor develop command into reusable components and expose public API for programmatic usage.
- Reflect failed tests in Playwright report. (#2970)

## 4.2.0

- Add support for `--web-port` option to specify the port for the web server when running web tests with `patrol test`. (#2832)
- Add `--web-server-timeout` flag to configure the web server startup timeout (default: 120s). (#2948)
- Fix running devtools after moving test to `patrol_test/`. (#2922) 
- Fix listen to stdout/stderr streams in buildApkConfigOnly to prevent hang on Windows. (#2905)
- Fix bug that --exclude was not working for directories. (#2918)
- Allow to pass additional web browser args through `web-browser-args`. (#2932) 
- Correctly compose devtools link on new Flutter version. (#2957)

## 4.1.0

- Fix bug when running web tests with relative imports from integration_test directory. (#2906)
- Fix a bug when user set a nested test_directory (eg. test/e2e), TestFinder was searching for test files in parent directory instead of project's root. (#2858)
- Add support for `--no-tree-shake-icons` flag in cli commands. (#2704)
- Fix `PATROL_FLUTTER_COMMAND` not being used when building web app. (#2857)
- Remove unused import in `test_bundle.dart` files. (#2885)
- Bump `patrol_log` to `0.7.0`. (#2917)

## 4.0.2

- Remove `platform_automator.dart` import from `test_bundler.dart`. (#2833) 

## 4.0.1

- Fix running web tests on Flutter 3.38.x. (#2828)

## 4.0.0

Patrol 4.0 is here!

Read the article announcing Patrol 4.0 [here](https://leancode.co/blog/patrol-4-0-release).

- Add support for running Patrol tests on Web:
  - Introduce support for web-related flags:
    - `--web-results-dir`, `--web-report-dir`, `--web-reporter`,
    - `--web-timeout`, `--web-global-timeout`, `--web-retries`,
    - `--web-workers`, `--web-shard`,
    - `--web-video`, `--web-headless`,
    - `--web-locale`, `--web-timezone`, `--web-color-scheme`,
    - `--web-geolocation`, `--web-permissions`,
    - `--web-user-agent`, `--web-viewport`.

- Add support for configurable test directory via `test_directory` option in `pubspec.yaml`. (#2728)
- Introduces *experimental* `--full-isolation` flag that uninstall the app between each run on iOS Simulator.
- Bump `patrol_log` to `0.6.0`.
- Read Patrol version from `pubspec.lock` instead of `pubspec.yaml` for compatibility checks. Fix edge cases for compatibility checks. (#2709)

- **BREAKING CHANGE**
  - Change default test directory from `integration_test` to `patrol_test`. (#2728)

This version requires version `4.0.0` of `patrol` package.

## 3.11.0

- Add `--build-name` and `--build-number` flags to `patrol test`, `patrol develop`, and `patrol build` commands. (#2590)
- Fix report path generation for Android. (#2724)
- Fix issue that sometimes logs causes test crashes. (#2742)
- Add support for interactive device selection when running patrol. (#2722)
- Fix `PATROL_FLUTTER_COMMAND` not being used when using `--coverage` flag. (#2781)

This version requires version 3.20.0 of `patrol` package.

## 3.10.0

- Add help command `h` to `patrol develop`. (#2701)
- Add printing paths to the APKs after `patrol build` command. (#2685)

## 3.9.0

- Re-land: Do not pass flavor as dart-define when building. (#2636)
- Wait for generating gradlew - fix race condition (#2678)
- Bump `leancode_lint` to `17.0.0`.
- Bump `patrol_log` to `0.5.0`.
- Bump minimum Dart SDK to version 3.8.0.

## 3.8.0

- Remove `--wait` argument from patrol develop command (#2671 & #2691)
- Add support for comments in .patrol.env files. (#2653)
- Skip update check when the `patrol_cli` binary is triggered for shell completion only (#2512)
- Revert: Do not pass flavor as dart-define when building. (#2636)

## 3.7.0

- Bump min Flutter SDK to 3.32.0 (#2649)
- Introduce `check-compatibility` flag to allow disabling the compatibility check. (#2649) 

## 3.6.0

- Improve patrol test error messaging when compatibility check fails, added same compatibility check and error messaging to patrol build command (#2597)
- Improve patrol update messaging by showing incompatibility warning when applicable, sharing compatibility table (#2579)
- Add ability to quit the `patrol develop` process by pressing q on the keyboard (#2577)
- Fix issue with reading logs on iOS devices in release. (#2569)
- Add `--ios` flag to `patrol test` that specifies the iOS version to use. (#2540)
- Bump `custom_lint` to `0.7.0` and `leancode_lint` to `14.3.0`. (#2574)
- Display the name of the default device instead of its ID. (#2581)
- Do not pass flavor as dart-define when building. (#2636)
- Bump `vm_service` dependency to `15.0.0` (#2636)

## 3.5.1

- Gracefully handle when analytics fail to send. (#2460)
- Handle uninstallation of the app after tests finish when using AGP 8.2+. (#2535)
- Add `--coverage-packages` flag to `patrol test` that specifies which packages should be included 
in the coverage report. (#2536)
- Fix skipping tests with coverage collection enabled. (#2539)

## 3.5.0

- Add `PATROL_ANALYTICS_ENABLED` environment variable to disable analytics. (#2483)
- Enable analytics by default. (#2483)

## 3.4.1

- Add android product flavor to dart-define. (#2425)
- Detect and warn about Orchestrator 1.5.0. (#2437) 

## 3.4.0

- Add support for the `patrol_log` package. (#2387)

This version requires version 3.13.0 of `patrol` package.

## 3.3.0

- Add `clear-permissions` flag on ios commands. (#2367)

This version requires version 3.12.0 of `patrol` package.

## 3.2.1

- Allow running Patrol tests from any subfolder of the project (#2351)
- Bump min Flutter SDK to 3.24.0 and Dart SDK to 3.5.0 (#2371)

## 3.2.0

- Add code coverage collection support (#2294)

This version requires version 3.11.0 of `patrol` package.

## 3.1.1

- Fix checking `java` version. (#2301)
- Change selecting `java` path. (#2300)

## 3.1.0

- Add `tags` and `exclude-tags`. (#2286)
- Run `flutter build apk --config-only` during android build.(#2293)

This version requires version 3.10.0 of `patrol` package.

## 3.0.1

- Fallback to read `java` version from `JAVA_HOME` when `flutter doctor` doesn't print any.

## 3.0.0

- **Breaking:** Use `java` version from `flutter doctor`

## 2.8.1

- Fix parsing non string values from --dart-define-from-file (#2243).

## 2.8.0

- Add support for --dart-define-from-file (#2232).

## 2.7.0

- Add support for custom flutter commands (#2124).

## 2.6.5
- Add support for --app-server-port and --test-server-port on Android (#2154).

## 2.6.4

- Fix compatibility_checker getting stuck (#2091).

## 2.6.3

- Fix invalid JSON output of version check command (#2087).

## 2.6.2

- Print link to devtools regardless of open-devtools flag (#2076).

## 2.6.1

- Fix passing port on iOS when `patrol build` is executed (#2061). 

## 2.6.0

- Allow for changing the port when running on iOS (#2027).

  To do so, pass `test-server-port` (default 8081) and `app-server-port`
  (default 8082) to Patrol CLI commands (e.g `patrol test`)

- Do not open devtools by default when `patrol develop` is executed (#2048).

This version requires version 3.4.0 of `patrol` package.

## 2.5.0

- Allow for defining a custom test file suffix (#2009)
- Fix opening devtools on Windows (#2011)

## 2.4.0

- Add support for running patrol tests on macOS (alpha) (#1847)
- Set `--destination-timeout 1` when calling `xcodebuild test-without-building`
  to fail faster in error conditions (#1979)
- Set `--only-testing RunnerUITests/RunnerUITests` to ignore other XCTest that
  might be present (#1991)

## 2.3.1+1

- Add screenshots to `pubspec.yaml` (#1917)

## 2.3.1

- Bump dependencies for Flutter 3.16 and Dart 3.2
- Populate `topics` in pubspec (#1904)
- Remove warning about `patrol_finders` being split from `patrol`
- Allow to disable autogenerating shell completion code in `~/.zshrc` (and
  alike) by setting the `PATROL_NO_COMPLETION` environment variable

## 2.3.0

- Add support for Patrol 3.0 and its DevTools extension (#1829)
  - Automatically open DevTools when running `patrol develop`. This behavior can
    be disabled by passing `--no-open-devtools` flag.

This version requires version 3.0.0 of `patrol` package.

## 2.2.2

- Fix parsing `--dart-defines` when a value contains a comma (#1845)

## 2.2.1

- Fix bug with `test_bundle.dart` being sometimes garbled on Windows (#1797)

## 2.2.0

- Add support for `group()` (#1634)
- Adjust generated `test_bundle.dart` to not depend on gRPC contracts (#1681)

This version requires version 2.3.0 of `patrol` package.

## 2.1.5

- Remove notice about migrating to Patrol 2.0 (#1738)

## 2.1.4

- Uninstall RunnerUITests app on iOS when flavor is present (#1694)

## 2.1.3

- Add migration message due to release of `patrol_finders`

## 2.1.2

- Fix `.xctestrun` file not being found when the `RunnerUITests` targe uses
  XCTestPlans (#1636)

## 2.1.1

- Change the location of iOS test reports to `build/ios_results` with timestamp
  appended. The path to the report is printed after `patrol test` exits (#1623)

## 2.1.0

- Add `--no-generate-bundle` flag (#1565)
- Don't check for `patrol_cli` updates on CI (#1557)

## 2.0.4

- Fix crashes on some older Android versions when speculative `adb uninstall` is
  called (#1529)

## 2.0.3

- Uninstall the app before `patrol test` and `patrol develop`, in addition to
  uninstalling them after tests finish (#1500)

## 2.0.2

- Fix `--release` not working when building/running on Android (#1484)

## 2.0.1

- Support for fix for WebViews on modern Android versions (#1398)
- Implement a proper fix for tests failing when using native automation on
  Android + Flutter 3.10 (#1398). This replaces a workaround implemented in
  #1352.

This version requires version 2.0.1 of `patrol` package.

## 2.0.0

Patrol 2.0 is released!

- Read the changelog and migration guide [here](https://patrol.leancode.co/v2)
- Read the article about how Patrol 2.0 fixes the `integration_test` plugin
  [here](https://leancode.co/blog/patrol-2-0-improved-flutter-ui-testing)

This version requires version 2.0.0 of `patrol` package.

## 1.1.11

- Deprecate running test on many devices simultaneously (#1318)

## 1.1.10

- Fix `dart pub global activate patrol_cli` failing because of transitive
  dependency not following semver (#1290)

## 1.1.9

- Add support for Flutter 3.10 (#1254)
- Fix crashes on Windows (#1255)

## 1.1.8

- Fix analytics being always enabled (#1246)

## 1.1.7

- Fix `patrol develop` not attaching to the app on the other-than-first attached
  device (#1210)

## 1.1.6

- Default to "Yes" when asking for telemetry (#1201)

## 1.1.5

- Don't ask to collect analytics if running on CI (#1197)

## 1.1.4

**This version requires version 1.0.9 of the `patrol` package**

- Add optional telemetry (#1157), (#1182)
- Rewrite native test reporting (#1178)

## 1.1.3

- Add `--exclude` flag to `patrol test` (#1137)

## 1.1.2

- Fix `patrol test`/`patrol develop` being stuck after tests finish if `adb`
  executable is not in $PATH. Now an error is thrown (#1119)

## 1.1.1

- Fix bug when running on iOS (`.xctestrun` file couldn't be found) (#1111)
- Make `patrol develop` command visible (#1104)

## 1.1.0

- Automatically infer iOS-specific build options: `scheme` and `configuration`
  (#1090). The following options were removed from `patrol test` and `patrol
develop` commands: `--scheme`, `--xcconfig`, `--configuration`
- Add `patrol build android` and `patrol build ios` commands (#1097)

## 1.0.10

- Fix error when scheme name is not `Runner` (#1076)

## 1.0.9

- Fix "error while disposing" when SIGINT (CTRL+C) is received when waiting for
  app to start on physical iOS device (#1073)
- Fix `patrol build` crashing (#1074)

## 1.0.8

- Disable forwarding `q` from `patrol develop` to `flutter attach` because it's
  broken (#1069)
- Improve error when patrol develop is missing `--target` option (#1064)

## 1.0.7

- Fix disposing error when SIGINT (CTRL+C) is sent during `patrol develop`
  (#1057)

## 1.0.6

- Add `patrol develop` command which supports **Hot Restart** (#1057). It's not
  stable, but you can already try it out and report bugs.

## 1.0.5

- Add `patrol build` command to make it easier to build app binaries for cloud
  device farms (#1006). It's not stable, but you can already try it out and
  report bugs. Also, for now it only builds Android APKs.

## 1.0.4

- Make it possible to run x86-only iOS apps on the Simulator (#1005)
- Make it possible to define flavor per OS in `patrol` in `pubspec.yaml`
- Generate CLI completion in `$XDG_USER_HOME` instead of `$HOME` (#1002)

## 1.0.3

- Add `--no-uninstall` flag, which lets you not uninstall the apps after the
  tests finish (#983)

## 1.0.2

- Make output of `patrol test` much less verbose when test fails on Android.
  (#964)

  Run with `--verbose` to still see all the logs that were previously visible.

## 1.0.1+1

- Fix publish workflow (#955) (#956)

## 1.0.1

- Add shell completion (#950)
- Use automated publishing with GitHub Actions on pub.dev (#953)

## 1.0.0

- [Patrol 1.0 is
  released!](https://leancode.co/blog/patrol-1-0-powerful-flutter-ui-testing-framework)

## 0.9.4

- `patrol test`: Improve how external tool invocations are logged when running
  with `--verbose` (#906)
- `patrol test:` Fix `.xctrunner` app not being uninstalled after tests finish
  on iOS Simulator (#907)

## 0.9.3

- Add support for `flavor` in Patrol configuration block in `pubspec.yaml`
  (#892)
- Fix `patrol test` not propagating `PATROL_VERBOSE` (activated with `--verbose`
  flag) to the Flutter side (#892)

## 0.9.2

- Fix `patrol test` broken on Windows when running tests on Android (#889)

## 0.9.1

- Improve error message of `patrol test` when the `integration_test` directory
  doesn't exist (#876)
- Make `patrol test` run tests in a more predictable, `ls`-like order (#882)
- Fix `patrol test` incorrectly encoding `--dart-define` when running on Android
  (#885)
- Display name of currently running test file in top-left corner (#885)

## 0.9.0

- Enable `patrol test` for physical iOS devices (#863)
- Make it possible to specify `package_name` and `bundle_id` in `pubspec.yaml`
  (#868)

  If these values are set, the tool automatically uninstalls the app after every
  test. It's recommended to set them.

  Example:

  ```yaml
  dependencies:
    # ...

  dev_dependencies:
    # ...

  patrol:
    android:
      package_name: pl.leancode.awesomeapp
      app_name: Awesome App
    ios:
      bundle_id: pl.leancode.AwesomeApp
      app_name: Awesome App
  ```

## 0.8.6

- Uninstall app under test after `patrol test` (#848)

  This currently requires package name (on Android) and bundle identifier (on
  iOS) to be passed through respective arguments to `patrol test`. Soon it'll
  also be possible to define these values in `pubspec.yaml.

- Print helpful links when called without arguments (#865)
- Fix verbose output from Gradle having garbled newlines (#858)

## 0.8.5

- Add a deprecation warning to `patrol drive` command (#833)

  Use the new `patrol test` command. [See setup
  instructions](https://patrol.leancode.co/native/setup).

## 0.8.4

- When using `patrol test`, infer `--configuration` from `--flavor` when
  possible (#796)

- Fix `patrol test` on Windows (#805)

## 0.8.3

- Make `patrol test` more configurable (#791)

## 0.8.2+1

- Fix typo in changelog (#783)

## 0.8.2

- Add `patrol test` command (#731)

  `patrol test` runs tests natively (using Gradle on Android and `xcodebuild` on
  iOS). This command is hidden from `patrol --help` for now until we're sure it
  has the same features `patrol drive`, but you can already use it. In a future
  release, `patrol drive` will be deprecated, and in 1.0, `patrol drive` will be
  removed in favor of `patrol test`.

  [Learn more
  here](https://patrol.leancode.co/roadmap#why-is-patrol-drive-being-deprecated)
  about why we're deprecating `patrol drive`.

  [Learn more here](https://patrol.leancode.co/ci) about how to setup your
  project to use `patrol test`.

## 0.8.1

- Add `--label/--no-label` flag to `patrol drive`, that displays the test name
  over the running app, making it easier to identify which test is currently
  running (#701)

## 0.8.0

- Add support for Patrol Next (#646, #671)

## 0.7.17

- Add support for `NativeAutomator.swipe()` (#669)

## 0.7.16

- Add support for `--use-application-binary` argument for `patrol drive` (#667)

## 0.7.15

- Update `bootstrap` command to generate code working with `patrol` v0.9.0
  (#665)
- Display short name instead of UUID in test results when running on iPhone
  (#664)

## 0.7.14

- AutomatorServer:
  - Add 1 second delay after performing permission action on Android (#647)

## 0.7.13

- Improve output (#644)

## 0.7.12

- AutomatorServer:
  - Migrate gRPC server from Netty to OkHttp (#642)

## 0.7.11

- Print status of test runs after `patrol drive` finishes (#624)

## 0.7.10

- Print error message when screenshot fails on host side (#625)
- Perform internal refactoring to make testing the CLI easier (#626)

## 0.7.9

- Fix running tests that failed to build (#615)
- Fix rare crashes on slower machines caused by `activity` service not running
  on Android emulator (#615)

## 0.7.8

- Add support for `patrolIntegrationDriver` (#593)
- Remove port forwarding, which wasn't needed for some time (#597, #603)

## 0.7.7+1

- Fix `--dart-define`s being malformed (#589)

## 0.7.7

- Add support for optional `.patrol.env` file where `--dart-define`s can be
  stored to avoid typing them manually in `patrol drive` invocations (#585)

## 0.7.6+2

- Fix crashing on Windows (#586)
- Fix bug with tests running n^2 times instead of n times (#580)

## 0.7.6+1

- Fix crashing on Windows (#574)

## 0.7.6

- Add `--repeat` argument to `patrol drive`, which makes flake detection easier
  (#552)

## 0.7.5

- Reenable terminal animations (#521)
- Fix infinite wait when more than 2 Android devices are connected (#553)

## 0.7.4+1

- Fix `patrol doctor` crashing on Windows (#546)

## 0.7.4

- Print more useful info in `patrol doctor` (#541)
- Accept both device name and device ID for the `--device` argument to `patrol
drive` (#537)
- Wait for the `package` service to become active on Android before installing
  apk (#539, #540)

## 0.7.3+1

- Disable terminal animations to fix logs on the CI (#498)

## 0.7.3

- AutomatorServer:
  - Improve reliability of native interactions on iOS (#489)
  - Set minimum iOS version to 14.0 (#496)

## 0.7.2+1

- Fix too aggressive logging when downloading artifacts (#484)

## 0.7.2

- Make `--target` flag accept directories (#473)
- Use prebuilt artifacts when running on iOS Simulator (#465)
- Automatically download new artifacts during `patrol update` (#465)

## 0.7.1+3

- Minimize iOS artifact size (#469)

## 0.7.1+2

- Prebuild iOS artifacts for iPhones (#454)

## 0.7.1+1

- Add version to prebuild iOS artifacts (#460)

## 0.7.1

- Fix occasional crashes caused by Flutter's version prompt (#456)

## 0.7.0+1

- Build iOS artifacts on CI (#452, #452)

## 0.7.0

In this release, we've focused on stability, reliability, and reducing
flakiness.

- AutomatorServer:
  - Add timeouts when interacting with native UI (#437)
  - Implement `isPermissionDialogVisible()` method (#448)
  - Fix entering text into SecureTextField on iOS (#446)

## 0.6.15

- Fix trying to run on all attached devices (instead of only the first one) when
  no device is specified (#442)

## 0.6.14

- AutomatorServer:
  - Further improve error messages occuring on the native side (#429)

## 0.6.13

- AutomatorServer:
  - Print more info about errors occuring on the native side (#414)

## 0.6.12

- AutomatorServer:
  - Fix `denyPermission()` not working on iOS (#413)

## 0.6.11

- Improve stability (#397)
- AutomatorServer:
  - Rename `getNativeWidgets()` to `getNativeViews()` (#399)
  - Add `tapOnNotificationByIndex()`, `tapOnNotificationBySelector()`, and
    `closeHeadsUpNotification()` on iOS (#398)

## 0.6.10

- Fix artifacts being downloaded on every run on Linux and Windows (#392)
- Fix a small typo during `patrol drive` (#391)
- AutomatorServer:
  - Fix `getNativeWidgets()` crashing on Android (#393)

## 0.6.9

- AutomatorServer:
  - Fix handling permission prompts now working in some edge cases (#383)

## 0.6.8

- Improve update prompt (#377)
- AutomatorServer:
  - Remove remaining Objective-C code (#374)

## 0.6.7

- AutomatorServer:
  - Implement enabling and disabling cellular on iOS (#371)
  - Fix crash with trying to use non-existent `AutomatorServer.xcworkspace` when
    running tests on iOS (#371)

## 0.6.6+2

- Build iOS test runner artifact in GitHub Actions (#362)

## 0.6.6+1

- Download artifacts from GitHub Releases insted of LeanCode's Azure Storage
  (#363)

## 0.6.6

- Release updated `AutomatorServer`s (#338)

## 0.6.5

- Fix `--targets` argument to `patrol drive` (#330)

## 0.6.4

- Add the `targets` alias for `target` option for `patrol drive` (#314)
- Add the `devices` alias for `device` option for `patrol drive` (#314)
- Add the `dart-defines` alias for `dart-define` option for `patrol drive`
  (#314)
- Remove support for the `patrol.toml` config file (#313)

## 0.6.3

- Don't require `host` and `port` to be defined in `patrol.toml` or passed in as
  command-line arguments (#301)
- Print cleaner, more readable logs when native action fails (#295)

## 0.6.2

- Restart `flutter drive` on connection failure (#280)
- Rename `--devices` to `--device` to be more consistent (#280)
- Populate `homepage` field in `pubspec.yaml` (#254)

## 0.6.1

- Fix handling native permissions on older Android API levels (#260)

## 0.6.0+1

- Fix URL of artifact storage (#259)

## 0.6.0

- **Rename to patrol_cli** (#258)

## 0.5.3

- Add new `--wait` argument which accepts the number of seconds to wait after
  the test finishes (#251)
- Make `maestro drive` run all tests (#253)

## 0.5.2

- Migrate iOS AutomatorServer to a more stable HTTP server, which doesn't crash
  randomly (#220)
- Add new `packageName` and `bundleId` fields to `maestro.toml`
- Add new arguments to the tool: `--package-name` and `--bundle-id`

## 0.5.1

- Add support for handling native permission requests on Android (#232)
- Fix Android AutomatorServer suppressing all accessibility services (#235)

## 0.5.0

- Now `maestro_cli` will clean up after itself, either when it exits normally or
  is stopped by the user (#209):
  - port forwarding is automatically stopped
  - artifacts are automatically uninstalled
- `pod install` is automatically run when iOS artifacts are downloaded (macOS
  only) (#206)

## 0.4.4+3

- Fix not working on Windows because of `flutter` command not being found

## 0.4.4+2

- Fix problem with project not building because of a breaking change in
  `package:mason_logger` dependency

## 0.4.4+1

- Fix issue with CI

## 0.4.4

- Add support for physical iOS devices

## 0.4.3

- Fix bug with APKs failing to force install when certificates don't match, this
  time once and for all

## 0.4.2

- Fix bug with APKs failing to force install when certificates don't match

## 0.4.1

- Rename `MAESTRO_ARTIFACT_PATH` environment variable to `MAESTRO_CACHE`
- Add `maestro devices` command
- Some work made under the hood to enable support for iOS

## 0.4.0

- Support [maestro_test
  0.4.0](https://pub.dev/packages/maestro_test/changelog#040)

## 0.3.5

- Fix dependency resolution problem

## 0.3.4

- Improve output of `maestro drive`

## 0.3.3

- Fix a crash which occured when ADB daemon was not initialized

## 0.3.2

- Fix a crash which occured when ADB daemon was not initialized
- Make it possible to add `--dart-define`s in `maestro.toml`
- Fix templates generated by `maestro bootstrap`

## 0.3.1

- Automatically inform about new version when it is available
- Add `maestro update` command to easily update the package

## 0.3.0

- Add support for new features in [maestro_test
  0.3.0](https://pub.dev/packages/maestro_test/changelog#030)

## 0.2.0

- Add support for new features in [maestro_test
  0.2.0](https://pub.dev/packages/maestro_test/changelog#020)

## 0.1.5

- Allow for running on many devices simultaneously
- A usual portion of smaller improvements and bug fixes

## 0.1.4

- Be more noisy when an error occurs
- Change waiting timeout for native widgets from 10s to 2s

## 0.1.3

- Fix a bug which made `flavor` option required
- Add `--debug` flag to `maestro drive`, which allows to use default,
  non-versioned artifacts from `$MAESTRO_ARTIFACT_PATH`

## 0.1.2

- Fix typo in generated `integration_test/app_test.dart`
- Depend on [package:adb](https://pub.dev/packages/adb)

## 0.1.1

- Set minimum Dart version to 2.16.
- Fix links to `package:leancode_lint` in README

## 0.1.0

- Add `--template` option for `maestro bootstrap`
- Add `--flavor` options for `maestro drive`
- Rename `maestro config` to `maestro doctor`

## 0.0.9

- Add `--device` option for `maestro drive`, which allows you to specify the
  device to use. Devices can be obtained using `adb devices`

## 0.0.8

- Fix `maestro drive` on Windows crashing with ProcessException

## 0.0.7

- Fix a few bugs

## 0.0.6

- Fix `maestro bootstrap` on Windows crashing with ProcessException

## 0.0.5

- Make versions match AutomatorServer

## 0.0.4

- Nothing

## 0.0.3

- Add support for `maestro.toml` config file

## 0.0.2

- Split `maestro` and `maestro_cli` into separate packages
- Add basic, working command line interface with

## 0.0.1

- Initial version
