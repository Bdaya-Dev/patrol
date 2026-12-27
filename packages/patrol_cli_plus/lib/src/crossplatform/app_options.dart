// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:convert' show base64Encode, utf8;
import 'dart:io' show Platform;

import 'package:meta/meta.dart';
import 'package:path/path.dart' show basename;
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';

class FlutterAppOptions {
  const FlutterAppOptions({
    required this.command,
    required this.target,
    required this.flavor,
    required this.buildMode,
    required this.dartDefines,
    required this.dartDefineFromFilePaths,
    required this.buildName,
    required this.buildNumber,
    this.noTreeShakeIcons = false,
  });

  final FlutterCommand command;
  final String target;
  final String? flavor;
  final BuildMode buildMode;
  final Map<String, String> dartDefines;
  final List<String> dartDefineFromFilePaths;
  final String? buildName;
  final String? buildNumber;
  final bool noTreeShakeIcons;

  /// Translates these options into a proper `flutter attach`.
  @nonVirtual
  List<String> toFlutterAttachInvocation() {
    final cmd = [
      ...[command.executable, ...command.arguments],
      'attach',
      '--no-version-check',
      '--suppress-analytics',
      '--debug',
      ...['--target', target],
      for (final dartDefine in dartDefines.entries) ...[
        '--dart-define',
        '${dartDefine.key}=${dartDefine.value}',
      ],
      for (final dartDefineFromFilePath in dartDefineFromFilePaths) ...[
        '--dart-define-from-file',
        dartDefineFromFilePath,
      ],
    ];

    return cmd;
  }

  /// Translates these options into a host `flutter test` invocation that runs
  /// the bundle in build-time discovery mode and writes the test manifest to
  /// [manifestOutputPath].
  ///
  /// The same `--dart-define`s as the real build are forwarded on purpose: a
  /// test description can be built from a dart-define (e.g. a target env), so
  /// discovery must see the exact same config or the manifest names would
  /// diverge from what the on-device run registers.
  ///
  /// Only the internal `patrol_test_explorer` test is allowed to run
  /// (`--plain-name`). Declaring the tests is what builds the group tree, so the
  /// manifest stays complete, but nothing else is *scheduled* - which means no
  /// `setUp`/`tearDown`/`setUpAll`/`tearDownAll` around the user's tests ever
  /// executes during discovery. That holds regardless of how those hooks were
  /// registered (plain `setUp`, `patrolSetUp`, or a project's own wrapper), so
  /// device-dependent fixtures can't break the host discovery run.
  ///
  /// The run happens on the developer's machine, so [targetPlatform] tells the
  /// bundle which platform the tests are really being built for - that's what
  /// backs `patrolTargetPlatform`.
  @nonVirtual
  List<String> toFlutterTestDiscoveryInvocation({
    required String manifestOutputPath,
    required TargetPlatform targetPlatform,
  }) {
    return [
      ...[command.executable, ...command.arguments],
      'test',
      target,
      '--suppress-analytics',
      // Keep in sync with the explorer test name emitted by TestBundler.
      ...['--plain-name', 'patrol_test_explorer'],
      ...['--dart-define', 'PATROL_TEST_DISCOVERY=true'],
      ...['--dart-define', 'PATROL_MANIFEST_OUTPUT=$manifestOutputPath'],
      ...[
        '--dart-define',
        'PATROL_TEST_DISCOVERY_PLATFORM=${targetPlatform.name.toLowerCase()}',
      ],
      for (final dartDefine in dartDefines.entries) ...[
        '--dart-define',
        '${dartDefine.key}=${dartDefine.value}',
      ],
      for (final dartDefineFromFilePath in dartDefineFromFilePaths) ...[
        '--dart-define-from-file',
        dartDefineFromFilePath,
      ],
    ];
  }
}

/// The environment variable [AndroidAppOptions.toGradleDartDefinesEnvironment]
/// uses to carry the `dart-defines` payload. MUST be a valid shell
/// identifier -- see that method's doc comment for why.
const dartDefinesGradleEnvVar = 'PATROL_GRADLE_DART_DEFINES';

/// Contents of the Gradle `--init-script` that reads
/// [dartDefinesGradleEnvVar] and sets it as the `dart-defines` project
/// property Flutter's Gradle plugin reads, before any project's own
/// `build.gradle` (and therefore `apply plugin:
/// "dev.flutter.flutter-gradle-plugin"`) is evaluated.
///
/// `gradle.beforeProject` fires immediately before each project is
/// evaluated -- i.e. before that project's build script, including its
/// `apply plugin` lines, has run -- so the `dart-defines` extra property is
/// in place well before `FlutterPlugin`'s own property read (which happens
/// later still, in a lazy `applicationVariants.configureEach` callback that
/// AGP invokes after the whole project has been evaluated). Verified live
/// against real Gradle 8.14.3 on Linux (dash) and Windows: the value tracks
/// correctly across repeated invocations against a REUSED daemon (no
/// staleness), including when the invoking shell is dash.
const dartDefinesGradleInitScriptContents =
    '''
// Generated by patrol_cli_plus. Forwards the "dart-defines" Gradle project
// property through an environment variable with a valid identifier name.
//
// ORG_GRADLE_PROJECT_<name> -- Gradle's own project-property-via-env
// convention -- is NOT used here because "dart-defines" contains a dash,
// which is not a valid shell/environment-variable identifier character. On
// Linux and macOS, Process.start(runInShell: true) runs the child through
// /bin/sh; where /bin/sh is dash (e.g. Ubuntu, Debian), dash drops any
// environment variable with an invalid name before gradlew (itself a
// #!/bin/sh script) ever sees it, silently losing every dart-define. bash
// (macOS's /bin/sh) does not have this problem, but relying on that would
// make the fix shell-dependent. See PR #67 on Bdaya-Dev/patrol for the live
// probe. This script uses a valid name and sets the "dart-defines" project
// property directly instead, which works identically on every shell.
gradle.beforeProject { project ->
    def dartDefinesValue = System.getenv("$dartDefinesGradleEnvVar")
    if (dartDefinesValue != null) {
        project.ext.set("dart-defines", dartDefinesValue)
    }
}
''';

