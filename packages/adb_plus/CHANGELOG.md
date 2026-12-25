<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.2.0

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

- Also ships the upstream adb change listed under 0.6.2 below. It reaches adb_plus for the first time in this release.
- **FIX**(adb_plus): `Adb.uninstall` could wait forever when `adb uninstall` never returned. It
  now kills the command and throws `AdbTimeout` after 2 minutes.
- **FIX**(adb_plus): `Adb.install` had the same problem. It now kills `adb install` and throws
  `AdbTimeout` after 10 minutes, which leaves room to copy and install a large APK. The
  stopped command throws `AdbCommandTimeout`, an `AdbTimeout` with the arguments, the limit and
  whether `adb` was still running. For an install or uninstall it also carries what
  `adb devices -l` reports. The processes `adb` started are killed with it, except an adb
  server, which other commands use. On Linux they are found even after `adb` has exited.
  Elsewhere they can't be then, or when `ps` or `taskkill` can't be run: a warning says so and
  `treeKill` is false.
- **FIX**(adb_plus): `package:adb_plus/adb.dart` now exports `AdbInternals`, with the
  `ProcessStarter`, `ToolRunner` and `MarkedProcessFinder` types, so callers can apply the same limits to an `adb` they
  start themselves.
- **FIX**(adb_plus): the `adb` probe and `adb start-server` that run before every command had
  no working limit: a hung probe blocked forever, and each abandoned `start-server` stayed
  running. Both are now killed when their 10 s run out.
- **FIX**(adb_plus): `Adb.uninstall` and the other calls that wait for the `package` or
  `activity` service could hang on a healthy device: forever in 5.1.0, which had no time limit.
  The check ran `adb shell service list`, which calls into every registered service, so one
  service that didn't answer hung it, and that first call used the whole timeout. The check now
  runs `service check <name>`, which asks only about that service, and a check that hasn't
  answered after 10 s is killed and retried. `adb` is started directly, without a shell, so
  the kill reaches it and a hung check no longer outlives the CLI.
- Replace `custom_lint` with `leancode_lint` 28, which runs as an analyzer plugin, and fix the new lint warnings. No behavior changes. (#3523)

## 5.1.0

 - **FEAT**: sync upstream leancodepl/patrol to 4e19760bd (2026-08-31) ([#53](https://github.com/Bdaya-Dev/patrol/issues/53)). ([68a4712d](https://github.com/Bdaya-Dev/patrol/commit/68a4712d08a74c013499d2ba9f77a6271023efa5))

## 5.0.1

 - **DOCS**: independent-fork notice, LeanCode de-branding, Apache-2.0 §4(b) notices ([#50](https://github.com/Bdaya-Dev/patrol/issues/50)). ([17cee4d8](https://github.com/Bdaya-Dev/patrol/commit/17cee4d8aa1a5938bddfef408340017fea7a1001))

<!-- Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md. -->
## 5.0.0

- Fork of `adb` as `adb_plus` for independent pub.dev publishing.
- Bump version to 5.0.0 to align with the patrol_plus ecosystem.

## 0.6.2

- Waiting for the ADB server or a device's package and activity services gives up after 2 minutes
  with an `AdbTimeout`. `Adb(readyTimeout: ...)` sets a different limit. (#3424)

## 0.6.1

- Add `pull` and `remove` methods to `Adb`, so callers use one place for adb resolution and device handling instead of raw `adb` invocations. (#3222)

## 0.6.0

- Bump `custom_lint` to `0.7.0` and `leancode_lint` to `14.3.0`. (#2574)
- Bump `leancode_lint` to `17.0.0`. (#2687)
- Bump minimum Dart SDK to version 3.8.0 (#2687)

## 0.5.0

- Add `logcat` method to `Adb` (#2387)

## 0.4.1

- Bump minimum Dart SDK to version 3.5.0 (#2371)

## 0.4.0

- Add `getForwardedPorts` method to `Adb` (#2332)
- Bump minimum Dart SDK to version 3.3.0-0 (#1917)

## 0.3.0

- Clean up (#1903)
  - Bump minimum Dart SDK version to 3.1.0
  - Remove `mocktail` from `dependecnies`
  - Update `issue_tracker` and `repository` fields in pubspec

## 0.2.5

- Throw an exception if `adb` executable is not present in $PATH (#1118)

## 0.2.4+2

- Fix publish workflow (#955) (#956)

## 0.2.4+1

- Use automated publishing with GitHub Actions on pub.dev (#953)

## 0.2.4

- Wait for the `activity` service before installing, uninstalling, and
  instrumenting (#616)

## 0.2.3

- Fix infinite waiting for `package` service when more than a single device
  device is attached (#553)

## 0.2.2

- Wait for the `package` service before installing, uninstalling, and
  instrumenting (#539)

## 0.2.1+2

- Fix broken changelog display (#294)

## 0.2.1+1

- Populate `homepage` field in `pubspec.yaml` (#254)

## 0.2.1

- Populate missing fields in `pubspec.yaml`, improve README (#254)

## 0.2.0

- `Adb.instrument` now returns a `Process`

## 0.1.6

- Return a cancel function from `Adb.forwardPorts` method

## 0.1.5

- Remove `Adb.forceInstallApk` because it was too high level and flaky

## 0.1.4

- Fix `AdbInstallFailedUpdateIncompatible.fromStdErr` not parsing the error
  message correctly

## 0.1.3

- Always ensure that `adb` dameon is running

## 0.1.2

- Move `adb start-server` to `Adb.init` method

## 0.1.1

- Ensure that `adbd` is running in `Adb` constructor

## 0.1.0

- Make API a bit more object-oriented to enable testing
- Add support for `adb devices`

## 0.0.4

- Fix wrong order of arguments for `instrument()`

## 0.0.3

- Make it possible to pass arguments to `instrument()` method

## 0.0.2

- Fix bugs that arose during migration

## 0.0.2

- Initial release. Move code from `package:maestro_cli`
