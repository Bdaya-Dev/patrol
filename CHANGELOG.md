# Change Log

All notable changes to this project will be documented in this file.
See [Conventional Commits](https://conventionalcommits.org) for commit guidelines.

## 2026-12-28

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v6.1.0`](#patrol_cli_plus---v610)
 - [`patrol_log_plus` - `v5.2.0`](#patrol_log_plus---v520)
 - [`patrol_plus` - `v6.1.0`](#patrol_plus---v610)
 - [`patrol_finders_plus` - `v5.2.1`](#patrol_finders_plus---v521)

Packages with dependency updates only:

> Packages listed below depend on other packages in this workspace that have had changes. Their versions have been incremented to bump the minimum dependency versions of the packages they depend upon in this project.

 - `patrol_finders_plus` - `v5.2.1`

---

#### `patrol_cli_plus` - `v6.1.0`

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

#### `patrol_log_plus` - `v5.2.0`

 - **FIX**(patrol_cli_plus,patrol_log_plus): name unfinished tests and point --verbose to --show-flutter-logs. ([1d019bed](https://github.com/Bdaya-Dev/patrol/commit/1d019bed0f1e4c0e94deff04e4013d3e74f90b63))
 - **FIX**: handle the review findings on --results-json and runtime skips. ([09ddd184](https://github.com/Bdaya-Dev/patrol/commit/09ddd184d5cd7aebbd7e56c3ca4eada71d9eb745))
 - **FIX**(patrol_log_plus): pair each skip with the run that started it. ([2bb9e7e9](https://github.com/Bdaya-Dev/patrol/commit/2bb9e7e929c584e5037b78f302569c8e43c8400f))
 - **FIX**(patrol_plus): count a runtime skip once and carry its reason. ([09afd903](https://github.com/Bdaya-Dev/patrol/commit/09afd90327a14f27f559ca43f5e2270799f4738f))
 - **FEAT**(patrol_cli_plus): write --results-json, and check the runtime-skip probe end to end. ([7b5b61d3](https://github.com/Bdaya-Dev/patrol/commit/7b5b61d3bb4f0b839c88f46c043d0c5c7c343b98))

#### `patrol_plus` - `v6.1.0`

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


## 2026-12-25

### Changes

---

Packages with breaking changes:

 - [`patrol_cli_plus` - `v6.0.0`](#patrol_cli_plus---v600)
 - [`patrol_plus` - `v6.0.0`](#patrol_plus---v600)

Packages with other changes:

 - [`adb_plus` - `v5.2.0`](#adb_plus---v520)
 - [`patrol_log_plus` - `v5.1.1`](#patrol_log_plus---v511)
 - [`patrol_finders_plus` - `v5.2.0`](#patrol_finders_plus---v520)

---

#### `adb_plus` - `v5.2.0`

 - **FIX**(adb_plus,patrol_cli_plus): on Linux, also kill what adb left behind when it exited. ([478d1e0c](https://github.com/Bdaya-Dev/patrol/commit/478d1e0cb6759bf041b7c8dd0811c7748ba753cb))
 - **FIX**(adb_plus): don't report a tree kill once adb has exited. ([34e13e3a](https://github.com/Bdaya-Dev/patrol/commit/34e13e3a97f1d4ef98a55f46bcdc1dc904b67049))
 - **FIX**(adb_plus): say when only adb could be killed, and list the new export. ([9b069c7a](https://github.com/Bdaya-Dev/patrol/commit/9b069c7acf32e2420250c7bed4c9e1710893b03f))
 - **FIX**(adb_plus,patrol_cli_plus): kill adb's process tree, type the timeout, bound prebuilt installs. ([4eac13bf](https://github.com/Bdaya-Dev/patrol/commit/4eac13bf4712d0cfff97b7a16e16ff3313827a95))
 - **FIX**(adb_plus): report adb's state when an install or uninstall times out. ([e68aa00b](https://github.com/Bdaya-Dev/patrol/commit/e68aa00bd250482bee932395992f8a09234b28b8))
 - **FIX**(adb_plus): kill an adb probe or start-server that doesn't answer. ([48422016](https://github.com/Bdaya-Dev/patrol/commit/48422016f60cb3bd9ac7f75b8c904baf297b0824))
 - **FIX**(adb_plus): stop an adb install that never returns. ([4c50683f](https://github.com/Bdaya-Dev/patrol/commit/4c50683f64aa507de4e34583cdc890855cd31717))
 - **FIX**(adb_plus): stop an adb uninstall that never returns. ([fd5d48be](https://github.com/Bdaya-Dev/patrol/commit/fd5d48be7f6193a489780da18944e2102c4f6d0d))
 - **FIX**(adb_plus): ignore malformed output of a killed service check. ([3b9e3c6a](https://github.com/Bdaya-Dev/patrol/commit/3b9e3c6afa7a9a6609399c4528c998f65bbeebf8))
 - **FIX**(adb_plus,patrol_cli_plus): kill timed-out service checks, warn on pre-run uninstall. ([0ee16f8f](https://github.com/Bdaya-Dev/patrol/commit/0ee16f8fe3d11618b9cd406ad1f8811ad9bf67e6))
 - **FIX**(adb_plus,patrol_cli_plus): don't fail a green run on a hung uninstall check. ([45246b2a](https://github.com/Bdaya-Dev/patrol/commit/45246b2a1f76a14cd3485a1afb94eb7f3bee5797))

#### `patrol_cli_plus` - `v6.0.0`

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

#### `patrol_finders_plus` - `v5.2.0`

 - Ships the upstream changes listed under 3.7.0 and 3.7.1 in the package changelog.

#### `patrol_log_plus` - `v5.1.1`

 - **FIX**: adapt fork code to the upstream sync. ([03a236ff](https://github.com/Bdaya-Dev/patrol/commit/03a236ff1adad0a22cd086b5febc30dd2f478ebf))

#### `patrol_plus` - `v6.0.0`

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


## 2026-10-27

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.7.0`](#patrol_cli_plus---v570)
 - [`patrol_plus` - `v5.8.0`](#patrol_plus---v580)

---

#### `patrol_cli_plus` - `v5.7.0`

 - **FEAT**(patrol_plus,patrol_cli_plus): auto-enable CanvasKit semantics for every web test ([#64](https://github.com/Bdaya-Dev/patrol/issues/64)). ([74406bfe](https://github.com/Bdaya-Dev/patrol/commit/74406bfe46346395c08401bb732273c3e6f0e35a))
 - **FEAT**(patrol_plus,patrol_cli_plus): deployed-URL smoke mode (--web-base-url) ([#62](https://github.com/Bdaya-Dev/patrol/issues/62)). ([5fc9cf7d](https://github.com/Bdaya-Dev/patrol/commit/5fc9cf7db899d9f13aecf5288224483fceb63c59))

#### `patrol_plus` - `v5.8.0`

 - **FEAT**(patrol_plus,patrol_cli_plus): auto-enable CanvasKit semantics for every web test ([#64](https://github.com/Bdaya-Dev/patrol/issues/64)). ([74406bfe](https://github.com/Bdaya-Dev/patrol/commit/74406bfe46346395c08401bb732273c3e6f0e35a))
 - **FEAT**(patrol_plus,patrol_cli_plus): deployed-URL smoke mode (--web-base-url) ([#62](https://github.com/Bdaya-Dev/patrol/issues/62)). ([5fc9cf7d](https://github.com/Bdaya-Dev/patrol/commit/5fc9cf7db899d9f13aecf5288224483fceb63c59))


## 2026-09-07

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`adb_plus` - `v5.1.0`](#adb_plus---v510)
 - [`patrol_cli_plus` - `v5.6.0`](#patrol_cli_plus---v560)
 - [`patrol_finders_plus` - `v5.1.0`](#patrol_finders_plus---v510)
 - [`patrol_log_plus` - `v5.1.0`](#patrol_log_plus---v510)
 - [`patrol_plus` - `v5.7.0`](#patrol_plus---v570)

---

#### `adb_plus` - `v5.1.0`

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))

#### `patrol_cli_plus` - `v5.6.0`

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))
 - **FEAT**(patrol_plus): native screenshot and screen recording on Android ([#48](https://github.com/Bdaya-Dev/patrol/issues/48)). ([1b878565](https://github.com/Bdaya-Dev/patrol/commit/1b87856572c722d74e756f1812ef733c5e9235fd))

#### `patrol_finders_plus` - `v5.1.0`

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))

#### `patrol_log_plus` - `v5.1.0`

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))

#### `patrol_plus` - `v5.7.0`

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))
 - **FEAT**(patrol_plus): native screenshot and screen recording on Android ([#48](https://github.com/Bdaya-Dev/patrol/issues/48)). ([1b878565](https://github.com/Bdaya-Dev/patrol/commit/1b87856572c722d74e756f1812ef733c5e9235fd))


## 2026-09-05

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`adb_plus` - `v5.0.1`](#adb_plus---v501)
 - [`patrol_cli_plus` - `v5.5.2`](#patrol_cli_plus---v552)
 - [`patrol_finders_plus` - `v5.0.2`](#patrol_finders_plus---v502)
 - [`patrol_log_plus` - `v5.0.2`](#patrol_log_plus---v502)
 - [`patrol_plus` - `v5.6.4`](#patrol_plus---v564)

---

#### `adb_plus` - `v5.0.1`

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

#### `patrol_cli_plus` - `v5.5.2`

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

#### `patrol_finders_plus` - `v5.0.2`

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

#### `patrol_log_plus` - `v5.0.2`

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

#### `patrol_plus` - `v5.6.4`

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))


## 2026-08-01

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.5.1`](#patrol_cli_plus---v551)
 - [`patrol_plus` - `v5.6.3`](#patrol_plus---v563)

---

#### `patrol_cli_plus` - `v5.5.1`

 - **FIX**(patrol_cli_plus): don't await close() on a listenerless VM-connection controller ([#46](https://github.com/Bdaya-Dev/patrol/issues/46)). ([634b964e](https://github.com/Bdaya-Dev/patrol/commit/634b964eab4104a33b10a6f603b0772e144b5681))

#### `patrol_plus` - `v5.6.3`

 - **FIX**(patrol_plus): install the textinput mock on web so enterText delivers text ([#43](https://github.com/Bdaya-Dev/patrol/issues/43)). ([833ff0ed](https://github.com/Bdaya-Dev/patrol/commit/833ff0ed0ca64356821af84bc83f40d8190f1430))


## 2026-07-30

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.5.0`](#patrol_cli_plus---v550)

---

#### `patrol_cli_plus` - `v5.5.0`

 - **FIX**(patrol_cli_plus): fail a run that executed zero tests ([#42](https://github.com/Bdaya-Dev/patrol/issues/42)). ([cf2fcc8b](https://github.com/Bdaya-Dev/patrol/commit/cf2fcc8b1f866ec0869204bced5b4778cf240bc6))
 - **FEAT**(patrol_cli_plus): serve web tests over https at a real hostname ([#44](https://github.com/Bdaya-Dev/patrol/issues/44)). ([59a3f5ae](https://github.com/Bdaya-Dev/patrol/commit/59a3f5ae2d9c4629ae4a0093bbabcb2b283d77fc))


## 2026-07-06

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.4.1`](#patrol_cli_plus---v541)
 - [`patrol_plus` - `v5.6.1`](#patrol_plus---v561)

---

#### `patrol_cli_plus` - `v5.4.1`

 - **FIX**(patrol_cli_plus): make xcodebuild -destination-timeout configurable (default 30s). ([0d46094d](https://github.com/Bdaya-Dev/patrol/commit/0d46094dc155dbd6b456092e4fe8836cf158000c))

#### `patrol_plus` - `v5.6.1`

 - **FIX**(patrol_plus): guard Xcode-26 RunnerUITests Swift-linking for Swift pods. ([c1179a16](https://github.com/Bdaya-Dev/patrol/commit/c1179a16e62da885b397f776dea5dd60233ca509))
 - **FIX**(patrol_plus): make Xcode-26 iOS CI green by suppressing benign XCUITest lifecycle failures. ([332ab76a](https://github.com/Bdaya-Dev/patrol/commit/332ab76a65a09138b4babfecdbeee1b7776606c5))


## 2026-07-05

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.4.0`](#patrol_cli_plus---v540)
 - [`patrol_log_plus` - `v5.0.1`](#patrol_log_plus---v501)
 - [`patrol_plus` - `v5.6.0`](#patrol_plus---v560)
 - [`patrol_finders_plus` - `v5.0.1`](#patrol_finders_plus---v501)

Packages with dependency updates only:

> Packages listed below depend on other packages in this workspace that have had changes. Their versions have been incremented to bump the minimum dependency versions of the packages they depend upon in this project.

 - `patrol_finders_plus` - `v5.0.1`

---

#### `patrol_cli_plus` - `v5.4.0`

 - **FIX**(patrol_plus): address CodeRabbit findings on PR [#34](https://github.com/Bdaya-Dev/patrol/issues/34). ([b40c18e0](https://github.com/Bdaya-Dev/patrol/commit/b40c18e0c263b3102dca72267e22e203e21e680f))
 - **FEAT**(patrol_plus): --web-auth-flow-module registration escape hatch (F-A). ([cd63e926](https://github.com/Bdaya-Dev/patrol/commit/cd63e92660f7ae5f0a0cc15b0ac9cdc8bbc08fad))
 - **FEAT**(patrol_plus): fix auth-prelude boot timing + session-cache reuse (F-A phase 1 fix). ([eeb075bd](https://github.com/Bdaya-Dev/patrol/commit/eeb075bdb35a5b2f10f640a785dc2c0c3c933499))

#### `patrol_log_plus` - `v5.0.1`

 - **FIX**(patrol_log_plus): stop dropping unmatched lines in verbose (--show-flutter-logs) mode. ([991f6c9c](https://github.com/Bdaya-Dev/patrol/commit/991f6c9cefb7ee0d9cbe8d89b0e485b7f68909de))

#### `patrol_plus` - `v5.6.0`

 - **FIX**(patrol_plus): address CodeRabbit findings on PR [#34](https://github.com/Bdaya-Dev/patrol/issues/34). ([b40c18e0](https://github.com/Bdaya-Dev/patrol/commit/b40c18e0c263b3102dca72267e22e203e21e680f))
 - **FEAT**(patrol_plus): --web-auth-flow-module registration escape hatch (F-A). ([cd63e926](https://github.com/Bdaya-Dev/patrol/commit/cd63e92660f7ae5f0a0cc15b0ac9cdc8bbc08fad))
 - **FEAT**(patrol_plus): fix auth-prelude boot timing + session-cache reuse (F-A phase 1 fix). ([eeb075bd](https://github.com/Bdaya-Dev/patrol/commit/eeb075bdb35a5b2f10f640a785dc2c0c3c933499))


## 2026-07-05

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.3.0`](#patrol_cli_plus---v530)
 - [`patrol_plus` - `v5.5.0`](#patrol_plus---v550)

---

#### `patrol_cli_plus` - `v5.3.0`

 - **FEAT**(patrol_plus): cross-origin auth prelude (--web-auth-flow) (F-A phase 1) ([#31](https://github.com/Bdaya-Dev/patrol/issues/31)). ([b74a56d1](https://github.com/Bdaya-Dev/patrol/commit/b74a56d10e63efdc2da5cd3f3bd8eb594c87a413))

#### `patrol_plus` - `v5.5.0`

 - **FEAT**(patrol_plus): cross-origin auth prelude (--web-auth-flow) (F-A phase 1) ([#31](https://github.com/Bdaya-Dev/patrol/issues/31)). ([b74a56d1](https://github.com/Bdaya-Dev/patrol/commit/b74a56d10e63efdc2da5cd3f3bd8eb594c87a413))


## 2026-07-03

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.4.1`](#patrol_plus---v541)

---

#### `patrol_plus` - `v5.4.1`

 - **FIX**(patrol_plus): resolve dart2js --profile source-map schemes for web coverage ([#29](https://github.com/Bdaya-Dev/patrol/issues/29)). ([09754021](https://github.com/Bdaya-Dev/patrol/commit/0975402110684ecbd783264c852a5a8038bdf296))


## 2026-07-03

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.4.0`](#patrol_plus---v540)

---

#### `patrol_plus` - `v5.4.0`

 - **FEAT**(patrol_plus): coverage report emission for scoped runs ([#26](https://github.com/Bdaya-Dev/patrol/issues/26)). ([c941475d](https://github.com/Bdaya-Dev/patrol/commit/c941475d928f6fea8635c4e2a6e8d1444d170dc2))


## 2026-07-03

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.3.0`](#patrol_plus---v530)

---

#### `patrol_plus` - `v5.3.0`

 - **FEAT**(patrol_plus): in-flow-safe resize + setLocale native actions ([#22](https://github.com/Bdaya-Dev/patrol/issues/22)). ([6bf73ed7](https://github.com/Bdaya-Dev/patrol/commit/6bf73ed7ce737a9259885567b7a87a9685593a02))


## 2026-07-03

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.2.0`](#patrol_cli_plus---v520)
 - [`patrol_plus` - `v5.2.0`](#patrol_plus---v520)

---

#### `patrol_cli_plus` - `v5.2.0`

 - **FEAT**(patrol_plus): web error gate (--web-error-detection) ([#21](https://github.com/Bdaya-Dev/patrol/issues/21)). ([35fa4e91](https://github.com/Bdaya-Dev/patrol/commit/35fa4e912bf8d15f045695b9b451998e02eb5b64))

#### `patrol_plus` - `v5.2.0`

 - **FEAT**(patrol_plus): web error gate (--web-error-detection) ([#21](https://github.com/Bdaya-Dev/patrol/issues/21)). ([35fa4e91](https://github.com/Bdaya-Dev/patrol/commit/35fa4e912bf8d15f045695b9b451998e02eb5b64))


## 2026-07-02

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.1.2`](#patrol_plus---v512)

---

#### `patrol_plus` - `v5.1.2`

 - **FIX**(patrol_plus): pin web runner browser locale to en-US (Flutter engine parseBrowserLanguages crash). ([bd557671](https://github.com/Bdaya-Dev/patrol/commit/bd557671410178a14dcbb7c2a19b0912c13873db))


## 2026-07-02

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.1.1`](#patrol_plus---v511)

---

#### `patrol_plus` - `v5.1.1`

 - **FIX**(patrol_plus): make terminate-suppression wording OS-agnostic. ([7b252556](https://github.com/Bdaya-Dev/patrol/commit/7b2525564cf0fcc351d992f0408594b864af5e9e))


## 2026-07-02

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.1.0`](#patrol_plus---v510)

---

#### `patrol_plus` - `v5.1.0`

 - **FEAT**(patrol_plus): web runner filters the discovered test list by `--tags`/`--exclude-tags` (via `PATROL_WEB_GREP`/`PATROL_WEB_GREP_INVERT`) before sharding; an empty match falls through to the existing "no tests assigned" placeholder instead of failing. ([77896d10](https://github.com/Bdaya-Dev/patrol/commit/77896d10a5b77bd54ff562e85a7e47d32b7dc754))


## 2026-07-02

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.1.0`](#patrol_cli_plus---v510)

---

#### `patrol_cli_plus` - `v5.1.0`

 - **FEAT**(patrol_cli_plus): forward `--tags`/`--exclude-tags` to the web runner as `PATROL_WEB_GREP`/`PATROL_WEB_GREP_INVERT`, so web test runs can be filtered by tag like native runs already are. ([77896d10](https://github.com/Bdaya-Dev/patrol/commit/77896d10a5b77bd54ff562e85a7e47d32b7dc754))

## 2026-07-01

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.0.4`](#patrol_plus---v504)

---

#### `patrol_plus` - `v5.0.4`

 - **FIX**(patrol_plus): make iOS per-test relaunch robust on Xcode-26 / iOS-26 simulator ([#10](https://github.com/Bdaya-Dev/patrol/issues/10)). ([9aab2f34](https://github.com/Bdaya-Dev/patrol/commit/9aab2f34c5de347ee59050a642ebac619b3c067c))
 - **DOCS**(patrol_plus): add commit hash link to 5.0.3 changelog entry (melos format). ([965dfc06](https://github.com/Bdaya-Dev/patrol/commit/965dfc06bdc1eb535673f09ebab4057816d0b31f))


## 2026-06-30

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.0.3`](#patrol_cli_plus---v503)

---

#### `patrol_cli_plus` - `v5.0.3`

 - **FIX**(patrol_cli_plus): target iOS simulators by UDID in test-without-building. ([1e565329](https://github.com/Bdaya-Dev/patrol/commit/1e5653298e1628b81e5477aceff5d35edec93572))


## 2026-06-09

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_plus` - `v5.0.1`](#patrol_plus---v501)

---

#### `patrol_plus` - `v5.0.1`

 - **FIX**(patrol_plus): honour --web-init-timeout in web test discovery and fail loudly on 0 tests. ([c9d76e25](https://github.com/Bdaya-Dev/patrol/commit/c9d76e25d6179cafd381dcbbc8d4ecb822bcbd48))


## 2026-06-09

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`patrol_cli_plus` - `v5.0.1`](#patrol_cli_plus---v501)

---

#### `patrol_cli_plus` - `v5.0.1`

 - **FIX**(patrol_cli_plus): compatibility checker no longer kills `flutter pub deps` before reading it on large projects. ([64c27d81](https://github.com/Bdaya-Dev/patrol/commit/64c27d8104e09ee60674713041173165a122519a))