class AndroidAppOptions {
  const AndroidAppOptions({
    required this.flutter,
    this.packageName,
    required this.appServerPort,
    required this.testServerPort,
    required this.uninstall,
    this.emitTestManifest = false,
    this.extraDartDefinesFromFile = const {},
  });

  final FlutterAppOptions flutter;
  final String? packageName;
  final int appServerPort;
  final int testServerPort;
  final bool uninstall;

  /// Whether to discover Dart tests at build time (host `flutter test`) and
  /// generate static JUnit test methods, so each Dart test becomes a real,
  /// individually-selectable native test. Experimental, opt-in.
  final bool emitTestManifest;

  /// The contents of `--dart-define-from-file` (and, separately, the
  /// implicit `.patrol.env`), decoded. SEPARATE from [flutter]'s own
  /// `dartDefines` -- which is the map every OTHER platform (iOS, macOS,
  /// web, desktop, `flutter attach`, host test discovery) forwards to
  /// Flutter's own `--dart-define`/`--dart-define-from-file` flags, where
  /// Flutter itself reads the file and these values never touch patrol's
  /// argv. Gradle has no equivalent of `--dart-define-from-file`: its ONLY
  /// define channel is the `dart-defines` project property (see
  /// [toGradleDartDefinesEnvironment]), so these values must be folded in
  /// there instead, delivered via environment rather than argv.
  final Map<String, String> extraDartDefinesFromFile;

  String get description => 'apk with entrypoint ${basename(flutter.target)}';

  /// The [dartDefinesGradleEnvVar] environment variable Gradle needs to
  /// receive the same `dart-defines` project property that used to be
  /// passed as `-Pdart-defines=<base64>` on this process's own argv
  /// (readable by any local process via `ps`/Task Manager).
  ///
  /// Gradle resolves a project property from either `-P<name>=value` on its
  /// command line OR an `ORG_GRADLE_PROJECT_<name>` environment variable --
  /// see
  /// https://docs.gradle.org/current/userguide/build_environment.html#sec:project_properties
  /// -- but `ORG_GRADLE_PROJECT_dart-defines` is not usable: `dart-defines`
  /// contains a dash, which is not a valid identifier, and on Linux/macOS
  /// `Process.start(runInShell: true)` runs the child through `/bin/sh`;
  /// where `/bin/sh` is dash (Ubuntu, Debian, ...), dash drops any
  /// environment variable with an invalid name before `gradlew` (itself a
  /// `#!/bin/sh` script) ever sees it, losing every define. The caller must
  /// instead merge this into the environment of whatever process runs a
  /// Gradle invocation returned by [toGradleAssembleInvocation] /
  /// [toGradleAssembleTestInvocation] / [toGradleConnectedTestInvocation],
  /// AND pass that same invocation's `dartDefinesGradleInitScriptPath`
  /// parameter as a path to [dartDefinesGradleInitScriptContents] written to
  /// disk, which reads this valid-identifier variable and sets the
  /// `dart-defines` project property directly. None of the three invocation
  /// methods add `-Pdart-defines` to argv any more.
  ///
  /// File entries come FIRST and `flutter.dartDefines` (CLI `--dart-define`
  /// plus patrol's own internal defines) come LAST, so a CLI/internal entry
  /// overrides a file entry with the same key -- matching Flutter's own
  /// `--dart-define-from-file` precedence ("Entries from `--dart-define`
  /// with identical keys take precedence over entries from these files"),
  /// so Android behaves the same as every other platform.
  Map<String, String> toGradleDartDefinesEnvironment() {
    final effectiveDartDefines = {
      ...extraDartDefinesFromFile,
      ...flutter.dartDefines,
    };
    if (effectiveDartDefines.isEmpty) {
      return const {};
    }

    final dartDefinesString = StringBuffer();
    for (var i = 0; i < effectiveDartDefines.length; i++) {
      final entry = effectiveDartDefines.entries.elementAt(i);
      final pair = utf8.encode('${entry.key}=${entry.value}');
      dartDefinesString.write(base64Encode(pair));
      if (i != effectiveDartDefines.length - 1) {
        dartDefinesString.write(',');
      }
    }

    return {dartDefinesGradleEnvVar: dartDefinesString.toString()};
  }

  List<String> toGradleAssembleInvocation({
    required bool isWindows,
    String? dartDefinesGradleInitScriptPath,
  }) {
    // for example: assembleDevDebug, assembleRelease
    return _toGradleInvocation(
      isWindows: isWindows,
      task: 'assemble$_effectiveFlavor$_buildMode',
      dartDefinesGradleInitScriptPath: dartDefinesGradleInitScriptPath,
    );
  }

