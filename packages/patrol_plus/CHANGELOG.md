<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 6.1.0

 - **FIX**(patrol_plus): warn about a --web-error-expect entry that matched nothing. ([bb03a826](https://github.com/Bdaya-Dev/patrol/commit/bb03a8264bafd332a0180d5dc5c51ef9adbf228c))
 - **FIX**(patrol_plus): tests no longer fail on a Mac or iPhone with a system proxy set. ([4b2a7075](https://github.com/Bdaya-Dev/patrol/commit/4b2a70759617c4f9c072fadcc618c830fd8f1bcd))
 - **FIX**(patrol_plus): the first test no longer fails with "A SemanticsHandle was active". ([f72f4759](https://github.com/Bdaya-Dev/patrol/commit/f72f47594f95e8dc81ff0f20d2ff791260cf9ab9))
 - **FIX**(patrol_plus): tap permission dialog buttons on iOS 27.2 and newer. ([16bc60f2](https://github.com/Bdaya-Dev/patrol/commit/16bc60f2f2c3f30c9a09a2e00164df602a70d741))
 - **FIX**(patrol_plus): give up on module loading only when it stops progressing. ([6ac1b0c5](https://github.com/Bdaya-Dev/patrol/commit/6ac1b0c5b2fd05eccd9fa53f02cc98c734034c48))
 - **FIX**(patrol_plus): give a web page's module loading its own time limit. ([a13db81f](https://github.com/Bdaya-Dev/patrol/commit/a13db81fe4a63549d141521641fbff2c94a9908f))
 - **FIX**: correct the --web-error-expect help and refuse a title @tag that two tests share. ([3474e701](https://github.com/Bdaya-Dev/patrol/commit/3474e701197b216fc806f62b7b59fbf0b8b24cd4))
 - **FIX**: handle the review findings on --results-json and runtime skips. ([09ddd184](https://github.com/Bdaya-Dev/patrol/commit/09ddd184d5cd7aebbd7e56c3ca4eada71d9eb745))
 - **FIX**(web): narrow --web-error-expect to one test, one endpoint and one status. ([e6114eb7](https://github.com/Bdaya-Dev/patrol/commit/e6114eb7bc117c606ecab37c7d7f22e863cd19e6))
 - **FIX**(patrol_plus): pass workers an empty argument list when nothing is disabled. ([d53adeb7](https://github.com/Bdaya-Dev/patrol/commit/d53adeb7a731fb376ef2ef1246240548d88403eb))
 - **FIX**(patrol_plus): let the web runner's test result type say skipped. ([2d3f1c60](https://github.com/Bdaya-Dev/patrol/commit/2d3f1c60cff6f5a4372c1aeccf157f2f3e281c05))
 - **FIX**(patrol_plus): count a runtime skip once and carry its reason. ([09afd903](https://github.com/Bdaya-Dev/patrol/commit/09afd90327a14f27f559ca43f5e2270799f4738f))
 - **FIX**(patrol_plus): report a test that called markTestSkipped() as skipped, not passed. ([960f3b3c](https://github.com/Bdaya-Dev/patrol/commit/960f3b3cf19c6a374c68426995b50f8ec0cf4ac1))
 - **FEAT**(patrol_cli_plus,patrol_plus): add --web-storage-partitioning for web tests. ([f8a07700](https://github.com/Bdaya-Dev/patrol/commit/f8a077001482429eb4dedd9de28c137d7c2513db))
 - **FEAT**(web): test-scoped expected web errors (--web-error-expect). ([d97cb61f](https://github.com/Bdaya-Dev/patrol/commit/d97cb61f9082dc8595af0f2b197f86c80df6a341))

- **FEAT**(patrol_plus): the web error check can expect an error that one test causes on
  purpose (`--web-error-expect`): one response status from one endpoint. It does not allow that
  status from another endpoint or in another test.
- **FIX**(patrol_plus): a test that skipped itself while it ran, with `markTestSkipped()`, was
  reported as passed on every platform: package:test counts a skip as passing, and that is what
  Patrol reported. It is now reported as skipped: XCTSkip on iOS and macOS (the `.xcresult`
  records it as Skipped), a failed assumption on Android, a skip in the desktop `Results:` line
  and in Playwright, and `⏩` in patrol's own summary, which counts it once (patrol_log_plus closes
  the started test with the skip). The reason given to `markTestSkipped()`, also from a
  `setUp`, is the skip message on Android, iOS, macOS and web; the desktop runner reports only
  the count. A CI gate that fails on unexpected skips will now see these tests.
- **FEAT**(patrol_plus): the web runner can keep Chromium's third-party storage partitioning on,
  for `patrol_plus test --web-storage-partitioning`.
- **FIX**(patrol_plus): a web page whose debug-build scripts never loaded could take a test's whole
  time limit. A load that stops progressing now logs the scripts that failed or did not answer and
  loads the page once more before any test code runs; the report notes the reload. A slow load that
  keeps progressing may use up to 80% of the test's time. The wait for the
  app to initialise now ends at `--web-init-timeout` (120 seconds by default); raise it if your app
  starts more slowly.

## 6.0.0

- **BREAKING**(patrol_plus): the web runner writes the json and junit reports to
  `<report-dir>-machine-reports/` instead of inside the html report folder, which the html
  reporter clears when it finishes.
  Migration: `<report-dir>/results.json` is now `<report-dir>-machine-reports/results.json`, and
  `<report-dir>/results.xml` is now `<report-dir>-machine-reports/results.xml`. With the default
  report folder, read `playwright-report-machine-reports/` instead of `playwright-report/`.

 - **FIX**(patrol_plus): clear the boot test timer, and document a timeout of 0. ([700be075](https://github.com/Bdaya-Dev/patrol/commit/700be07525b7294693126fcbb04b704070d4aba5))
 - **FIX**(patrol_plus): treat a web auth flow timeout of 0 as no timeout. ([10d05fde](https://github.com/Bdaya-Dev/patrol/commit/10d05fdee447dead49811c97f4ebbc41c9ab7bc4))
 - **FIX**(patrol_plus): retry a failed redaction registration; mask loaded iframes. ([20a35806](https://github.com/Bdaya-Dev/patrol/commit/20a358066c11efa0f075c46e122309176581adb1))
 - **FIX**(patrol_plus,patrol_cli_plus): redact every page of the context and close audit gaps. ([aa5cf829](https://github.com/Bdaya-Dev/patrol/commit/aa5cf8291df067607acb1b140af6d98ee3ad6b83))
 - **FIX**(patrol_cli_plus,patrol_plus): keep machine reports out of a report dir with a trailing slash. ([28d7fe20](https://github.com/Bdaya-Dev/patrol/commit/28d7fe206f59a60850834393f2770f2435fe71c4))
 - **FIX**(patrol_plus): report a test even when its error's toString() throws. ([08843217](https://github.com/Bdaya-Dev/patrol/commit/0884321722a9407ad04216671ee6779aef3d52b1))
 - **FIX**(patrol_plus): bound the web semantics click and create the coverage directory before writing. ([ea934d2d](https://github.com/Bdaya-Dev/patrol/commit/ea934d2db1f5fb33505efb3fd3304759aa6114d2))
 - **FIX**(patrol_plus): don't cut a surrogate pair at the 64 KiB details cap. ([02af2993](https://github.com/Bdaya-Dev/patrol/commit/02af2993300866d37d95d7405bae961a864d4781))
 - **FIX**(patrol_plus): review of [#78](https://github.com/Bdaya-Dev/patrol/issues/78) — test the binding wiring, cap the details, iOS hint. ([dd1fc2f1](https://github.com/Bdaya-Dev/patrol/commit/dd1fc2f1f8e19154101ab3ae041af103e2bf6c36))
 - **FIX**(patrol_plus): fillSecret waits like fill() and resolves a <label> to its control. ([9893a74c](https://github.com/Bdaya-Dev/patrol/commit/9893a74c5430179d8937c94b157d54a7c9f3a712))
 - **FIX**(patrol_cli_plus): test the [#61](https://github.com/Bdaya-Dev/patrol/issues/61) pass/fail decision; type-check web_runner in CI. ([479584f0](https://github.com/Bdaya-Dev/patrol/commit/479584f09622c7e32cc820a549ade66b40dfe251))
 - **FIX**(patrol_plus,patrol_cli_plus): repeatable --web-redact-selector; keep the password out of report step titles. ([2b80c440](https://github.com/Bdaya-Dev/patrol/commit/2b80c4400711726704349ebed61590c1179a9727))
 - **FIX**(patrol_cli_plus): always install the Playwright browser; document the report move. ([6c108b7b](https://github.com/Bdaya-Dev/patrol/commit/6c108b7be24d8dc7ec57cb55d247804411759213))
 - **FIX**(patrol_plus): report the Dart error when a test fails outside FlutterError.onError. ([be64df8a](https://github.com/Bdaya-Dev/patrol/commit/be64df8ae1f49654c3c2f9b6d14ae6c79e9e5fbc))
 - **FIX**(patrol_plus): correct the SwiftPM product comment and log the fix. ([28c2a5fa](https://github.com/Bdaya-Dev/patrol/commit/28c2a5fa1d7d9c6a103df0f4704bfefab10fcc23))
 - **FIX**(patrol_plus): make desktop findElements return elements on Windows. ([29d41854](https://github.com/Bdaya-Dev/patrol/commit/29d4185439d2bafc201b8bb63fbe88eb015adcea))
 - **FIX**: build the e2e app with Flutter 3.50 on iOS, macOS and Windows. ([e7a488a8](https://github.com/Bdaya-Dev/patrol/commit/e7a488a8c037f83f5d0c2ff9faae4663032b92c7))
 - **FIX**: adapt fork code to the upstream sync. ([03a236ff](https://github.com/Bdaya-Dev/patrol/commit/03a236ff1adad0a22cd086b5febc30dd2f478ebf))
 - **FIX**(patrol_plus): redact the deployed-URL smoke path, extend trace warning. ([d83894b3](https://github.com/Bdaya-Dev/patrol/commit/d83894b3742fa0f94c859d409cee009fbc561fc7))
 - **FIX**(patrol_plus): fail closed per-selector, narrow trace redaction claims. ([cfb5e403](https://github.com/Bdaya-Dev/patrol/commit/cfb5e403f77b2b10dbcf3139928759e65fcc664d))
 - **FIX**(patrol_cli_plus,patrol_plus): results/report dirs resolve to the caller's cwd, json/junit reporters no longer collide with html, skip redundant npm/playwright installs. ([952d8fb8](https://github.com/Bdaya-Dev/patrol/commit/952d8fb8476bb131c43be5e163e5bb3df568c56f))
 - **FIX**(patrol_plus,patrol_cli_plus): derive web test summary from real per-test results ([#61](https://github.com/Bdaya-Dev/patrol/issues/61)). ([31079adc](https://github.com/Bdaya-Dev/patrol/commit/31079adc874c24a11229a95c699df31f2a996216))
 - **FEAT**(patrol_plus,patrol_cli_plus): on-by-default artifact secret redaction. ([c56de2f2](https://github.com/Bdaya-Dev/patrol/commit/c56de2f2582dda0a23e943cf8076b208c6b54aca))
 - **DOCS**(patrol_plus): changelog for the boot test timeout of 0. ([e4b4fe01](https://github.com/Bdaya-Dev/patrol/commit/e4b4fe01abac386da147081ae6fcef7bf0e3df0c))
 - **DOCS**(patrol_plus): changelog for the web semantics and coverage directory fixes. ([3cd4ada0](https://github.com/Bdaya-Dev/patrol/commit/3cd4ada05db28cc018d63a1613397eb5fda6c330))

- Also ships the upstream Patrol changes listed under 4.10.0, 4.11.0 and 4.12.0 below. They reach patrol_plus for the first time in this release.
- **FIX**(patrol_plus): a web auth flow with `timeoutMs: 0` and a `bootTestName` failed at once
  with "did not resolve within 0ms". 0 now means no timeout, as it does for the rest of the flow.
- **FEAT**(patrol_plus): on-by-default artifact secret redaction. Every
  `input[type="password"]` plus any selector added via
  `--web-redact-selector` is covered by a live, position-tracking DOM
  overlay for the whole page lifetime, so it is masked in every captured
  PIXEL artifact — screenshot (automatic or manual) and video frames —
  not just one-off `page.screenshot({ mask })` calls, which have no
  equivalent for video and don't exist at all for the automatic
  on-failure screenshot. Works even when the real pixels are painted
  onto a `<canvas>` (Flutter's CanvasKit renderer) rather than styled
  DOM, since the overlay is drawn on top using the matched element's own
  `getBoundingClientRect()` rather than relying on that element's own
  visual rendering. Also covers the deployed-URL smoke path
  (`--web-base-url` / `smokeTest.spec.ts`), so a signed-in smoke flow
  driven by `--web-smoke-flow-module` gets the same masking as the normal
  instrumented flow. Does NOT reach a `--web-trace` — Playwright records
  action arguments and DOM snapshots verbatim, so a typed password can
  still appear there in plaintext; combining `--web-trace` with
  `--web-auth-flow`/`--web-auth-flow-module`/`--web-smoke-flow-module` now
  logs a warning for this reason. Also fixed: an invalid
  `--web-redact-selector` entry now fails the run loudly instead of
  silently disabling masking for every selector, including the default
  password one. The `--web-auth-flow` prelude also fills the password
  without putting it into a Playwright step title, which the html report
  would otherwise show as `Fill "<password>"`; a custom
  `--web-auth-flow-module` or `--web-smoke-flow-module` that calls
  `.fill()` on a secret still puts it there. Verified with a real-screenshot, real-pixel test
  (`sensitiveRedaction.browser.test.ts`) against a password input, a
  displayed-text secret, and a canvas-painted secret. On by default;
  disable with `--no-web-redact-artifacts`. New file:
  `web_runner/tests/sensitiveRedaction.ts`. The overlay covers every page
  of the test's browser context and their iframes, including pages and popups
  the test opens and the attached Chrome of `patrol develop`, and `--web-redact-color` must
  be fully opaque. Not covered: the browser's top layer (a modal `<dialog>`
  or popover is drawn above the mask), elements inside shadow roots, and a
  secret painted on a page's very first frame.
- **FIX**(patrol_plus): a Dart test that failed outside `FlutterError.onError` (a timeout, an
  error in `setUp`, an error reported after the test body completed) reached the native runner
  with no details: Android printed `Dart test failed: <name>` followed by `null`, and iOS
  printed `(null)`. Patrol now sends the errors the test recorded, with their stack traces,
  capped at 64 KiB. When there are still no details, Android and iOS say the Dart error is in
  the device log. An error whose `toString()` throws is reported by its type.
  ([#77](https://github.com/Bdaya-Dev/patrol/issues/77))
- **FIX**(patrol_plus): the web runner drops trailing `/` or `\` separators from the html
  report folder before it derives the json and junit folder, so a report folder given as
  `/ci/report/` no longer puts those reports inside the html folder, which gets cleared.
- **FIX**(patrol_plus): the web runner no longer hangs for the full test timeout while
  enabling Flutter web semantics. On Flutter 3.50 the engine removes
  `<flt-semantics-placeholder>` as soon as semantics turn on by any other route (the
  framework's first semantics update, `ensureSemantics()`, a screen reader). The runner waited
  for the placeholder, then called `dispatchEvent("click")` without a timeout, which waits for
  the element without bound; if the engine had removed it in between, the first test of a
  worker sat in page setup until the 15 minute test timeout. The click now has the same
  timeout as the wait, and the step first checks whether the semantics DOM is already
  populated, which also stops the 15 s wait (and the misleading "Could not enable CanvasKit
  semantics" warning) on pages where semantics are already on.
- **FIX**(patrol_plus): `--coverage` on web no longer fails with `ENOENT` when it writes
  `coverage-summary.json` (or appends zero-fill stanzas to `lcov.info`) after a run in which no
  test produced coverage data. The coverage directory is created first.
- **FIX**(patrol_plus): fix #61 — web test summary could report a failed run
  as green. `playwright.config.ts` now always includes an internal,
  always-on JSON reporter (independent of whatever `--web-reporter` the
  caller chose) that gives `patrol_cli_plus` Playwright's own ground-truth
  `stats.{expected,unexpected,flaky,skipped}` counts. A harness-level
  failure (e.g. the F-B error gate throwing from fixture teardown AFTER the
  Dart test body already logged a `PATROL_LOG` success entry) is now
  correctly reported as a failure — confirmed live: a test whose body
  completes (logging success) followed by a throwing `test.afterEach`
  reports Playwright's `stats.unexpected: 1`, which a `PATROL_LOG`-only
  reader would have missed entirely.
- **FIX**(patrol_plus): apps that build with Swift Package Manager failed to resolve packages
  with `product 'patrol-plus' required by package 'fluttergeneratedpluginswiftpackage' ... not
  found in package 'patrol_plus'`, because Flutter links a plugin's SwiftPM product by its
  hyphenated name. `Package.swift` now declares `patrol-plus` as well as `patrol_plus`. Affects
  every released `patrol_plus` up to 5.8.0 on iOS and macOS with SwiftPM enabled; CocoaPods
  builds were not affected.
- **FIX**(patrol_plus): `$.platform.desktop.findElements()` returned an empty list on Windows,
  and reading an element it returned threw a type error on Windows and Linux.
- Replace `custom_lint` with `leancode_lint` 28, which runs as an analyzer plugin, and fix the new lint warnings. No behavior changes. (#3523)
- Fix `patrol develop` never reporting the end of a run, so `patrol mcp` waited for it until the timeout,
  when the file ends with skipped tests, a skipped group or a test that is not a `patrolTest`, or
  skips every test. The last test that runs reports the end, and a test whose `setUp` throws or a
  `setUpAll` that throws is reported as failed. (#3460)
- Fix web test discovery failing with `page.goto: Timeout 30000ms exceeded` when a debug web build
  takes longer than 30 s to load, for example on a small CI runner. The setup navigation now waits
  up to 300 s, like the runner's other waits for the app. (#3389)
- Agent skills: `patrol-write-test` now covers the state a restart of a running session keeps,
  what a failed run leaves behind, what a new session resets, assertions that cannot fail, steps a test does not need, and
  `settlePolicy` on screens with never-ending animations.
- Fix web tests failing on Ubuntu 26.04 (now `ubuntu-latest` on GitHub Actions) with "Playwright does
  not support chromium on ubuntu26.04-x64", by updating Playwright to 1.61.1, which also moves web
  tests to Chromium 149. This also fixes `npx playwright install` hanging while extracting Chromium
  on Node.js 26 and newer Node.js 24 releases. With `--web-reporter junit`, some failures are now
  reported as `<error>` instead of `<failure>` in the XML.
- `--full-isolation` deletes the app on iOS in seconds instead of minutes. Patrol no longer waits
  for the home screen to stop animating after every step, and waits for each button of the deletion
  instead. When it cannot delete the app, the test fails instead of running in the previous install.
  (#3416)
- Add native screenshots on iOS: `screenshot_on_failure: true` and `$.takeNativeScreenshot('tag')`
  now work on simulators and physical devices. See the
  [docs](https://patrol.leancode.co/cli-commands/test#on-ios). (#3271)

## 5.8.0

 - **FEAT**(patrol_plus,patrol_cli_plus): auto-enable CanvasKit semantics for every web test ([#64](https://github.com/Bdaya-Dev/patrol/issues/64)). ([74406bfe](https://github.com/Bdaya-Dev/patrol/commit/74406bfe46346395c08401bb732273c3e6f0e35a))
 - **FEAT**(patrol_plus,patrol_cli_plus): deployed-URL smoke mode (--web-base-url) ([#62](https://github.com/Bdaya-Dev/patrol/issues/62)). ([5fc9cf7d](https://github.com/Bdaya-Dev/patrol/commit/5fc9cf7db899d9f13aecf5288224483fceb63c59))

- **FEAT**(patrol_plus): deployed-URL smoke mode (F-URL) — `--web-base-url`
  skips building and serving a local Flutter web app and instead runs web
  tests directly against an already-deployed site (e.g. a production bundle
  or a preview/staging deployment), so a canary can verify what a real
  hosting/CDN actually serves. Because the deployed build is almost certainly
  not compiled with the Patrol test harness, native finders are unavailable in
  this mode — drive it with the new `--web-smoke-flow-module` (a Node/TS
  module receiving the real Playwright `page`, mirroring
  `--web-auth-flow-module`'s escape hatch), or rely on the built-in check
  alone (Flutter engine mounts, no un-allowlisted browser error on first
  load). Also auto-enables the CanvasKit semantics/accessibility tree before
  handing control to the caller's module. New files: `web_runner/tests/
  canvasKitSemantics.ts`, `smokeFlow.ts`, `smokeTest.spec.ts`.
- **FEAT**(patrol_plus): auto-enable CanvasKit semantics in the normal web
  flow too — every `patrol test` web run now dispatches a click on the
  `flt-semantics-placeholder` host element before each test's body runs,
  switching on Flutter's accessibility/semantics tree (otherwise off by
  default, so `page.getByRole()` etc. previously saw nothing until a consumer
  hand-rolled this click themselves). A no-op on the HTML renderer. On by
  default; disable with `--no-web-auto-semantics`.

## 5.7.0

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))
 - **FEAT**(patrol_plus): native screenshot and screen recording on Android ([#48](https://github.com/Bdaya-Dev/patrol/issues/48)). ([1b878565](https://github.com/Bdaya-Dev/patrol/commit/1b87856572c722d74e756f1812ef733c5e9235fd))

## 5.6.4

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.6.3

 - **FIX**(patrol_plus): install the textinput mock on web so enterText delivers text ([#43](https://github.com/Bdaya-Dev/patrol/issues/43)). ([833ff0ed](https://github.com/Bdaya-Dev/patrol/commit/833ff0ed0ca64356821af84bc83f40d8190f1430))

## 5.6.2

- Fix `enterText` silently writing nothing on Flutter web. `PatrolBinding.registerTestTextInput`
  was `false` on every platform, and on web nothing else installs the `flutter/textinput` mock,
  so `tester.enterText` completed normally and delivered no text — the field kept its previous
  value and any validator on it fired. It now returns `kIsWeb`: still false on native (where
  Patrol drives the real keyboard through native automation and the mock would intercept text
  meant for it), true on web.

## 5.6.1

 - **FIX**(patrol_plus): guard Xcode-26 RunnerUITests Swift-linking for Swift pods. ([c1179a16](https://github.com/Bdaya-Dev/patrol/commit/c1179a16e62da885b397f776dea5dd60233ca509))
 - **FIX**(patrol_plus): make Xcode-26 iOS CI green by suppressing benign XCUITest lifecycle failures. ([332ab76a](https://github.com/Bdaya-Dev/patrol/commit/332ab76a65a09138b4babfecdbeee1b7776606c5))

## 5.6.0

 - **FIX**(patrol_plus): address CodeRabbit findings on PR [#34](https://github.com/Bdaya-Dev/patrol/issues/34). ([b40c18e0](https://github.com/Bdaya-Dev/patrol/commit/b40c18e0c263b3102dca72267e22e203e21e680f))
 - **FEAT**(patrol_plus): --web-auth-flow-module registration escape hatch (F-A). ([cd63e926](https://github.com/Bdaya-Dev/patrol/commit/cd63e92660f7ae5f0a0cc15b0ac9cdc8bbc08fad))
 - **FEAT**(patrol_plus): fix auth-prelude boot timing + session-cache reuse (F-A phase 1 fix). ([eeb075bd](https://github.com/Bdaya-Dev/patrol/commit/eeb075bdb35a5b2f10f640a785dc2c0c3c933499))

## 5.5.0

 - **FEAT**(patrol_plus): cross-origin auth prelude (--web-auth-flow) (F-A phase 1) ([#31](https://github.com/Bdaya-Dev/patrol/issues/31)). ([b74a56d1](https://github.com/Bdaya-Dev/patrol/commit/b74a56d10e63efdc2da5cd3f3bd8eb594c87a413))

## 5.4.1

 - **FIX**(patrol_plus): resolve dart2js --profile source-map schemes for web coverage ([#29](https://github.com/Bdaya-Dev/patrol/issues/29)). ([09754021](https://github.com/Bdaya-Dev/patrol/commit/0975402110684ecbd783264c852a5a8038bdf296))

## 5.4.0

 - **FEAT**(patrol_plus): coverage report emission for scoped runs ([#26](https://github.com/Bdaya-Dev/patrol/issues/26)). ([c941475d](https://github.com/Bdaya-Dev/patrol/commit/c941475d928f6fea8635c4e2a6e8d1444d170dc2))

## 5.3.0

 - **FEAT**(patrol_plus): in-flow-safe resize + setLocale native actions ([#22](https://github.com/Bdaya-Dev/patrol/issues/22)). ([6bf73ed7](https://github.com/Bdaya-Dev/patrol/commit/6bf73ed7ce737a9259885567b7a87a9685593a02))

## 5.2.0

 - **FEAT**(patrol_plus): web error gate (--web-error-detection) ([#21](https://github.com/Bdaya-Dev/patrol/issues/21)). ([35fa4e91](https://github.com/Bdaya-Dev/patrol/commit/35fa4e912bf8d15f045695b9b451998e02eb5b64))

## 5.1.2

 - **FIX**(patrol_plus): pin web runner browser locale to en-US (Flutter engine parseBrowserLanguages crash). ([bd557671](https://github.com/Bdaya-Dev/patrol/commit/bd557671410178a14dcbb7c2a19b0912c13873db))

## 5.1.1

 - **FIX**(patrol_plus): make terminate-suppression wording OS-agnostic. ([7b252556](https://github.com/Bdaya-Dev/patrol/commit/7b2525564cf0fcc351d992f0408594b864af5e9e))

## 5.1.0

 - **FEAT**(patrol_plus): web runner filters the discovered test list by `--tags`/`--exclude-tags` (via `PATROL_WEB_GREP`/`PATROL_WEB_GREP_INVERT`) before sharding; an empty match falls through to the existing "no tests assigned" placeholder instead of failing. ([77896d10](https://github.com/Bdaya-Dev/patrol/commit/77896d10a5b77bd54ff562e85a7e47d32b7dc754))

## 5.0.4

 - **FIX**(patrol_plus): make iOS per-test relaunch robust on Xcode-26 / iOS-26 simulator ([#10](https://github.com/Bdaya-Dev/patrol/issues/10)). ([9aab2f34](https://github.com/Bdaya-Dev/patrol/commit/9aab2f34c5de347ee59050a642ebac619b3c067c))
 - **DOCS**(patrol_plus): add commit hash link to 5.0.3 changelog entry (melos format). ([965dfc06](https://github.com/Bdaya-Dev/patrol/commit/965dfc06bdc1eb535673f09ebab4057816d0b31f))

## 5.0.3

 - **FIX**(patrol_plus): per-test `initialise()` now skips the 60s DDC detection wait on subsequent calls (profile/release/WASM builds). globalSetup writes `.patrol_build_mode.json` after the first DDC detect; each Playwright worker reads it and skips the wait if `isDDC=false`. Without this, every test burned 60s on the DDC detect — with `--web-timeout=120s` this left only 60s for Flutter boot + test body, causing the test timeout to fire during `waitForFunction(__patrol__onInitialised)`, Playwright closing the page, and the same "Target page, context or browser has been closed / Total: 0" failure that 5.0.2 fixed in globalSetup but left present in the per-test setup phase. Fixes #6. ([21921ca0](https://github.com/Bdaya-Dev/patrol/commit/21921ca03))

## 5.0.2

 - **FIX**(patrol_plus): web init no longer reports a spurious "Total: 0" by capping the `$dartRunMain` (DDC-detection) `waitForFunction` timeout at `min(initTimeout, 60s)`. Previously `initTimeout` (e.g. `PATROL_WEB_INIT_TIMEOUT=300s`) was used for that wait; in profile/release/WASM builds `$dartRunMain` never appears, so the wait ran until the per-test `--web-timeout` (e.g. 120s) fired and Playwright closed the page — the catch then swallowed the "Target page, context or browser has been closed" error and the subsequent `waitForFunction(__patrol__onInitialised)` rethrew on the dead page, so PatrolLogReader saw zero Dart test events. With the cap, in profile mode the detection fails fast (≤60s) while the page is alive and `__patrol__onInitialised` (set by the auto-executing dart2js bundle) is found; in DDC mode 60s is comfortably enough for all modules to load from localhost. Fixes #6. ([0d575b2d](https://github.com/Bdaya-Dev/patrol/commit/0d575b2d22637b6f2bc5a9e769f90186bffd2a6a))
 - **FIX**(patrol_plus): make web `--web-shard` deterministic and immune to the flaky empty-shard "Total: 0" hang. globalSetup now persists the discovered test list to a worker-safe file (`.patrol_tests.json`) instead of relying solely on the `PATROL_TESTS` env mutation, which does not cross Playwright's main->worker process boundary. `test.spec.ts` round-robin self-shards on `PATROL_WEB_SHARD` (disjoint subsets, exact union, balanced, never empty while shards <= test count), native Playwright `shard` is removed to avoid double-sharding, and an over-provisioned shard registers a passing placeholder so the run exits 0 instead of idling to the global timeout.

## 5.0.1

 - **FIX**(patrol_plus): honour --web-init-timeout in web test discovery and fail loudly on 0 tests. ([c9d76e25](https://github.com/Bdaya-Dev/patrol/commit/c9d76e25d6179cafd381dcbbc8d4ecb822bcbd48))

## 5.0.0

- Fork of `patrol` as `patrol_plus` for independent pub.dev publishing.
- Bump version to 5.0.0 to align with the patrol_plus ecosystem.
- Depends on `patrol_finders_plus` and `patrol_log_plus`.

## 4.12.0

- Add Android code coverage for runs with the test orchestrator's `clearPackageData:true` on
  Android 12+: each test's coverage is appended to the coverage file as the `shell` user, so it no
  longer stops at the first test. `patrol coverage pull` needs `patrol_cli` 4.10.0 or newer to read
  the per-test runs. See the
  [docs](https://patrol.leancode.co/documentation/integrations/browserstack#dart-code-coverage-android).
  (#3359)
- Add `includeInvisibleNodes` to `$.platform.android.getNativeViews()` to keep the nodes some
  WebViews report as invisible, and `AndroidNativeView.isVisibleToUser` to tell them apart. (#3287)
- Add screenshots on web: `$.takeNativeScreenshot('tag')` and `screenshot_on_failure`. See the
  [docs](https://patrol.leancode.co/cli-commands/test#on-web). (#3047)
- Add R8 consumer rules to the Android plugin, so release-mode tests with minification enabled no
  longer need app-side keep rules for Patrol and the test runners, including `AndroidJUnit4` for the
  tests that build-time discovery generates. (#3334)
- Remove the placeholder `GoogleService-Info.plist` and `google-services.json` from the example
  app, so security scanners no longer flag the published package. (#3360)
- Import `package:flutter/widgets.dart` instead of `package:flutter/material.dart`, which Flutter
  3.47+ deprecates in favour of `package:material_ui`. (#3399)

## 4.11.0

- Add macOS platform automation via `$.platform.macos`: `tap` and `waitUntilVisible` for native
  views, `isAlertVisible` and `tapAlertButton` for `NSAlert`, and `tapMenu` for the application
  menu bar. See the
  [docs](https://patrol.leancode.co/documentation/native/feature-parity#macos-specific-features).
  (#3251)
- Add experimental `$.platform.mobile.setFoldPosture`, which folds and unfolds a foldable device:
    - on Android 12+, a foldable device or emulator; `$.platform.android.resetFoldPosture` gives
      the posture back to the hinge.
    - on iOS, a foldable simulator, also by angle with `$.platform.ios.setHingeAngle`. It works only
      on simulators run by `patrol test` or `patrol develop`. Requires `patrol_cli` 4.9.0 or newer.
      (#3336)
- Add Dart code coverage for BrowserStack and other Android device farms (emulator.wtf, Firebase
  Test Lab). Build with `--dart-define=PATROL_BS_COVERAGE=true` and
  `--dart-define=PATROL_BS_COVERAGE_PACKAGES=^package:my_app/`, and the Android test runner merges
  Dart line coverage into the JaCoCo `.ec` file the farm collects, counting never-executed lines
  the way `flutter test --coverage` does. `patrol coverage pull` (`patrol_cli` 4.9.0 or newer)
  splits it into `jacoco.exec` and `patrol_lcov.info`. See the
  [docs](https://patrol.leancode.co/documentation/integrations/browserstack#dart-code-coverage-android).
  (#3066)
- Bundle the Patrol [agent skills](https://github.com/leancodepl/patrol/tree/master/skills) with
  the package. Install them with
  `dart run skills@ get --agent claude -p patrol -s patrol-setup -s patrol-write-test` (or
  `--agent cursor`, …) on Dart 3.12+; see the catalog for the other skills and older SDKs. (#3299)
- Add the `patrol-migrate-from-maestro` agent skill: migrates Maestro UI flows to Patrol tests,
  with a Maestro-to-Patrol command mapping. (#3317)
- Allow `equatable` 3.x by widening the constraint to `>=2.1.0 <4.0.0`, and require `patrol_log`
  ^0.10.2, which allows it too. Apps still on `equatable` 2.x keep resolving. (#3322)
- Fix failure messages of tests run in profile or release mode showing
  `Instance of 'FlutterErrorDetails'` instead of the actual error. (#3325)
- Fix `web_runner` ignoring its 60 s / 120 s / 300 s waits for the app to initialise, report its
  tests and expose `__patrol__runTest`: Playwright's 30 s default applied instead, so slow first
  loads failed. (#3307)
- Fix the web runner ignoring `--web-ignore-https-errors` while it reads the list of tests, which
  ended a run against an https web server with `Total: 0`. (#3314)

## 4.10.0

- Build-time test discovery (experimental): replace the `STATIC_BEGIN`/`_END` pair in
  `RunnerUITests.m` with `PATROL_INTEGRATION_TEST_IOS_RUNNER_STATIC_BASE(RunnerUITests)`. Requires
  `patrol_cli` 4.8.0 or newer. See the
  [docs](https://patrol.leancode.co/documentation/ci/build-time-test-discovery).
- Add `patrolTargetPlatform`, for deciding whether a test is registered. (#3241)
- Add opt-in native failure screenshots and `$.takeNativeScreenshot('tag')` on Android. Requires
  `patrol_cli` 4.8.0 or newer. See the
  [docs](https://patrol.leancode.co/cli-commands/test#screenshots). (#3222)
- Add Korean (ko) language support for native OS interactions. (#2303)
- Fix third-party `AccessibilityService`s being suppressed during the test session, which regressed
  in 4.8.0. Configurable with `AndroidAutomatorConfig.dontSuppressAccessibilityServices`. (#3227)
- Fix every test running twice under tools that instrument the APK directly (Firebase Test Lab,
  saucectl, emulator.wtf, Marathon) with build-time test discovery on Android.
- Fix a test name containing `/` crashing Android Test Orchestrator. (#3259)
- Fix a run hanging on a test the app skips or doesn't have. (#3241)
- Fix `Failure.details` being `null` for exceptions thrown after the test body. (#3252)
- Fix `pickImageFromGallery` on Android API 36. (#3254)
- Fix uncaught exceptions passing silently in `patrol develop`. (#3200)

## 4.9.0

- Fix macOS builds failing with `module 'PatrolImpl' not found` under Swift Package Manager (#3177). The public `patrol` module no longer `@import`s the Swift implementation; `PatrolPlugin` is ObjC and macro-facing types are declared as ObjC interfaces in the umbrella, so app builds and RunnerUITests keep working with a single `@import patrol` / `import patrol`.
- Add Marathon integration for running Patrol tests on Android and iOS simulators. See the [Marathon integration guide](https://patrol.leancode.co/documentation/integrations/marathon).
- Support build-time test discovery: add the static iOS runner macros
  (`PATROL_INTEGRATION_TEST_IOS_RUNNER_STATIC_BEGIN`/`_END`), so each Dart test can be compiled
  into a real native test instead of being registered after the app launches. (#3197)
- Fix `AndroidNativeView.visibleBounds` always having zero height. (#3202)
- Collect Chrome JavaScript coverage in the web runner when `patrol test --coverage` runs on the web platform.

## 4.8.0

- Wire additional Playwright browser launch and context options into the web runner config, configurable through the matching `patrol_cli` `--web-*` flags: (#3155)
  - channel
  - executable path
  - slow-mo
  - Chromium sandbox
  - downloads path
  - ignore default args
  - proxy
  - browser timeout
  - traces dir
  - bypass CSP
  - ignore HTTPS errors
  - offline
  - HTTP credentials
  - extra HTTP headers
  - screenshot
  - trace
  - storage state
  - accept downloads
- Add support for Patrol extensions. (#3160)
- Bump ktor packages. (#3187)
- Fix incorrect test description in the failure log entry when a test fails in `patrol develop` (hot restart) mode. (#3167)

## 4.7.1

- Add a Swift Package Manager support note to the README.

## 4.7.0

- Add Swift Package Manager (SPM) support for iOS and macOS. CocoaPods remains supported for projects that have not migrated to SPM.
- Fix iOS/macOS regular app builds failing with undefined XCTest symbols when using SPM.
- Add multi-tab browser support for web tests: `openNewPage`, `closePage`, `switchToPage`, `switchToInitialPage`, `getPages`, `getCurrentPage`, `getCurrentPageUrl`, `waitForPopup`. (#2871)
- Fix `patrol develop` on iOS Simulator timing out after ~6 minutes with "Test runner never began executing tests after launching". Requires a matching `patrol_cli` version that sets `PATROL_DEVELOP`. (#3139)
- Fix iOS tests failing on devices whose name contains a comma.
- Fix a crash when an `IOSSelector` has no arguments needed for creating `NSPredicate` for textfield. (#3053)
- Fix macOS build by implementing `sendKeyboardEnter` in `MacOSAutomator`. (#3105)
- Add `sendKeyboardEnter` method for `MobileAutomator`. (#2748)
- Add Japanese (ja) language support for native OS interactions.
- Migrate Japanese text resources to SPM (#3128)
- Use HttpMultiServer and Ktor for handling raw HTTP requests. (#2645)
- Migrate to built-in Kotlin (#3084).
- Bump `equatable` to `^2.1.0` and migrate generated platform contracts from deprecated `EquatableMixin` to `with Equatable`.
- Bump `patrol_finders` to `^3.6.0`.
- Bump `patrol_log` to `^0.10.0`.

This version requires version `4.5.0` of `patrol_cli` package.

## 4.6.1

- Fix changelog

## 4.6.0

- Fix generated API docs links for public Patrol types.
- Add `tapBackToPreviousAppButton` method to `$.platform.ios`. (#3015)
- Bump `patrol_log` to `^0.9.0`.
- Bump `patrol_finders` to `^3.4.0`.
- Add `allowPermission` method to `AndroidAutomator`.

## 4.5.0

- Fix `appId` not being passed down on `$.platform.mobile.enterText` and `$.platform.mobile.enterTextByIndex` (#2992)
- Bump `patrol_log` to `^0.8.0`.
- Signal develop session completion via `ConfigEntry.developCompletedKey`.

## 4.4.0
- Add support for emulators with API lvl 36 for pickMultipleImagesFromGallery method. (#2977)
- Fix `tapOnNotification` on iOS physical devices to Open button when tapping on notification. (#2972)
- Fix `takeCameraPhoto` do not accept location permission dialog on Pixel physical devices. (#2972)
- Fix `takeCameraPhoto` on Android to use fallback button if done button is not visible. (#2974)
- Reflect failed tests in Playwright report. (#2970)
- Add `stopMockLocation` method to `PlatformAutomator` and make mockLocation method less flaky (#2937)
- Fix matching test entries to produce test summary. (#2998)

## 4.3.0

- Fix WASM compatibility by migrating conditional imports from `dart.library.html` to `dart.library.js_interop`. (#2960)

## 4.2.0

- Improve setup error reporting for Patrol Web failures. (#2928)
- Fix `tapOnNotificationByIndex` and `getNotifications` on iOS 18+ to use consistent indexing with other systems. (#2899)
- Fix Android native automator error logs to use `AndroidAutomatorClientException` instead of `IosAutomatorClientException`.
- Allow to pass additional web browser args through `web-browser-args`. (#2932)

# 4.1.1

- Fix Android permission dialog not being tapped with `grantPermissionWhenInUse`.(#2876)
- Fix iOS `tapOnNotificationBySelector` to support `text` parameter. (#2898)
- Bump `patrol_log` to `0.7.0`. (#2917)
- Bump `patrol_finders` to `3.1.0`. (#2917)

## 4.1.0

- Add `PlatformAutomator` to exports. (#2833)

## 4.0.1

- Remove dependency on `js`. (#2831)

## 4.0.0

Patrol 4.0 is here!

Read the article announcing Patrol 4.0 [here](https://leancode.co/blog/patrol-4-0-release).

- New API for native/platform interactions:
  - Introduce new way of communicating with platform (`PlatformAutomator`). (#2789)
  - Deprecate `NativeAutomator` and `NativeAutomator2`. (#2789)

- Add support for running Patrol tests on Web:
  - Create `WebAutomator` that handles numerous interactions with native browser:
    - `enableDarkMode`, `disableDarkMode`,
    - `tap`,
    - `enterText`,
    - `scrollTo`,
    - `grantPermissions`, `clearPermissions`,
    - `addCookie`, `getCookies`, `clearCookies`,
    - `pressKey`, `pressKeyCombo`,
    - `uploadFile`, `verifyFileDownloads`,
    - `goBack`, `goForward`,
    - `acceptNextDialog`, `dismissNextDialog`,
    - `resizeWindow`,
    - `setClipboard`, `getClipboard`.
  - Introduce support for web-related flags:
    - `--web-results-dir`, `--web-report-dir`, `--web-reporter`,
    - `--web-timeout`, `--web-global-timeout`, `--web-retries`,
    - `--web-workers`, `--web-shard`,
    - `--web-video`, `--web-headless`,
    - `--web-locale`, `--web-timezone`, `--web-color-scheme`,
    - `--web-geolocation`, `--web-permissions`,
    - `--web-user-agent`, `--web-viewport`.
- Add support for configurable test directory via `test_directory` option in `pubspec.yaml`. (#2728)
- Introduces *experimental* `--full-isolation` flag that uninstall the app between each run on iOS Simulator. (#2803)
- Bump `patrol_log` to `0.6.0`.

- **BREAKING CHANGE**
  - Change default test directory from `integration_test` to `patrol_test`. (#2728)

This version requires version `4.0.0` of `patrol_cli` package.

## 3.20.0

- Add `--build-name` and `--build-number` flags to `patrol test`, `patrol develop`, and `patrol build` commands. (#2590)
- Extend `$.native.enterText()` on Android to support `AutoCompleteTextView`. (#1162)
- Add support for enabling/disabling wifi on iOS 18. (#2719)

This version requires version 3.11.0 of `patrol_cli` package.

## 3.19.0

- Fix logging for `$.native.pullToRefresh()` and `$.native.swipeBack()`. (#2707)
- Fix `$.native.enableDarkMode()` and `$.native.disableDarkMode()` on iOS 18 simulators. (#2705)
- Add support for de, fr and pl languages for native methods that operates on strings. (#2659)
- Add support for gallery permission dialog on iOS 17. (#2659)
- Keep the app running after last step in patrol develop. (#2693)

## 3.18.0

- Bump `leancode_lint` to `17.0.0`.
- Bump `patrol_log` to `0.5.0`.
- Bump minimum Dart SDK to version 3.8.0.

## 3.17.0

- Add `takeCameraPhoto` method. (#2660)
- Add `pickImageFromGallery` method (#2660)
- Add `pickMultipleImagesFromGallery` (#2660)
- Add `isVirtualDevice` method (#2660)
- Add `getOsVersion` method (#2660)
- Allow passing null to `$.native.getNativeViews()` (#2660)
- Add `$.native.swipeBack()` method (#2608)
- Add `$.native.pullToRefresh()` method (#2665)

## 3.16.0

- Make activity aliases work in PatrolJUnitRunner
- Update test reports to show all exceptions thrown in Flutter. (#2362)
- Bump min Flutter SDK to 3.32.0 (#2649)

## 3.15.2

- Bump `vm_service` dependency to `15.0.0` (#2636)

## 3.15.1

- Fix `$.enterText()` issues (#2570)
- Add `setMockLocation` method. (#2547)
- Bump `custom_lint` to `0.7.0` and `leancode_lint` to `14.3.0`. (#2574)
- Upgrade `http4k` to 5.47.0.0. (#2559)

## 3.14.2

- Make activity aliases work in PatrolJUnitRunner

## 3.14.1

- Bump patrol plugin iOS and macOS deployment targets to 12.0. (#2514)
- Bump Gradle version in the example app so it's possible to build them on the
  latest JDK 23 (#2503)
- Fix `$.native.tap()` not working with `Selector` having `instance` set. (#2501)
- Fix not disposed semantics issue in Flutter 3.29.0 (#2530)

## 3.14.0

- Remove `exception` from `StepEntry`. When it was too long, it caused crash because of badly formed JSON. (#2481)
- Bump `patrol_finders` and `patrol_log` versions.
- Bump compileSdk to 35. (#2488)
- Bump Gradle to 8.9.0. (#2488)
- Make Patrol works with Java 21. (#2488)

## 3.13.2

- Bump `patrol_finders` and `patrol_log` - use version with patched enterText. (#2468)

## 3.13.1

- Remove whitespace replacement on Android test name. (#2437)

## 3.13.0

- Add support for the `patrol_log` package. (#2387)
- Fix tapping on notification on iOS 18. (#2394)
- Fix macos functionality. (#2408)
- Bump `patrol_finders` and enable logging.

This version requires version 3.4.0 of `patrol_cli` package.

## 3.12.0

- Add `clear-permissions` flag on ios commands. (#2367)

This version requires version 3.3.0 of `patrol_cli` package.

## 3.11.2

- Bump min Flutter SDK to 3.24.0 and Dart SDK to 3.5.0 (#2371)

## 3.11.1

- Replace whitespace in test case name in `PatrolJUnitRunner.java`. (#2361)

## 3.11.0

- Add code coverage collection support. (#2294)
- No throw error in `selectFineLocation` when it's already selected. (#2302)
- Add option to select tap location in `enterText` and `enterTextByIndex` (#2312)

This version requires version 3.2.0 of `patrol_cli` package.

## 3.10.0

- Implement `enableBluetooth` and `disableBluetooth` methods for Android > 11. (#2254)
- Implement `enableAirplaneMode` and `disableAirplaneMode` methods for Android. (#2254)
- Implement `enableLocation` and `disableLocation` methods for Android. (#2259)
- Fix opening settings app with clean state on iOS. (#2275)
- Add native skip. (#2278)
- Add `tags` and `exclude-tags`. (#2286)

## 3.9.0

- Add privacy manifest for Apple.
- Disabled use of system proxy in iOS/macOS (could lead to broken tests).
- Fix complete breakage of MacOS automations introduced in #2219.

## 3.8.0

- Add `openUrl(String url)` method, for testing deeplinks. (#2219)
- Add `pressVolumeUp` and `pressVolumeDown()`. (#2223)

## 3.7.3

- Try closing system dialog when disabling wifi on iOS. (#2123)

## 3.7.2

- Bump `test_api` dependency to 0.7.0.
- Bump `patrol_devtools_extension` dependencies.
- Bump min Flutter SDK to 3.22

## 3.7.1

- Revert: Bump `patrol_devtools_extension` dependencies.
- Revert: Bump `test_api` dependency to 0.7.0.

## 3.7.0

- Bump `test_api` dependency to 0.7.0.
- Bump `patrol_devtools_extension` dependencies.
- Support customization of doubleTap delay (Android only). (#2165)

## 3.6.1

- Fix clearing textfield before entering text on iOS (#2158).

## 3.6.0

- Add clearing textfield before entering text on iOS (#2145).
- Added the NativeAutomator2, which allows to interact with native using selectors designated for a specific platform (AndroidSelector and IOSSelector) (#2132).
- Add support for --app-server-port and --test-server-port on Android (#2154).

## 3.5.2

- Fix reporting fail cause to native on ios in release mode (#2114).

## 3.5.1

- Make more `Selector` properties work on iOS (#2030).
- Fix handling denying Android permissions when invoked second time (#2112).

## 3.5.0

- Add optional timeout parameter to native methods (#2042).
- Add `$.native.tapAt()` (#2053)
- Fix `native.enterText` interacting with first EditText regardless of `Selector` passed (Android-only) (#2072)
- Print link to devtools regardless of open-devtools flag (#2076).

## 3.4.0

- Allow for changing the port when running on iOS (#2027).

  To do so, pass `test-server-port` (default 8081) and `app-server-port`
  (default 8082) to Patrol CLI commands (e.g `patrol test`)

- Fix `patrolSetUp()` and `patrolTearDown()` not working in `patrol develop` (#2023).

This version requires version 2.6.0 of `patrol_cli` package.

## 3.3.0

- Enable selecting individual tests with `xcodebuild`'s `-only-testing` option.
  Currently iOS only, does not support macOS (#2001)
- Fix being unable to interact with the running app during testing with a finger
  (#2008)
- Fix non-ASCII characters displaying as gibberish in Patrol's DevTools
  extension (#2010)
- Fix Dart-side crash in test causing test suite to hang on iOS (#2013)

## 3.2.0

- Add support for running patrol tests on macOS (alpha) (#1847)

## 3.1.0

- Implement `patrolSetUp()` and `patrolTearDown()`, which are equivalents of
  vanilla `setUp()` and `tearDown()` but work with Patrol's native automation
  and test bundling feature (#1967) (#1721)

## 3.0.3

- Implement `$.native.swipe()` on iOS (#1927)

## 3.0.2+1

- Add screenshots to `pubspec.yaml` (#1917)

## 3.0.2

- Bump dependencies for Flutter 3.16 and Dart 3.2
- Populate `topics` in pubspec

## 3.0.1

- Fix extension code not being bundled by GitHub Actions workflow (#1902)

## 3.0.0

Give a warm welcome to the new **Patrol DevTools Extension**!

Patrol DevTools extension allows you to explore the native view hierarchy when
developing tests with `patrol develop`. Now you can easily see what Android /
iOS views are currently visible and discover their properties so that they can
be used in native selectors like `$.native.tap()`. You don't have to use any
external tools for that. This is just the beginning, and we plan to add more
features to our extension in the future.

Other changes:

- Bump minimum supported Flutter version to 3.16
- **BREAKING:**
  - Remove `bindingType` parameter from `patrolTest()` function. Now only
    `PatrolBinding` is used and it's automatically initialized (#1882)
  - Remove `nativeAutomation` parameter from `patrolTest()` function. Now it's
    enabled by default (#1882)
  - This release also depends on [patrol_finders
    v2](https://pub.dev/packages/patrol_finders/changelog#200) and includes
    its breaking changes.

- Remove dependency on `integration_test` plugin (#1882)

This version requires version 2.3.0 of `patrol_cli` package.

## 2.3.2

- Add `PatrolFinder.longPress()` (#1825)

## 2.3.1

- Add support for iOS 11 and 12 (#1733)
- Fix build-time and run-time crashes when app doesn't use Kotlin 1.8.x (#1782)

## 2.3.0

- Add support for nested test hierarchies using `group()`s (#1634)
- Replace Protocol Buffers and gRPC with a custom code generation solution that
  is more lightweight (#1681)
- Fix test name label blocking hit testing (#1731)

This version requires version 2.2.0 of `patrol_cli` package.

## 2.2.5

- Fix `grantPermissionOnlyThisTime()` crashing on Android <11 (#1698)

## 2.2.4

- Remove deprecation of `nativeAutomation` and add message about migration to
  `patrol_finders` (#1670)

## 2.2.3

- Make `KeyboardBehavior.alternative` not automatically try to hide the keyboard
  on iOS (#1638)

## 2.2.2

- Fix deprecation message for `andSettle` (settleBehavior -> settlePolicy)
  (#1622)

## 2.2.1

- Fix `appId` parameter missing from `NativeAutomator.waitUntilVisible()`
  (#1611)
- Fix tests crashing by stopping depending on `dart:io` when running with
  `flutter_driver` on the Web (#1578)

## 2.2.0

- Use proper context in `PatrolJUnitRunner` (#1591)
- Make `Selector.instance` work on iOS (#1569)
- Ignore calls to `select[Fine|Coarse]Location()` on iOS < 14 (#1564)
- Add support for `getNativeViews` on iOS (#1553)

## 2.1.0

- Add `$.native.waitUntilVisible()` (#1543)
- Add `KeyboardBehavior` enum to native enterText() methods (#1511)

## 2.0.7

- Add an alternative `BrowserstackPatrolJUnitRunner`, which implements a fix to
  make tests run on BrowserStack (#1402)

## 2.0.6

- Implement `$.native.openQuickSettings()` for iPhones without notch (#1510)

## 2.0.5

- Fix occasional cryptic failures of Gradle builds (#1509)

## 2.0.4

- Fix tests occasionally failing on iOS because of dangling `SemanticsHandle`s
  (#1491)

## 2.0.3

- Remove dependency on `package:http` (#1485)

## 2.0.2

- Fix `enterText()` not working when running with `flutter_driver` on the web
  (#1459)

## 2.0.1

- Fix WebViews on modern Android versions (#1398). See #244 for more details.
- Implement a proper fix for tests failing when using native automation on
  Android + Flutter 3.10 (#1398). This replaces a workaround implemented in
  #1352
- Bump dependencies (#1446)

This version requires version 2.0.1 of `patrol_cli` package.

## 2.0.0

Patrol 2.0 is released!

- Read the changelog and migration guide [here](https://patrol.leancode.co/v2)
- Read the article about how Patrol 2.0 fixes the `integration_test` plugin
  [here](https://leancode.co/blog/patrol-2-0-improved-flutter-ui-testing)

This version requires version 2.0.0 of `patrol_cli` package.

## 1.1.5

- Fix tests failing when using native automation on Android + Flutter 3.10
  (#1352)

## 1.1.4

- Fix build with Android Gradle Plugin v8 (#1276)

## 1.1.3

- Fix `which()` not taking previous finder(s) into account (#1271)

## 1.1.2

- Fix crashing when using Gradle 8 (#1262)

## 1.1.1

- Add support for Flutter 3.10 (#1254)

## 1.1.0

This version marks the official release of Hot Restart. [Learn more
here](https://leancode.co/blog/hot-restart-in-patrol-framework).

## 1.0.9

**This version requires version 1.1.4 of the `patrol_cli` package**

- Rewrite native test reporting (#1178)

## 1.0.8

- Fix App Store warnings about non-public selectors from `patrol.framework`
  (#1096)

## 1.0.7

- Fix `tap()` sometimes not being able to tap on a widget that was previously
  found and scrolled to by `scrollTo()` (#1072)

## 1.0.6

- Add preliminary support for `patrol develop`. Requires version 1.0.6 of
  `patrol_cli`.

## 1.0.5+1

- Update small typo in pub.dev listing (#1034)

## 1.0.5

- Fix build of example app for Android when building on Windows (#998)

## 1.0.4

- Remove unnecessary dependency on `vm_service` (#986)

## 1.0.3

- Fix `PATROL_WAIT` (passed through `--wait` argument to `patrol test`)
  preventing frames from being pumped (#959)
- Fix tapping on notification crashing on iPads (#963)
- Remove no longer functional methods from `PatrolBinding` (#970)

## 1.0.2

- Make `NativeAutomator.enterTextByIndex()` have a default timeout, just like
  `NativeAutomator.enterText()` (#943)

  Documentation of these 2 methods has also been updated to explain the behavior
  in more detail.

- Use automated publishing with GitHub Actions on pub.dev (#953) (#955) (#956)
  (#957)

## 1.0.1

- Fix IndexOutOfBounds exception when waiting for native views on Android (#939)
- Fix `flutter run` not working in example app because of an error in Gradle
  build file (#940)

## 1.0.0

- [Patrol 1.0 is
  released!](https://leancode.co/blog/patrol-1-0-powerful-flutter-ui-testing-framework)

## 0.10.12

- Minor documentation fixes (#912)

## 0.10.11

- Remove unnecessary dependency on `json_serializable` and `json_annotation`
  (#904)

## 0.10.10

- Fix crash `Instrumentation run failed due to Process crashed` on Android
  (#902)

## 0.10.9

- Improve error message when trying to use `NativeAutomator`, but it's not
  initialized (#856)

## 0.10.8

- Add GitHub Actions showing to run Patrol tests natively on both Android and
  iOS (#747, #752)
- Add `PatrolTestRunner` class, which should be used instead of
  `FlutterTestRunner` in `MainActivityTest.java` file (#754)

## 0.10.7

- Strip out code that App Store is angry about by default in release iOS builds
  (#727)

## 0.10.6

- Make it possible to change `LiveTestWidgetsFlutterBindingFramePolicy` in
  `patrolTest()` (#716)

## 0.10.5

- Add support for test label overlay in PatrolBinding (#701)

## 0.10.4

- Migrate to lite Protocol Buffers and gRPC to avoid conflicts with Firebase on
  Android (#688)

## 0.10.3

- Fix Android dependencies leaking into dependent apps (#683)

## 0.10.2

- Fix breaking iOS builds by migrating off `CGVectorMake()`, which is
  unavailable in Swift (#676)

## 0.10.1

- Fix breaking iOS builds by setting minimum iOS version to 13.0 (#674)

## 0.10.0

- Allow for running as native Android/iOS instrumented test (Patrol Next) (#646,
  #671)

## 0.9.1

- Add `NativeAutomator.swipe()` to enable simple swiping (#669)

## 0.9.0

- **Breaking:** Remove `PatrolTester.log()` - it did not fit in there and was
  rarely used (#665)
- **Breaking:** Remove `PatrolTesterConfig.appName` - it's only usage was in
  `PatrolTester.log()`, and since it was removed, this field is removed as well
  (#665)

## 0.8.0

- **Breaking:** Change signature of `PatrolTester.pumpAndSettle()` method to use
  named arguments (#657)
- Fix `PatrolTester.dragUntilVisible()` not calling `first` on its `Finder view`
  parameter (#656)

## 0.7.6

- Make it possible to configure loggers of `NativeAutomator` and `HostAutomator`
  (#644)
- Throw `PatrolFinderException` when `PatrolFinder.text` fails (#644)

## 0.7.5

- Revamp configuration of testers, letting for more granural setup (#640):
  - Rename `PatrolTestConfig` to `PatrolTesterConfig`
  - Introduce `NativeAutomatorConfig`
  - Introduce `HostAutomatorConfig`
- Introduce `HostAutomator.run()` method, which lets you run programs on your
  computer from within your Flutter integration tests (#630)

## 0.7.4

- Fix minor bug with custom binding initialization (#636)

## 0.7.3

- Add `patrolIntegrationDriver`, which extends the default `integrationDriver`
  with cool features like taking screenshots. More features enabled by
  `patrolIntegrationDriver` are coming soon! (#593)
- Warn when package name and bundle identifier is not set in `PatrolTestConfig`
  (#591)

## 0.7.2

- Add `PatrolFinder.which()` (#571)

## 0.7.1

- Add `andSettle` param to `PatrolFinder.scrollTo()` (#501)
- Add more integration tests to the example app (#491)

## 0.7.0

In this release, we've focused on stability, reliability, and reducing
flakiness.

- Add timeouts when interacting with native UI (#437)
- Implement `isPermissionDialogVisible()` method (#448)

## 0.6.12

- Add useBinding flag to `patrolTest` (#419)

## 0.6.11

- **Breaking:** Rename `NativeAutomator.forTest()` constructor to an unnamed
  constructor (#410)
- Add `useBinding` flag to `NativeAutomator` constructor. Defaults to true,
  which means that `PatrolBinding` is initialized during the constructor call
  (#410)
- Fix `timeout` argument to `NativeAutomator` being ignored (#410)

## 0.6.10

- Make `$()` accept a `Widget` as an argument (#402)

## 0.6.9

- Remove the unused `appId` argument from most methods (#399)
- **Breaking:** Rename `getNativeWidgets()` to `getNativeViews()` (#399)

## 0.6.8

- Fix handling permission prompts now working in some edge cases (#383)

## 0.6.7+1

- Fix package score on pub.dev (#375)

## 0.6.7

- Implement enabling and disabling cellular on iOS (#371)

## 0.6.6

- Make `openApp()` open the app under test when no `appId` is passed (#338)
- Implement `enableWifi()`, `disableWifi()`, and `openRecentApps()` on iOS
  (#338)
- Completely rewrite communication with native automation servers (#338)

## 0.6.5

- Implement enabling and disabling dark mode on iOS (#345)

## 0.6.4+1

- Fix spelling of "cellular" (was "celluar") (#336)
- Fix a typo in docs (#337)
- Fix README and docs mentioning the removed `Patrol` class (#349)

## 0.6.4

- A bunch of post-release fixes (#330)

## 0.6.3

- Stop re-exporting `package:flutter_test` (#308)

## 0.6.2

- Don't require `host` and `port` to be defined in `patrol.toml` or passed in as
  command-line arguments (#301)
- Rename `Patrol` to `NativeAutomator` and embed it in `PatrolTester` (#297)
- Print cleaner, more readable logs when native action fails (#295)

## 0.6.1

- Fix handling native permission request dialogs on older Android versions
  (#260)
- Populate `homepage` field in `pubspec.yaml` (#254)

## 0.6.0

- **Rename to patrol** (#258)
- Remove `sleep` from `MaestroTestConfig`. Use the new `--wait` argument
  available in the CLI (#251)

## 0.5.5

- Bring more functionality to iOS (#246)
  - Implement native `tap()`, `enterText()`, and `handlePermission()` methods on
    iOS
  - `Maestro.forTest()`: add optional `packageName` and `bundleId` arguments

## 0.5.4

- Add support for handling native permission request dialogs on Android (#232)
- Attempt to fix a weird issue with scroll not working in some rare cases (#237)
- Re-export `package:flutter_test`

## 0.5.3

- Make `MaestroFinder.text` getter more robust

## 0.5.2

- Fix a problem with `StateError` being thrown when
  MaestroTester.dragUntilVisible found more than 1 finder after dragging to it
  (#228)

## 0.5.1

- Some fixes to the scrolling and dragging

## 0.5.0+1

- Set minimum Dart version to 2.17 (#224)

## 0.5.0

- Revamp scrolling and dragging (#217)
  - New `MaestroTester.dragUntilExists()`
  - Fixed `MaestroTester.dragUntilVisible()`'s behavior
  - New `MaestroTester.scrollUntilExists` method
  - New `MaestroTester.scrollUntilVisible` method
  - `MaestroFinder.dragTo` was renamed to `MaestroFinder.scrollTo` and now also
    scrolls to widgets that are not yet built (e.g in a lazily-built `ListView`)

- Allow for more fine-grained control over timeouts (#191)
  - `settleTimeout`, which is used for `MaestroTester.pumpAndSettle` (which
    forwards it to `WidgetTester.pumpAndSettle`)
  - `existsTimeout`, which is used for `MaestroFinder.waitUntilExists`
  - `visibleTimeout` (previously `findTimeout`), which is used by
    `MaestroFinder.waitUntilVisible` (which is then used internally by
    `MaestroFinder.tap()` and `MaestroFinder.enterText()`.

## 0.4.6

- Downgrade `package:freezed` to v1 beacuse customer project is not able to
  update to v2

## 0.4.5

- Create `MaestroTestConfig` class which is accepted by `maestroTest` function.
  Use it to share common configuration across all tests
- Upgrade `package:freezed` to v2. Dependent projects should also make this
  change

## 0.4.4

`MaestroFinder`:

- Rename `visible` method to `waitUntilVisible`
- Add `waitUntilExists` method
- Add `exists` getter
- Add `visible` getter

## 0.4.3

- Add `MaestroFinder.dragTo`
- Remove unused `MaestroTester.drag` and `MaestroTester.dragFrom`

## 0.4.2

- Convert `MaestroFinder.visible` getter to a method, which now also takes a
  timeout
- Rename `MAESTRO_ARTIFACT_PATH` environment variable to `MAESTRO_CACHE
- Fix `MaestroTester.dragUntilVisible` not waiting for the scrollable to appear
- Fix `MaestroFinder.allCandidates` returning incorrect results

## 0.4.1

- Throw `MaestroFinderFoundNothingException` when [MaestroFinder.visible]
  doesn't find any widget during [MaestroTester.findTimeout]

## 0.4.0

`MaestroFinder`:

- Now `tap()` and `enterText()` wait for the widget to become visible. The
  timeout can be configured by setting `findTimeout` in `maestroTest()`
- Remove `index` parameter from `tap()` and `enterText()`. The new way to select
  the widget to be tapped is to use `at()` before tapping. Same goes for
  entering text
- Add `bool andSettle` parameter to `maestroTest` function. This lets you
  globally configure whether to call `pumpAndSettle` after actions such as
  `tap()` or `enterText()`
- Refactor `MaestroTester.dragUntilVisible` to be simpler to use
- Rename `withDescendant()` to `containing()`

Native:

- Make `Maestro.openNotifications()` and `Maestro.openQuickSettings()` more
  robust

## 0.3.3

- Make it possible to pass Flutter's `Finder` to `$`
- Make `MaestroFinder.first`, `MaestroFinder.last`, `MaestroFinder.at()` return
  `MaestroFinder`, not `Finder`

## 0.3.2

- Improve selector engine:
  - Make it possible to pass a `Key` as `matching` to
    `MaestroTester.call(dynamic matching)` and `MaestroFinder.$(dynamic
matching)`

- Add `sleep` parameter for `maestroTest` method
- Make `WidgetTester`'s forwarded methods in `MaestroTester` accept less
  arguments
- Add more in-code documentation

## 0.3.1

- Improve selector engine:
  - Make it possible to pass a `MaestroFinder` as `matching` to
    `MaestroTester.call(dynamic matching)` and `MaestroFinder.$(dynamic
matching)`
  - Fix a bug which caused chaining `MaestroFinder`s (e.g
    `$(Scaffold).$(Container).$(#someText)`) to not work.

- Add more in-code documentation and improve README

## 0.3.0

- Add selector engine

## 0.2.0

- Introduce `Selector` class, which can be passed into `Maestro.tap(selector)`.
- Add more platform functionality:
  - `Maestro.enableWifi()` and `Maestro.disableWifi()`
  - `Maestro.enableCellular()` and `Maestro.disableCellular()`
  - `Maestro.enableDarkMode()` and `Maestro.disableDarkMode()`
  - `Maestro.getNotifications()`, `Maestro.getFirstNotification()`, and
    `Maestro.tapOnNotification(int index)`

- Make `Maestro.forTest()` automatically call
  `IntegrationTestWidgetsFlutterBinding.ensureInitialized()`
- Fix many smaller issues

## 0.1.4

- Allow for running on many devices simultaneously
- Rename class `Automator` to `Maestro`
- Simpified test-side initialization. Now all you need is `Maestro.forTest()`
- Simpified driver-side initialization. Now all you need is
  `Maestro.forDriver()`

## 0.1.3

- Add support for enabling/disabling Bluetooth

## 0.1.2

- Be more noisy when an error occurs

## 0.1.1

- Fix minor logging bug

## 0.1.0

- Add basic means of controlling platform-native Widgets (`TextView`,
  `EditText`, and `Button` on Android). This also applies to WebView.
- Add enabling and disabling of Wi-Fi, Cellular, and Night Mode
- Improve stability

## 0.0.6

- Set minimum Dart version to 2.16
- Fix links to `package:leancode_lint` in README

## 0.0.5

- Update broken link in README.

## 0.0.4

- Update README

## 0.0.3

- Rename from `maestro` to `maestro_test`

## 0.0.2

- Split `maestro` and `maestro_cli` into separate packages

## 0.0.1

- Initial version