  /// When [testUtilExport] is set, the same Gradle run also copies the
  /// `androidTestUtil` APKs (orchestrator, test-services) into its `outputDir`
  /// using the init script at its `initScript` path.
  List<String> toGradleAssembleTestInvocation({
    required bool isWindows,
    ({String initScript, String outputDir})? testUtilExport,
    String? dartDefinesGradleInitScriptPath,
  }) {
    // for example: assembleDevDebugAndroidTest, assembleReleaseAndroidTest
    final cmd = _toGradleInvocation(
      isWindows: isWindows,
      task: 'assemble$_effectiveFlavor${_buildMode}AndroidTest',
      noUninstallAfterTests: !uninstall,
      dartDefinesGradleInitScriptPath: dartDefinesGradleInitScriptPath,
    );
    if (testUtilExport != null) {
      cmd.addAll([
        ':app:$exportAndroidTestUtilTask',
        '--init-script',
        testUtilExport.initScript,
        '-P$androidTestUtilDirProperty=${testUtilExport.outputDir}',
      ]);
    }
    return cmd;
  }

  /// Gradle task registered by the test-util export init script.
  static const exportAndroidTestUtilTask = 'patrolExportAndroidTestUtil';

  /// Gradle property holding the directory the test-util APKs are copied to.
  static const androidTestUtilDirProperty = 'patrol-test-util-dir';

  List<String> toGradleConnectedTestInvocation({
    required bool isWindows,
    String? onlyTestClass,
    String? dartDefinesGradleInitScriptPath,
  }) {
    // for example: connectedDevDebugAndroidTest, connectedReleaseAndroidTest
    return _toGradleInvocation(
      isWindows: isWindows,
      task: 'connected$_effectiveFlavor${_buildMode}AndroidTest',
      noUninstallAfterTests: !uninstall,
      // Restrict the run to the generated static class (the Android analog of
      // iOS `-only-testing`). This also stops the parameterized host class from
      // performing its runtime discovery launch.
      onlyTestClass: onlyTestClass,
      dartDefinesGradleInitScriptPath: dartDefinesGradleInitScriptPath,
    );
  }

  List<String> toGradleAppDependencies({required bool isWindows}) {
    final List<String> cmd;
    if (isWindows) {
      cmd = <String>[r'.\gradlew.bat'];
    } else {
      cmd = <String>['./gradlew'];
    }

    // Add Gradle task
    cmd.add(':app:dependencies');

    return cmd;
  }

  String get _buildMode => flutter.buildMode.androidName;

  String get _effectiveFlavor {
    var flavor = flutter.flavor ?? '';
    if (flavor.isNotEmpty) {
      flavor = flavor[0].toUpperCase() + flavor.substring(1);
    }
    return flavor;
  }

  /// Translates these options into a proper Gradle invocation.
  List<String> _toGradleInvocation({
    required bool isWindows,
    required String task,
    bool noUninstallAfterTests = false,
    String? onlyTestClass,
    String? dartDefinesGradleInitScriptPath,
  }) {
    final List<String> cmd;
    if (isWindows) {
      cmd = <String>[r'.\gradlew.bat'];
    } else {
      cmd = <String>['./gradlew'];
    }

    // Deliver dart-defines via --init-script (reading the valid-identifier
    // dartDefinesGradleEnvVar from the environment) rather than -P on argv
    // -- see toGradleDartDefinesEnvironment's doc comment. The caller must
    // ALSO merge toGradleDartDefinesEnvironment() into this invocation's
    // environment for the init script to have anything to read.
    if (dartDefinesGradleInitScriptPath != null) {
      cmd.addAll(['--init-script', dartDefinesGradleInitScriptPath]);
    }

    // Add Gradle task
    cmd.add(':app:$task');

    // Add Dart test target
    final target = '-Ptarget=${flutter.target}';
    cmd.add(target);

    // SECURITY: dart-defines are deliberately NOT added to argv here --
    // see toGradleDartDefinesEnvironment's doc comment. The caller must
    // merge that into this invocation's environment instead.

    /// In Android Gradle Plugin 8.1.0 default behaviour has been changed
    /// and the application is uninstalled after integration tests.
    /// An issue has been reported:
    /// AGP 8.1.0 uninstalls app after running instrumented tests - 7.4.2 does not:
    /// https://issuetracker.google.com/issues/295039976
    /// New solution to change this behaviour has been introduced in AGP 8.2.0:
    /// https://developer.android.com/build/releases/past-releases/agp-8-2-0-release-notes
    ///
    /// To keep the app installed after the test finishes on Android
    /// with AGP 8.2 or higher, add in `gradle.properties`:
    /// ```
    /// android.injected.androidTest.leaveApksInstalledAfterRun=true
    /// ```
    if (noUninstallAfterTests) {
      cmd.add('-Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true');
    }

    // Ports for the native automator servers, plus a flag apps can use to
    // detect a Patrol Gradle build.
    cmd
      ..add('-Papp-server-port=$appServerPort')
      ..add('-Ptest-server-port=$testServerPort')
      ..add('-Ppatrol-enabled=true');

    // Run only the generated static test class, if requested.
    if (onlyTestClass != null) {
      cmd.add(
        '-Pandroid.testInstrumentationRunnerArguments.class=$onlyTestClass',
      );
    }

    return cmd;
  }
}

class IOSAppOptions {
  IOSAppOptions({
    required this.flutter,
    this.bundleId,
    required this.scheme,
    required this.configuration,
    required this.simulator,
    required this.osVersion,
    required this.appServerPort,
    required this.testServerPort,
    this.fullIsolation = false,
    this.clearIOSPermissions = false,
    this.screenshotOnFailure = false,
    this.emitTestManifest = false,
  });

  final FlutterAppOptions flutter;
  final String? bundleId;
  final String scheme;
  final String configuration;
  final String osVersion;
  final bool simulator;
  final int appServerPort;
  final int testServerPort;
  final bool fullIsolation;
  final bool clearIOSPermissions;

  /// Whether the native runner captures a failure screenshot when the Dart
  /// failure hook can't (the app never became ready, or died mid-test).
  final bool screenshotOnFailure;

  /// Whether to discover Dart tests at build time (host `flutter test`) and
  /// embed a manifest into the test bundle, so the native runner can skip the
  /// runtime discovery launch. Experimental, opt-in.
  final bool emitTestManifest;

  String get description {
    final platform = simulator ? 'simulator' : 'device';
    return 'app with entrypoint ${basename(flutter.target)} for iOS $platform';
  }

  /// Translates these options into a proper flutter build invocation, which
  /// runs before xcodebuild and performs configuration.
  List<String> toFlutterBuildInvocation(BuildMode buildMode) {
    final cmd = [
      ...[flutter.command.executable, ...flutter.command.arguments],
      ...['build', 'ios'],
      '--no-version-check',
      '--suppress-analytics',
      ...[
        '--config-only',
        '--no-codesign',
        '--${buildMode.name}', // for example '--debug',
        if (simulator) '--simulator',
        if (flutter.noTreeShakeIcons) '--no-tree-shake-icons',
      ],
      if (flutter.flavor case final flavor?) ...['--flavor', flavor],
      if (flutter.buildName case final buildName?) ...[
        '--build-name',
        buildName,
      ],
      if (flutter.buildNumber case final buildNumber?) ...[
        '--build-number',
        buildNumber,
      ],
      ...['--target', flutter.target],
      for (final dartDefine in flutter.dartDefines.entries) ...[
        '--dart-define',
        '${dartDefine.key}=${dartDefine.value}',
      ],
      for (final dartDefineFromFilePath in flutter.dartDefineFromFilePaths) ...[
        '--dart-define-from-file',
        dartDefineFromFilePath,
      ],
    ];

    return cmd;
  }

  /// Translates these options into a proper `xcodebuild build-for-testing`
  /// invocation.
  List<String> buildForTestingInvocation() {
    final cmd = [
      ...['xcodebuild', 'build-for-testing'],
      ...['-workspace', 'Runner.xcworkspace'],
      ...['-scheme', scheme],
      ...['-configuration', configuration],
      ...['-sdk', if (simulator) 'iphonesimulator' else 'iphoneos'],
      ...[
        '-destination',
        'generic/platform=${simulator ? 'iOS Simulator' : 'iOS'}',
      ],
      '-quiet',
      ...['-derivedDataPath', '../build/ios_integ'],
      r'OTHER_SWIFT_FLAGS=$(inherited) -D PATROL_ENABLED',
      r'OTHER_LDFLAGS=$(inherited) -weak_framework XCTest -F$(PLATFORM_DIR)/Developer/Library/Frameworks -L$(PLATFORM_DIR)/Developer/usr/lib',
      'OTHER_CFLAGS=\$(inherited) -D FULL_ISOLATION=${fullIsolation ? 1 : 0} -D CLEAR_PERMISSIONS=${clearIOSPermissions ? 1 : 0} -D PATROL_SCREENSHOT_ON_FAILURE=${screenshotOnFailure ? 1 : 0}',
    ];

    return cmd;
  }

  /// Translates these options into a proper `xcodebuild test-without-building`
  /// invocation.
  ///
  /// When [onlyTesting] is non-empty, one `-only-testing` selector is emitted per
  /// entry (`RunnerUITests/<selector>`, where a selector is `<class>/<method>`),
  /// restricting the run to those specific generated tests.
  ///
  /// Otherwise the whole `RunnerUITests` class runs, except under
  /// [staticRunner]: the generated tests then live in per-file subclasses, so the
  /// run is left unrestricted and XCTest picks them all up (the base class holds
  /// no tests). Per-test selectors require the static codegen (build-time
  /// discovery).
  List<String> testWithoutBuildingInvocation(
    Device device, {
    required String xcTestRunPath,
    required String resultBundlePath,
    List<String> onlyTesting = const [],
    bool staticRunner = false,
  }) {
    // Target simulators by their exact UDID. The previous
    // `platform=iOS Simulator,OS=$osVersion,name=$name` specifier failed to
    // resolve a booted simulator ("xcodebuild: error: Unable to find a
    // device matching the provided destination specifier" -> exit 70) when
    // OS was `latest` or the runtime enumeration was slow on CI; `id=<udid>`
    // is unambiguous and resolves instantly. Real devices are addressed by
    // `platform=iOS,id=<id>` so that device names containing commas cannot
    // break the specifier. `osVersion` (the `--ios` flag) is retained for
    // backward compatibility but is no longer used for simulators.
    final destination = device.real
        ? 'platform=iOS,id=${device.id}'
        : 'id=${device.id}';

    final cmd = [
      ...['xcodebuild', 'test-without-building'],
      ...['-xctestrun', xcTestRunPath],
      if (onlyTesting.isNotEmpty)
        for (final selector in onlyTesting) ...[
          '-only-testing',
          'RunnerUITests/$selector',
        ]
      else if (!staticRunner) ...[
        '-only-testing',
        'RunnerUITests/RunnerUITests',
      ],
      ...['-destination', destination],
      ...['-destination-timeout', _iosDestinationTimeoutSeconds()],
      ...['-resultBundlePath', resultBundlePath],
    ];

    return cmd;
  }
}

/// The `-destination-timeout` value (in seconds) for `xcodebuild
/// test-without-building` when targeting a booted simulator by its UDID.
///
/// Resolving a freshly-booted simulator can take several seconds on slow or
/// first-boot CI images (notably the macOS 26 / Xcode 26 runner, where the
/// initial CoreSimulator/CoreDevice enumeration is slow), so the previous
/// hardcoded `1` produced spurious "Unable to find a device matching the
/// provided destination specifier" (exit 70) failures even though the device
/// was already booted. Defaults to `30`; override with the
/// `PATROL_DESTINATION_TIMEOUT` environment variable (a positive integer
/// number of seconds).
String _iosDestinationTimeoutSeconds() {
  final raw = Platform.environment['PATROL_DESTINATION_TIMEOUT'];
  if (raw != null) {
    final parsed = int.tryParse(raw.trim());
    if (parsed != null && parsed > 0) {
      return parsed.toString();
    }
  }
  return '30';
}

class MacOSAppOptions {
  MacOSAppOptions({
    required this.flutter,
    this.bundleId,
    required this.scheme,
    required this.configuration,
    required this.appServerPort,
    required this.testServerPort,
  });

  final FlutterAppOptions flutter;
  final String? bundleId;
  final String scheme;
  final String configuration;
  final int appServerPort;
  final int testServerPort;

  String get description {
    return 'app with entrypoint ${basename(flutter.target)} for macos';
  }

  /// Translates these options into a proper flutter build invocation, which
  /// runs before xcodebuild and performs configuration.
  List<String> toFlutterBuildInvocation(BuildMode buildMode) {
    final cmd = [
      ...[flutter.command.executable, ...flutter.command.arguments],
      ...['build', 'macos'],
      '--no-version-check',
      '--suppress-analytics',
      ...[
        '--config-only',
        '--${buildMode.name}', // for example '--debug',
      ],
      if (flutter.flavor case final flavor?) ...['--flavor', flavor],
      if (flutter.buildName case final buildName?) ...[
        '--build-name',
        buildName,
      ],
      if (flutter.buildNumber case final buildNumber?) ...[
        '--build-number',
        buildNumber,
      ],
      ...['--target', flutter.target],
      for (final dartDefine in flutter.dartDefines.entries) ...[
        '--dart-define',
        '${dartDefine.key}=${dartDefine.value}',
      ],
      for (final dartDefineFromFilePath in flutter.dartDefineFromFilePaths) ...[
        '--dart-define-from-file',
        dartDefineFromFilePath,
      ],
    ];

    return cmd;
  }

  /// Translates these options into a proper `xcodebuild build-for-testing`
  /// invocation.
  List<String> buildForTestingInvocation() {
    final cmd = [
      ...['xcodebuild', 'build-for-testing'],
      ...['-workspace', 'Runner.xcworkspace'],
      ...['-scheme', scheme],
      ...['-configuration', configuration],
      '-quiet',
      ...['-derivedDataPath', '../build/macos_integ'],
      r'OTHER_SWIFT_FLAGS=$(inherited) -D PATROL_ENABLED',
      r'OTHER_LDFLAGS=$(inherited) -weak_framework XCTest -F$(PLATFORM_DIR)/Developer/Library/Frameworks -L$(PLATFORM_DIR)/Developer/usr/lib',
      'CODE_SIGNING_ALLOWED=NO',
      'CODE_SIGN_IDENTITY=-',
    ];

    return cmd;
  }

  /// Translates these options into a proper `xcodebuild test-without-building`
  /// invocation.
  List<String> testWithoutBuildingInvocation(
    Device device, {
    required String xcTestRunPath,
    required String resultBundlePath,
  }) {
    final cmd = [
      ...['xcodebuild', 'test-without-building'],
      ...['-xctestrun', xcTestRunPath],
      ...['-only-testing', 'RunnerUITests/RunnerUITests'],
      ...['-destination', 'platform=macOS'],
      ...['-resultBundlePath', resultBundlePath],
      '-verbose',
    ];

    return cmd;
  }
}

class DesktopAppOptions {
  const DesktopAppOptions({
    required this.flutter,
    required this.platform,
    required this.appServerPort,
  });

  final FlutterAppOptions flutter;
  final TargetPlatform platform;
  final int appServerPort;

  String get platformName =>
      platform == TargetPlatform.linux ? 'linux' : 'windows';

  String get description {
    return 'app with entrypoint ${basename(flutter.target)} for $platformName';
  }

  List<String> toFlutterBuildInvocation() {
    final cmd = [
      flutter.command.executable,
      ...flutter.command.arguments,
      'build',
      platformName,
      '--target=${flutter.target}',
      '--${flutter.buildMode.name}',
      if (flutter.noTreeShakeIcons) '--no-tree-shake-icons',
      ...flutter.dartDefines.entries.map(
        (e) => '--dart-define=${e.key}=${e.value}',
      ),
      ...flutter.dartDefineFromFilePaths.map(
        (e) => '--dart-define-from-file=$e',
      ),
    ];

    return cmd;
  }
}

class WebAppOptions {
  const WebAppOptions({
    required this.flutter,
    this.resultsDir,
    this.reportDir,
    this.retries,
    this.video,
    this.trace,
    this.timeout,
    this.workers,
    this.reporter,
    this.locale,
    this.timezone,
    this.colorScheme,
    this.geolocation,
    this.permissions,
    this.userAgent,
    this.viewport,
    this.globalTimeout,
    this.shard,
    this.headless,
    this.webPort,
    this.webHostname,
    this.webTlsCertPath,
    this.webTlsCertKeyPath,
    this.serverTimeout,
    this.browserArgs,
    this.channel,
    this.executablePath,
    this.slowMo,
    this.chromiumSandbox,
    this.downloadsPath,
    this.ignoreDefaultArgs,
    this.proxy,
    this.browserTimeout,
    this.tracesDir,
    this.bypassCsp,
    this.storagePartitioning,
    this.ignoreHttpsErrors,
    this.offline,
    this.httpCredentials,
    this.extraHttpHeaders,
    this.screenshot,
    this.storageState,
    this.acceptDownloads,
    this.initTimeout,
    this.grep,
    this.grepInvert,
    this.errorDetection = false,
    this.errorAllow,
    this.errorExpect,
    this.redactArtifacts = true,
    this.redactSelectors,
    this.redactColor,
    this.autoSemantics = true,
    this.authFlow,
    this.authStateFile,
    this.authFlowModule,
    this.webBaseUrl,
    this.webSmokeFlowModule,
  });

  final FlutterAppOptions flutter;
  final String? resultsDir;
  final String? reportDir;
  final int? retries;
  final String? video;

  /// Trace mode for Playwright. Valid values: off, on, retain-on-failure,
  /// on-first-retry, on-all-retries, retain-on-first-failure.
  final String? trace;
  final int? timeout;
  final int? workers;
  final String? reporter;
  final String? locale;
  final String? timezone;
  final String? colorScheme;
  final String? geolocation;
  final String? permissions;
  final String? userAgent;
  final String? viewport;
  final int? globalTimeout;
  final String? shard;
  final bool? headless;
  final int? webPort;

  /// Hostname Flutter's web server binds to, forwarded as `--web-hostname`.
  ///
  /// Flutter defaults to `localhost`, which is the other half of the OpenID
  /// Connect registration problem [webTlsCertPath] addresses. Dynamic Client
  /// Registration 1.0 section 2: "Web Clients using the OAuth Implicit Grant
  /// Type MUST only register URLs using the https scheme as `redirect_uris`;
  /// they MUST NOT use localhost as the hostname." Both halves bind, so an
  /// implicit or hybrid RP needs a real hostname as well as TLS -- resolve it
  /// to a loopback address in `hosts` and issue the certificate for it.
  final String? webHostname;

  /// Path to the TLS certificate Flutter's web server serves with, forwarded
  /// as `--web-tls-cert-path`.
  ///
  /// Serving the app over https is not cosmetic for an OpenID Connect relying
  /// party: OpenID Connect Dynamic Client Registration 1.0 section 2 requires a
  /// client whose `application_type` is `web` to register only https
  /// `redirect_uris`, and a conformance provider refuses the authorization
  /// request outright when an implicit or hybrid flow arrives with an http one.
  /// Without this the implicit and hybrid profiles cannot be exercised at all.
  ///
  /// Must be set together with [webTlsCertKeyPath]. Flutter rejects a half-pair
  /// itself -- `HttpsConfig.parse` throws -- so patrol validates early only to
  /// fail before spawning a process, with a message naming these option names.
  final String? webTlsCertPath;

  /// Path to the key for [webTlsCertPath], forwarded as
  /// `--web-tls-cert-key-path`.
  final String? webTlsCertKeyPath;

  final String? browserArgs;
  final String? channel;
  final String? executablePath;
  final int? slowMo;
  final bool? chromiumSandbox;
  final String? downloadsPath;
  final String? ignoreDefaultArgs;
  final String? proxy;
  final int? browserTimeout;
  final String? tracesDir;
  final bool? bypassCsp;

  /// Keeps Chromium's third-party storage partitioning on, which Playwright
  /// turns off by default.
  final bool? storagePartitioning;
  final bool? ignoreHttpsErrors;
  final bool? offline;
  final String? httpCredentials;
  final String? extraHttpHeaders;
  final String? screenshot;
  final String? storageState;
  final bool? acceptDownloads;

  /// Timeout in seconds for the web server to start.
  /// Defaults to 120 seconds (2 minutes) if not specified.
  final int? serverTimeout;

  /// Timeout in milliseconds for the Flutter/Dart side to call back
  /// __patrol__onInitialised during page initialisation.
  /// Defaults to 120000 ms (2 minutes) if not specified.
  final int? initTimeout;

  /// Comma-separated list of tags; only web tests carrying at least one of
  /// these tags are run (the `--tags` filter, applied to the discovered test
  /// list in the web runner). Null means "no include filter" (run all).
  final String? grep;

  /// Comma-separated list of tags; web tests carrying any of these tags are
  /// excluded (the `--exclude-tags` filter). Applied after [grep].
  final String? grepInvert;

  /// Whether the web error gate (F-B) is enabled: fails a test if an
  /// un-allowlisted browser-level error (console SEVERE/SHOUT, uncaught page
  /// exception, failed request, or HTTP >= 400 response) is detected during
  /// its run. Off by default. Set by `--web-error-detection`.
  final bool errorDetection;

  /// Comma-separated list of substrings; a browser error detected by
  /// [errorDetection] whose text contains any of these (case-insensitively)
  /// is allowlisted rather than failing the test. Set by `--web-error-allow`.
  final String? errorAllow;

  /// JSON array of test-scoped expected web errors (test + endpoint +
  /// status); see the web runner's `parseExpectedErrors`. Set by
  /// `--web-error-expect`.
  final String? errorExpect;

  /// Whether to redact sensitive elements (every `input[type="password"]`
  /// plus any [redactSelectors]) out of captured PIXELS — screenshot and
  /// video frames. On by default; set to false via
  /// `--no-web-redact-artifacts`. See `sensitiveRedaction.ts` (web_runner)
  /// for why this needs a live DOM overlay rather than Playwright's own
  /// `page.screenshot({ mask })` — that option has no equivalent for video,
  /// and does not exist at all for the automatic on-failure screenshot.
  /// Also installed on the deployed-URL smoke path ([webBaseUrl] /
  /// `smokeTest.spec.ts`), so a `--web-smoke-flow-module` run against a
  /// real, often signed-in deployed site gets the same masking.
  ///
  /// Does NOT reach a `--web-trace`: Playwright records action arguments
  /// (e.g. a typed password) and DOM snapshots verbatim, so a value typed
  /// into a redacted field can still appear in the trace in plaintext even
  /// though every screenshot/video masks it. `test.dart` warns when
  /// `--web-trace` is combined with `--web-auth-flow`/`--web-auth-flow-module`/
  /// `--web-smoke-flow-module` for this reason.
  final bool redactArtifacts;

  /// JSON array of additional CSS selectors to redact, beyond the built-in
  /// `input[type="password"]`. Set by `--web-redact-selector`. Has no
  /// effect when [redactArtifacts] is false.
  final String? redactSelectors;

  /// CSS color for the redaction overlay (default `#FF00FF`, matching
  /// Playwright's own `page.screenshot({ mask })` default). Set by
  /// `--web-redact-color`.
  final String? redactColor;

  /// Whether to automatically dispatch a click on the CanvasKit
  /// `flt-semantics-placeholder` host element before every test's body runs,
  /// switching on Flutter's accessibility/semantics tree (otherwise off by
  /// default, so `page.getByRole()` etc. see nothing). A no-op on the HTML
  /// renderer. On by default; set by `--web-auto-semantics` /
  /// `--no-web-auto-semantics`. See `canvasKitSemantics.ts` (web_runner).
  final bool autoSemantics;

  /// JSON spec for the cross-origin auth prelude (F-A): drives a real
  /// identity-provider login by selector, on the same page/context the
  /// in-page test body runs on, before that body starts. Null (the default)
  /// means no prelude runs — every mocked-mode run, since `FakeAuthService`
  /// needs no real IdP round-trip. See `authFlows/oidc.ts` (web_runner) for
  /// the spec shape. Set by `--web-auth-flow`, forwarded as
  /// `PATROL_WEB_AUTH_FLOW`. Credentials are never carried in this value —
  /// the spec references environment-variable NAMES that are resolved on the
  /// CI/test-runner host at run time.
  final String? authFlow;

  /// Path to a JSON file used to cache/reuse a `--web-auth-flow` session
  /// across tests in the same run (Playwright `storageState` reuse — F-A
  /// speed follow-up). Null (the default) means the auth prelude, if any,
  /// runs fresh for every page needing it (today's behaviour, unchanged).
  /// When set, only the first page in the run that needs auth performs the
  /// live identity-provider round-trip; every subsequent page restores the
  /// cached cookies/localStorage instead. Set by `--web-auth-state-file`,
  /// forwarded as `PATROL_WEB_AUTH_STATE_FILE`. See
  /// `authFlows/sessionCache.ts` (web_runner) for the cache format.
  final String? authStateFile;

  /// Path to a Node/TS module (exporting an async `runAuthFlow` or
  /// `default` function taking `{ page, log, timeoutMs }`) that drives a
  /// custom cross-origin auth flow — the escape hatch for flows the
  /// declarative [authFlow] spec cannot express (e.g. a multi-page
  /// registration flow with an external email-code fetch; see
  /// `authFlows/module.ts` (web_runner) for the full rationale). Null (the
  /// default) means this mechanism is unused. Mutually exclusive with
  /// [authFlow] — passing both is an error. Set by `--web-auth-flow-module`,
  /// forwarded as `PATROL_WEB_AUTH_FLOW_MODULE`.
  final String? authFlowModule;

  /// F-URL — deployed-URL smoke mode. When set, `patrol test` skips building
  /// and serving a local Flutter web app entirely and instead runs the web
  /// test suite directly against this ALREADY-DEPLOYED URL (e.g. a
  /// production site or a preview/staging deployment). Because the deployed
  /// build was not compiled with the Patrol test harness, Patrol's native
  /// finders are unavailable in this mode — see [webSmokeFlowModule]. Null
  /// (the default) means the normal local build-and-serve flow runs. Set by
  /// `--web-base-url`. Not forwarded via [toEnvironmentVariables]; the web
  /// backend passes it straight through as the Playwright run's `BASE_URL`,
  /// exactly like the locally-served flow already does.
  final String? webBaseUrl;

  /// Path to a Node/TS module (exporting an async `default` function taking
  /// `{ page, log, baseUrl }`, or a `scenarios`/`default` array of
  /// `{ name, run }` entries) that drives app-specific assertions against
  /// [webBaseUrl] — the escape hatch [webBaseUrl] mode needs because Patrol's
  /// native finders don't exist there (see `smokeFlow.ts` (web_runner) for
  /// the full rationale; mirrors [authFlowModule]'s module-loading pattern).
  /// Null (the default) means only the built-in engine-mounts/no-console-
  /// error check runs. Set by `--web-smoke-flow-module`, forwarded as
  /// `PATROL_WEB_SMOKE_FLOW_MODULE`. Has no effect unless [webBaseUrl] is
  /// also set.
  final String? webSmokeFlowModule;

  /// Translates these options into environment variables consumed by the
  /// Playwright web runner. Unset options are omitted, except
  /// `PATROL_WEB_ERROR_DETECTION`, which is always present as `true`/`false`.
  Map<String, String> toEnvironmentVariables() {
    final values = <String, Object?>{
      'PATROL_WEB_RETRIES': retries,
      'PATROL_WEB_VIDEO': video,
      'PATROL_WEB_TIMEOUT': timeout,
      'PATROL_WEB_WORKERS': workers,
      'PATROL_WEB_REPORTER': reporter,
      'PATROL_WEB_LOCALE': locale,
      'PATROL_WEB_TIMEZONE': timezone,
      'PATROL_WEB_COLOR_SCHEME': colorScheme,
      'PATROL_WEB_GEOLOCATION': geolocation,
      'PATROL_WEB_PERMISSIONS': permissions,
      'PATROL_WEB_USER_AGENT': userAgent,
      'PATROL_WEB_VIEWPORT': viewport,
      'PATROL_WEB_GLOBAL_TIMEOUT': globalTimeout,
      'PATROL_WEB_SHARD': shard,
      'PATROL_WEB_HEADLESS': headless,
      'PATROL_WEB_BROWSER_ARGS': browserArgs,
      'PATROL_WEB_CHANNEL': channel,
      'PATROL_WEB_EXECUTABLE_PATH': executablePath,
      'PATROL_WEB_SLOW_MO': slowMo,
      'PATROL_WEB_CHROMIUM_SANDBOX': chromiumSandbox,
      'PATROL_WEB_DOWNLOADS_PATH': downloadsPath,
      'PATROL_WEB_IGNORE_DEFAULT_ARGS': ignoreDefaultArgs,
      'PATROL_WEB_PROXY': proxy,
      'PATROL_WEB_BROWSER_TIMEOUT': browserTimeout,
      'PATROL_WEB_TRACES_DIR': tracesDir,
      'PATROL_WEB_BYPASS_CSP': bypassCsp,
      'PATROL_WEB_STORAGE_PARTITIONING': storagePartitioning,
      'PATROL_WEB_IGNORE_HTTPS_ERRORS': ignoreHttpsErrors,
      'PATROL_WEB_OFFLINE': offline,
      'PATROL_WEB_HTTP_CREDENTIALS': httpCredentials,
      'PATROL_WEB_EXTRA_HTTP_HEADERS': extraHttpHeaders,
      'PATROL_WEB_SCREENSHOT': screenshot,
      'PATROL_WEB_TRACE': trace,
      'PATROL_WEB_STORAGE_STATE': storageState,
      'PATROL_WEB_ACCEPT_DOWNLOADS': acceptDownloads,
      'PATROL_WEB_INIT_TIMEOUT': initTimeout,
      'PATROL_WEB_GREP': grep,
      'PATROL_WEB_GREP_INVERT': grepInvert,
      // Always emitted: the web runner's error gate reads an explicit
      // "true"/"false" rather than treating absence as off.
      'PATROL_WEB_ERROR_DETECTION': errorDetection,
      'PATROL_WEB_ERROR_ALLOW': errorAllow,
      'PATROL_WEB_ERROR_EXPECT': errorExpect,
      // Always emitted, same reasoning as PATROL_WEB_ERROR_DETECTION above.
      'PATROL_WEB_REDACT_ARTIFACTS': redactArtifacts,
      'PATROL_WEB_REDACT_SELECTORS': redactSelectors,
      'PATROL_WEB_REDACT_COLOR': redactColor,
      'PATROL_WEB_AUTO_SEMANTICS': autoSemantics,
      'PATROL_WEB_AUTH_FLOW': authFlow,
      // Emitted as given; the web backend re-resolves these two paths
      // relative to the current working directory before spawning Playwright.
      'PATROL_WEB_AUTH_STATE_FILE': authStateFile,
      'PATROL_WEB_AUTH_FLOW_MODULE': authFlowModule,
      // Emitted as given; the web backend re-resolves this path relative to
      // the current working directory before spawning Playwright, same as
      // the two auth paths above. webBaseUrl itself is intentionally NOT
      // emitted here — it is passed as BASE_URL by the caller instead.
      'PATROL_WEB_SMOKE_FLOW_MODULE': webSmokeFlowModule,
    };

    return {
      for (final entry in values.entries)
        if (entry.value != null) entry.key: entry.value.toString(),
    };
  }

  /// Translates these options into a proper flutter build invocation.
  List<String> toFlutterBuildInvocation() {
    final cmd = [
      flutter.command.executable,
      ...flutter.command.arguments,
      'build',
      'web',
      '--target=${flutter.target}',
      '--${flutter.buildMode.name}',
      // Note: --flavor is not supported for web, so we don't include it
      ...flutter.dartDefines.entries.map(
        (e) => '--dart-define=${e.key}=${e.value}',
      ),
      ...flutter.dartDefineFromFilePaths.map(
        (e) => '--dart-define-from-file=$e',
      ),
    ];

    return cmd;
  }
}
