// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:file/local.dart';
import 'package:glob/glob.dart';
import 'package:meta/meta.dart';
import 'package:patrol_cli_plus/src/analytics/analytics.dart';
import 'package:patrol_cli_plus/src/android/android_test_backend.dart';
import 'package:patrol_cli_plus/src/base/extensions/core.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/commands/uninstall_after_run.dart';
import 'package:patrol_cli_plus/src/compatibility_checker/compatibility_checker.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_mode.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_tool.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/crossplatform/video_recording_config.dart';
import 'package:patrol_cli_plus/src/dart_defines_reader.dart';
import 'package:patrol_cli_plus/src/desktop/desktop_test_backend.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/macos/macos_test_backend.dart';
import 'package:patrol_cli_plus/src/pubspec_reader.dart';
import 'package:patrol_cli_plus/src/runner/patrol_command.dart';
import 'package:patrol_cli_plus/src/runner/patrol_command_runner.dart'
    show findRootDirectory;
import 'package:patrol_cli_plus/src/test_bundler.dart';
import 'package:patrol_cli_plus/src/test_finder.dart';
import 'package:patrol_cli_plus/src/test_results_json.dart';
import 'package:patrol_cli_plus/src/web/web_test_backend.dart';

class TestCommand extends PatrolCommand {
  TestCommand({
    required DeviceFinder deviceFinder,
    required TestFinderFactory testFinderFactory,
    required TestBundler testBundler,
    required DartDefinesReader dartDefinesReader,
    required CompatibilityChecker compatibilityChecker,
    required PubspecReader pubspecReader,
    required AndroidTestBackend androidTestBackend,
    required IOSTestBackend iosTestBackend,
    required MacOSTestBackend macOSTestBackend,
    required WebTestBackend webTestBackend,
    required DesktopTestBackend desktopTestBackend,
    required CoverageTool coverageTool,
    required Analytics analytics,
    required Logger logger,
  }) : _deviceFinder = deviceFinder,
       _testBundler = testBundler,
       _testFinderFactory = testFinderFactory,
       _dartDefinesReader = dartDefinesReader,
       _compatibilityChecker = compatibilityChecker,
       _pubspecReader = pubspecReader,
       _androidTestBackend = androidTestBackend,
       _iosTestBackend = iosTestBackend,
       _macosTestBackend = macOSTestBackend,
       _webTestBackend = webTestBackend,
       _desktopTestBackend = desktopTestBackend,
       _coverageTool = coverageTool,
       _analytics = analytics,
       _logger = logger {
    usesTargetOption();
    usesDeviceOption();
    usesBuildModeOption();
    usesFlavorOption();
    usesDartDefineOption();
    usesDartDefineFromFileOption();
    usesLabelOption();
    usesPortOptions();
    usesTagsOption();
    usesExcludeTagsOption();
    useCoverageOptions();
    usesShowFlutterLogs();
    usesHideTestSteps();
    usesClearTestSteps();
    usesCheckCompatibilityOption();
    usesBuildNameOption();
    usesBuildNumberOption();

    usesUninstallOption();

    usesAppNameOption();
    usesAndroidOptions();
    usesIOSOptions();
    usesVideoRecordingOptions();
    usesEmitTestManifestOption();
    argParser.addOption(
      'results-json',
      help:
          'Write the outcome of the run to this file as JSON (schema '
          'patrol.test_results/1): each test, whether it passed, failed or '
          'was skipped, and the totals. Written whether the tests passed or '
          'not. Not supported on macOS, whose .xcresult bundle holds this.',
      valueHelp: 'path',
    );

    usesWeb();
  }

  final DeviceFinder _deviceFinder;
  final TestFinderFactory _testFinderFactory;
  final TestBundler _testBundler;
  final DartDefinesReader _dartDefinesReader;
  final CompatibilityChecker _compatibilityChecker;
  final PubspecReader _pubspecReader;
  final AndroidTestBackend _androidTestBackend;
  final IOSTestBackend _iosTestBackend;
  final MacOSTestBackend _macosTestBackend;
  final WebTestBackend _webTestBackend;
  final DesktopTestBackend _desktopTestBackend;
  final CoverageTool _coverageTool;

  final Analytics _analytics;
  final Logger _logger;

  @override
  String get name => 'test';

  @override
  String get description => 'Run integration tests.';

  @override
  Future<int> run() async {
    unawaited(
      _analytics.sendCommand(
        () => FlutterVersion.fromCLI(flutterCommand),
        name,
      ),
    );

    final config = _pubspecReader.read();
    final testDirectory = config.testDirectory;
    final testFileSuffix = config.testFileSuffix;

    // F-URL — deployed-URL smoke mode. Read this before any test-directory
    // access: --web-base-url drives an already-deployed site directly, with
    // no local Dart test suite to discover or bundle. A project adopting
    // this flag may not even HAVE a patrol_test/integration_test directory
    // (its tests may live elsewhere, or there may be none at all) — nothing
    // below this should require one to exist.
    final webBaseUrl = stringArg('web-base-url');

    final testFinder = _testFinderFactory.create(testDirectory);
    final excludes = stringsArg('exclude').toSet();

    final target = stringsArg('target');
    final targets = webBaseUrl != null
        ? const <String>[]
        : target.isNotEmpty
        ? testFinder.findTests(target, testFileSuffix, excludes)
        : testFinder.findAllTests(
            excludes: excludes,
            testFileSuffix: testFileSuffix,
          );

    _logger.detail('Received ${targets.length} test target(s)');
    for (final t in targets) {
      _logger.detail('Received test target: $t');
    }

    final tags = stringArg('tags');
    final excludeTags = stringArg('exclude-tags');
    if (tags != null) {
      _logger.detail('Received tag(s): $tags');
    }
    if (excludeTags != null) {
      _logger.detail('Received exclude tag(s): $excludeTags');
    }

    final androidFlavor = stringArg('flavor') ?? config.android.flavor;
    final iosFlavor = stringArg('flavor') ?? config.ios.flavor;
    final macosFlavor = stringArg('flavor') ?? config.macos.flavor;
    if (androidFlavor != null) {
      _logger.detail('Received Android flavor: $androidFlavor');
    }
    if (iosFlavor != null) {
      _logger.detail('Received iOS flavor: $iosFlavor');
    }
    if (macosFlavor != null) {
      _logger.detail('Received macOS flavor: $macosFlavor');
    }

    final buildName = stringArg('build-name');
    if (buildName != null) {
      _logger.detail('Received build name: $buildName');
    }

    final buildNumber = stringArg('build-number');
    if (buildNumber != null) {
      _logger.detail('Received build number: $buildNumber');
    }

    final wantDevices = stringsArg('device');
    final bundledDevice = switch (wantDevices) {
      [final name] => Device.bundledForTest(name),
      _ => null,
    };

    final devices = bundledDevice != null
        ? [bundledDevice]
        : await _deviceFinder.find(wantDevices, flutterCommand: flutterCommand);

    _logger.detail('Received ${devices.length} device(s) to run on');
    for (final device in devices) {
      _logger.detail('Received device: ${device.name} (${device.id})');
    }

    if (devices.length > 1) {
      // TODO: Throw an error when running on more than 1 device
      _logger.warn('''
Running on multiple devices is deprecated and will be removed in the future.
See https://github.com/leancodepl/patrol/issues/1316 to learn more.
''');
    }

    final device = devices.single;
    final isWeb = device.targetPlatform == TargetPlatform.web;

    final emitTestManifest =
        optionalBoolArg('emit-test-manifest') ?? config.emitTestManifest;

    var resultsJsonPath = stringArg('results-json');
    if (resultsJsonPath != null &&
        device.targetPlatform == TargetPlatform.macOS) {
      _logger.err(
        '--results-json is not supported on macOS yet. The .xcresult bundle '
        'in build/ holds each test and its outcome.',
      );
      return 1;
    }

    if (resultsJsonPath != null) {
      const fs = LocalFileSystem();
      resultsJsonPath = prepareResultsJsonPath(
        fs,
        resultsJsonPath,
        rootDirectory: findRootDirectory(fs) ?? fs.currentDirectory,
      );
    }

    // Validate that flavors are not used with web platform
    if (isWeb && stringArg('flavor') != null) {
      _logger.err(
        'Flavors are not supported for web platform. Please remove the --flavor flag.',
      );
      return 1;
    }

    // F-URL — deployed-URL smoke mode only makes sense for the web platform
    // (there is no local app to skip building/serving on any other device).
    if (webBaseUrl != null && !isWeb) {
      _logger.err(
        '--web-base-url is only supported when targeting the web platform.',
      );
      return 1;
    }

    final entrypoint = _testBundler.getBundledTestFile(
      testDirectory,
      web: isWeb,
    );
    // No local Dart test suite to bundle in deployed-URL smoke mode (see the
    // webBaseUrl guard on `targets` above — createTestBundle throws on an
    // empty testFilePaths list, which `targets` always is here).
    if (webBaseUrl == null && boolArg('generate-bundle')) {
      _testBundler.createTestBundle(
        testDirectory,
        targets,
        tags,
        excludeTags,
        web: isWeb,
      );
    }

    if (boolArg('check-compatibility')) {
      await _compatibilityChecker.checkVersionsCompatibility(
        flutterCommand: flutterCommand,
        targetPlatform: device.targetPlatform,
      );
    }

    final packageName = stringArg('package-name') ?? config.android.packageName;
    final bundleId = stringArg('bundle-id') ?? config.ios.bundleId;
    final macosBundleId = stringArg('bundle-id') ?? config.macos.bundleId;
    final appName = stringArg('app-name');
    final androidAppName = appName ?? config.android.appName;
    final iosAppName = appName ?? config.ios.appName;
    final macosAppName = appName ?? config.macos.appName;

    final displayLabel = boolArg('label');
    final uninstall = boolArg('uninstall');
    final noTreeShakeIcons = boolArg('no-tree-shake-icons');
    final coverageEnabled = boolArg('coverage');

    final coverageMode = switch ((coverageEnabled, isWeb)) {
      (false, _) => CoverageMode.none,
      (true, false) => CoverageMode.vm,
      (true, true) => CoverageMode.web,
    };

    if (coverageMode != CoverageMode.none && buildMode.name != 'debug') {
      _logger.err(
        'Coverage requires a debug build. '
        'Please remove the --${buildMode.name} flag.',
      );
      return 1;
    }

    // Coverage needs the dart2js/DDC source maps from a LOCAL build, and
    // --web-base-url intentionally skips building one.
    if (webBaseUrl != null && coverageMode != CoverageMode.none) {
      _logger.err(
        '--coverage is not supported together with --web-base-url. '
        'Please remove one of the two flags.',
      );
      return 1;
    }

    final coverageWorkspace = boolArg('coverage-workspace');
    final ignoreGlobs = stringsArg('coverage-ignore').map(Glob.new).toSet();
    final coveragePackagesRegExps = stringsArg('coverage-package');
    final coveragePackages = switch ((
      coveragePackagesRegExps.length,
      coverageWorkspace,
    )) {
      // No --coverage-package and no --coverage-workspace: fall back to
      // the current package only.
      (0, false) => {RegExp(config.flutterPackageName)},
      // --coverage-workspace alone: rely entirely on workspace members.
      (0, true) => const <RegExp>{},
      _ => coveragePackagesRegExps.map(RegExp.new).toSet(),
    };

    final customDartDefines = {
      ..._dartDefinesReader.fromCli(args: stringsArg('dart-define')),
    };
    final internalDartDefines = {
      'PATROL_APP_PACKAGE_NAME': packageName,
      'PATROL_APP_BUNDLE_ID': bundleId,
      'PATROL_MACOS_APP_BUNDLE_ID': macosBundleId,
      'PATROL_ANDROID_APP_NAME': androidAppName,
      'PATROL_IOS_APP_NAME': iosAppName,
      'PATROL_MACOS_APP_NAME': macosAppName,
      'INTEGRATION_TEST_SHOULD_REPORT_RESULTS_TO_NATIVE': 'false',
      'PATROL_TEST_LABEL_ENABLED': displayLabel.toString(),
      'PATROL_TEST_DIRECTORY': config.testDirectory,
      'PATROL_SCREENSHOT_ON_FAILURE': config.screenshotOnFailure.toString(),
      if (device.targetPlatform != TargetPlatform.web) ...{
        'PATROL_TEST_SERVER_PORT': super.testServerPort.toString(),
        'PATROL_APP_SERVER_PORT': super.appServerPort.toString(),
      },
      // Web uses V8 coverage from Playwright — skip COVERAGE_ENABLED.
      if (!isWeb)
        'COVERAGE_ENABLED': (coverageMode == CoverageMode.vm).toString(),
    }.withNullsRemoved();

    final dartDefines = {...customDartDefines, ...internalDartDefines};

    _logger.detail(
      'Received ${dartDefines.length} --dart-define(s) '
      '(${customDartDefines.length} custom, ${internalDartDefines.length} internal)',
    );
    for (final dartDefine in customDartDefines.entries) {
      _logger.detail('Received custom --dart-define: ${dartDefine.key}');
    }
    for (final dartDefine in internalDartDefines.entries) {
      _logger.detail(
        'Received internal --dart-define: ${dartDefine.key}=${dartDefine.value}',
      );
    }

    // SECURITY: the implicit .patrol.env file is forwarded by PATH, same as
    // an explicit --dart-define-from-file -- never read+merged into
    // customDartDefines above, which would put its values on argv for
    // every non-Android platform (and, before the AndroidAppOptions fix
    // below, on Gradle's argv too). .patrol.env uses the exact same
    // key=value/quoting/#-comment grammar Flutter's own
    // --dart-define-from-file already accepts for a non-JSON file, so
    // handing Flutter this path directly parses identically to decoding it
    // here (see DartDefinesReader.patrolEnvFilePathIfExists's doc comment).
    final dartDefineFromFilePaths = [
      ...stringsArg('dart-define-from-file'),
      ?_dartDefinesReader.patrolEnvFilePathIfExists(),
    ];

    final flavor = switch (device.targetPlatform) {
      TargetPlatform.android => androidFlavor,
      TargetPlatform.iOS => iosFlavor,
      TargetPlatform.macOS => macosFlavor,
      _ => null,
    };

    final flutterOpts = FlutterAppOptions(
      command: flutterCommand,
      target: entrypoint.path,
      flavor: flavor,
      buildMode: buildMode,
      // SECURITY: never the values read from either --dart-define-from-file
      // or the implicit .patrol.env (dartDefines, built above, carries ONLY
      // the CLI --dart-define args and patrol's own internal, non-secret
      // defines — it is never merged with either file's contents). Flutter
      // receives both via dartDefineFromFilePaths below, which it reads
      // from the file itself; the whole point of using a file over
      // --dart-define is to keep the value off this process's own command
      // line, which any local process can read (ps / Task Manager). A
      // previous revision merged the file's values into this map and
      // expanded EVERY entry into --dart-define=K=V on argv, defeating
      // that entirely.
      dartDefines: dartDefines,
      dartDefineFromFilePaths: dartDefineFromFilePaths,
      buildName: buildName,
      buildNumber: buildNumber,
      noTreeShakeIcons: noTreeShakeIcons,
    );

    final androidOpts = AndroidAppOptions(
      flutter: flutterOpts,
      packageName: packageName,
      appServerPort: super.appServerPort,
      testServerPort: super.testServerPort,
      uninstall: uninstall,
      emitTestManifest: emitTestManifest,
      // Gradle has no `--dart-define-from-file` equivalent (its only define
      // channel is the `dart-defines` project property), so the file's
      // values must still reach it -- via AndroidAppOptions's own
      // environment-based delivery (toGradleDartDefinesEnvironment), never
      // by merging them into flutterOpts.dartDefines/argv the way the
      // removed mergeDartDefines() used to.
      extraDartDefinesFromFile: _dartDefinesReader
          .extractDartDefineConfigJsonMap(dartDefineFromFilePaths)
          .map((key, value) => MapEntry(key, value.toString())),
    );

    final iosOpts = IOSAppOptions(
      flutter: flutterOpts,
      bundleId: bundleId,
      scheme: buildMode.createScheme(iosFlavor),
      configuration: buildMode.createConfiguration(iosFlavor),
      simulator: !device.real,
      osVersion: stringArg('ios') ?? 'latest',
      appServerPort: super.appServerPort,
      testServerPort: super.testServerPort,
      fullIsolation: boolArg('full-isolation'),
      clearIOSPermissions: boolArg('clear-permissions'),
      screenshotOnFailure: config.screenshotOnFailure,
      emitTestManifest: emitTestManifest,
    );

    final macosOpts = MacOSAppOptions(
      flutter: flutterOpts,
      scheme: buildMode.createScheme(macosFlavor),
      configuration: buildMode.createConfiguration(macosFlavor),
      appServerPort: super.appServerPort,
      testServerPort: super.testServerPort,
    );

    final desktopOpts = DesktopAppOptions(
      flutter: flutterOpts,
      platform: device.targetPlatform,
      appServerPort: super.appServerPort,
    );

    final webOpts = WebAppOptions(
      flutter: flutterOpts,
      resultsDir: stringArg('web-results-dir'),
      reportDir: stringArg('web-report-dir'),
      retries: intArg('web-retries'),
      video: stringArg('web-video'),
      trace: stringArg('web-trace'),
      timeout: intArg('web-timeout'),
      workers: intArg('web-workers'),
      reporter: stringArg('web-reporter'),
      locale: stringArg('web-locale'),
      timezone: stringArg('web-timezone'),
      colorScheme: stringArg('web-color-scheme'),
      geolocation: stringArg('web-geolocation'),
      permissions: stringArg('web-permissions'),
      userAgent: stringArg('web-user-agent'),
      viewport: stringArg('web-viewport'),
      globalTimeout: intArg('web-global-timeout'),
      shard: stringArg('web-shard'),
      headless: optionalBoolArg('web-headless'),
      webPort: intArg('web-port'),
      webHostname: stringArg('web-hostname'),
      webTlsCertPath: stringArg('web-tls-cert-path'),
      webTlsCertKeyPath: stringArg('web-tls-cert-key-path'),
      serverTimeout: intArg('web-server-timeout'),
      initTimeout: intArg('web-init-timeout'),
      browserArgs: stringArg('web-browser-args'),
      channel: stringArg('web-channel'),
      executablePath: stringArg('web-executable-path'),
      slowMo: intArg('web-slow-mo'),
      chromiumSandbox: optionalBoolArg('web-chromium-sandbox'),
      downloadsPath: stringArg('web-downloads-path'),
      ignoreDefaultArgs: stringArg('web-ignore-default-args'),
      proxy: stringArg('web-proxy'),
      browserTimeout: intArg('web-browser-timeout'),
      tracesDir: stringArg('web-traces-dir'),
      bypassCsp: optionalBoolArg('web-bypass-csp'),
      storagePartitioning: optionalBoolArg('web-storage-partitioning'),
      ignoreHttpsErrors: optionalBoolArg('web-ignore-https-errors'),
      offline: optionalBoolArg('web-offline'),
      httpCredentials: stringArg('web-http-credentials'),
      extraHttpHeaders: stringArg('web-extra-http-headers'),
      screenshot: stringArg('web-screenshot'),
      storageState: stringArg('web-storage-state'),
      acceptDownloads: optionalBoolArg('web-accept-downloads'),
      // Reuse the shared --tags / --exclude-tags flags for web. On native
      // platforms these reach the Dart test runner; on web there is no Dart
      // runner, so they are forwarded to the Playwright harness as
      // PATROL_WEB_GREP / PATROL_WEB_GREP_INVERT and applied to the discovered
      // test list by tag (see web_test_backend + web_runner/tests/filterByTags).
      grep: tags,
      grepInvert: excludeTags,
      // F-B web error gate. --web-error-detection is off by default; when on,
      // an un-allowlisted browser-level error fails the test (see errorGate.ts
      // in web_runner + web_test_backend PATROL_WEB_ERROR_* env forwarding).
      errorDetection: boolArg('web-error-detection'),
      errorAllow: stringArg('web-error-allow'),
      errorExpect: stringArg('web-error-expect'),
      redactArtifacts: boolArg('web-redact-artifacts'),
      redactSelectors: mergeRedactSelectorArgs(
        stringsArg('web-redact-selector'),
      ),
      redactColor: stringArg('web-redact-color'),
      // Auto-enables CanvasKit semantics on every page before its test body
      // runs (see canvasKitSemantics.ts in web_runner). On by default; set
      // to false via --no-web-auto-semantics.
      autoSemantics: boolArg('web-auto-semantics'),
      // F-A cross-origin auth prelude. Null (the default) means no prelude
      // runs (see authFlows/oidc.ts in web_runner + web_test_backend
      // PATROL_WEB_AUTH_FLOW env forwarding).
      authFlow: stringArg('web-auth-flow'),
      // F-A speed follow-up: session-cache reuse across tests in the same
      // run (see authFlows/sessionCache.ts in web_runner + web_test_backend
      // PATROL_WEB_AUTH_STATE_FILE env forwarding).
      authStateFile: stringArg('web-auth-state-file'),
      // F-A registration escape hatch. Null (the default) means unused (see
      // authFlows/module.ts in web_runner + web_test_backend
      // PATROL_WEB_AUTH_FLOW_MODULE env forwarding). Mutually exclusive with
      // authFlow — enforced at web_runner setup time, not here.
      authFlowModule: stringArg('web-auth-flow-module'),
      // F-URL deployed-URL smoke mode. Null (the default) means the normal
      // local build-and-serve flow runs (see web_test_backend.dart's
      // playwrightSpecFileFor + execute()).
      webBaseUrl: webBaseUrl,
      webSmokeFlowModule: stringArg('web-smoke-flow-module'),
    );

    // SECURITY: redaction only covers captured PIXELS (screenshot/video);
    // Playwright's trace records action arguments and DOM snapshots
    // verbatim, so a password typed during --web-auth-flow(-module) --
    // or during a --web-smoke-flow-module run against a real, often
    // signed-in deployed URL -- can still land in a --web-trace in
    // plaintext even though the same screenshot/video is correctly masked.
    // Warn loudly rather than silently ship an artifact that
    // claims-by-omission to be safe -- narrowing the --web-redact-artifacts
    // help text alone is easy to miss.
    if (shouldWarnTraceAuthFlowCombo(
      trace: webOpts.trace,
      authFlow: webOpts.authFlow,
      authFlowModule: webOpts.authFlowModule,
      smokeFlowModule: webOpts.webSmokeFlowModule,
      environment: io.Platform.environment,
    )) {
      _logger.warn(
        '--web-trace is combined with --web-auth-flow(-module) or '
        '--web-smoke-flow-module: the resulting trace will contain any '
        'password typed during that flow in PLAINTEXT (Playwright records '
        'action arguments and DOM snapshots verbatim -- '
        '--web-redact-artifacts only masks pixels in screenshots/video). '
        'Handle this trace file accordingly.',
      );
    }
    if (shouldWarnCustomFlowFillSteps(
      authFlowModule: webOpts.authFlowModule,
      smokeFlowModule: webOpts.webSmokeFlowModule,
      environment: io.Platform.environment,
    )) {
      _logger.warn(
        'A custom --web-auth-flow-module or --web-smoke-flow-module that types '
        "a secret with Playwright's locator.fill() puts it in the html "
        'report in plain text: every fill is a step titled Fill "<value>". '
        'Set secret values from inside the page instead (see fillSecret in '
        'web_runner/tests/authFlows/fillSecret.ts).',
      );
    }

    // No need to build web app for testing. It's done in the execute method.
    if (device.targetPlatform != TargetPlatform.web) {
      await _build(
        androidOpts,
        iosOpts,
        macosOpts,
        desktopOpts,
        webOpts,
        device,
      );
    }

    await preExecute(androidOpts, iosOpts, macosOpts, device, uninstall);

    // Which tests ran says whose coverage has to be there.
    var coverageResultsPath = resultsJsonPath;
    if (coverageMode == CoverageMode.vm &&
        coverageResultsPath == null &&
        device.targetPlatform != TargetPlatform.macOS) {
      coverageResultsPath = io.Directory.systemTemp
          .createTempSync('patrol_results')
          .uri
          .resolve('results.json')
          .toFilePath();
    }

    // Web uses V8 JS coverage collected inside the Playwright runner (see
    // web_test_backend), so the Dart-side CoverageTool only runs for VM
    // platforms.
    Future<List<String>?>? coverageFuture;
    if (coverageMode == CoverageMode.vm) {
      final vmStream = switch (device.targetPlatform) {
        TargetPlatform.linux ||
        TargetPlatform.windows => _desktopTestBackend.vmConnectionStream,
        TargetPlatform.iOS => _iosTestBackend.vmConnectionStream,
        TargetPlatform.macOS => _macosTestBackend.vmConnectionStream,
        TargetPlatform.android => _androidTestBackend.vmConnectionStream,
        TargetPlatform.web => null,
      };

      coverageFuture = () async {
        try {
          return await _coverageTool.run(
            device: device,
            platform: device.targetPlatform,
            logger: _logger,
            ignoreGlobs: ignoreGlobs,
            flutterCommand: flutterCommand,
            includeWorkspacePackages: coverageWorkspace,
            vmConnectionStream: vmStream,
            packagesRegExps: coveragePackages,
          );
        } on Object catch (err) {
          _logger.warn('Coverage collection failed: $err');
          return null;
        }
      }();
    }

    final allPassed = await execute(
      flutterOpts,
      androidOpts,
      iosOpts,
      macosOpts,
      desktopOpts,
      webOpts,
      uninstall: uninstall,
      device: device,
      coverageEnabled: coverageEnabled,
      showFlutterLogs: boolArg('show-flutter-logs'),
      hideTestSteps: boolArg('hide-test-steps'),
      clearTestSteps: boolArg('clear-test-steps'),
      screenshotsOutputDir:
          stringArg('screenshots-output-dir') ?? '$testDirectory/screenshots',
      videoConfig: VideoRecordingConfig(
        enabled: boolArg('record-video'),
        outputDirectory:
            stringArg('video-output-dir') ?? '$testDirectory/videos',
        size: stringArg('video-size'),
        bitRate: int.tryParse(stringArg('video-bit-rate') ?? ''),
      ),
      webIsolation: stringArg('web-isolation') ?? 'context',
      resultsJsonPath: coverageResultsPath,
    );

    if (coverageFuture != null) {
      _logger.info('Waiting for coverage collection to finish...');
      final errors = _coverageErrors(
        await coverageFuture,
        coverageResultsPath,
        logger: _logger,
      );
      if (errors.isNotEmpty) {
        return reportCoverageErrors(
          errors,
          fs: const LocalFileSystem(),
          resultsJsonPath: resultsJsonPath,
          logger: _logger,
        );
      }
    }

    return allPassed ? 0 : 1;
  }

  /// Why the coverage of the run is incomplete. [collected] is what
  /// [CoverageTool.run] read, null when it failed as a whole.
  List<String> _coverageErrors(
    List<String>? collected,
    String? resultsPath, {
    required Logger logger,
  }) {
    if (collected == null) {
      return const ['The coverage report could not be made.'];
    }
    const fs = LocalFileSystem();
    // No file on macOS, where coverage isn't supported.
    if (resultsPath == null || !fs.file(resultsPath).existsSync()) {
      logger.warn("Could not check that every test's coverage was collected.");
      return const [];
    }
    return missingCoverage(
      jsonDecode(fs.file(resultsPath).readAsStringSync())
          as Map<String, dynamic>,
      collected,
    );
  }

  /// Uninstall the apps before running the tests.
  @visibleForTesting
  Future<void> preExecute(
    AndroidAppOptions androidOpts,
    IOSAppOptions iosOpts,
    MacOSAppOptions macosOpts,
    Device device,
    bool uninstall,
  ) async {
    if (!uninstall) {
      return;
    }
    _logger.detail('Will uninstall apps before running tests');

    Future<void> Function()? action;
    switch (device.targetPlatform) {
      case TargetPlatform.android:
        final packageName = androidOpts.packageName;
        if (packageName != null) {
          action = () => _androidTestBackend.uninstall(packageName, device);
        }
      case TargetPlatform.iOS:
        final bundleId = iosOpts.bundleId;
        if (bundleId != null) {
          action = () => _iosTestBackend.uninstall(
            appId: bundleId,
            flavor: iosOpts.flutter.flavor,
            device: device,
          );
        }
      case TargetPlatform.macOS:
      case TargetPlatform.web:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      // No uninstall needed for macOS, web, and desktop
    }

    await uninstallBeforeRun(action, logger: _logger);
  }

  Future<void> _build(
    AndroidAppOptions androidOpts,
    IOSAppOptions iosOpts,
    MacOSAppOptions macosOpts,
    DesktopAppOptions desktopOpts,
    WebAppOptions webOpts,
    Device device,
  ) async {
    final buildAction = switch (device.targetPlatform) {
      TargetPlatform.android => () => _androidTestBackend.build(androidOpts),
      TargetPlatform.macOS => () => _macosTestBackend.build(macosOpts),
      TargetPlatform.iOS => () => _iosTestBackend.build(iosOpts),
      TargetPlatform.web => () => _webTestBackend.build(webOpts),
      TargetPlatform.linux ||
      TargetPlatform.windows => () => _desktopTestBackend.build(desktopOpts),
    };

    try {
      await buildAction();
    } catch (err, st) {
      _logger
        ..err('$err')
        ..detail('$st')
        ..err(defaultFailureMessage);
      rethrow;
    }
  }

  /// Runs the tests on [device], then uninstalls the app when [uninstall] is
  /// set. Returns whether the tests passed.
  @visibleForTesting
  Future<bool> execute(
    FlutterAppOptions flutterOpts,
    AndroidAppOptions android,
    IOSAppOptions ios,
    MacOSAppOptions macos,
    DesktopAppOptions desktop,
    WebAppOptions web, {
    required bool uninstall,
    required Device device,
    required bool coverageEnabled,
    required bool showFlutterLogs,
    required bool hideTestSteps,
    required bool clearTestSteps,
    required String screenshotsOutputDir,
    required VideoRecordingConfig videoConfig,
    required String webIsolation,
    String? resultsJsonPath,
  }) async {
    Future<void> Function() action;
    Future<void> Function()? finalizer;

    switch (device.targetPlatform) {
      case TargetPlatform.android:
        action = () => _androidTestBackend.execute(
          android,
          device,
          showFlutterLogs: showFlutterLogs,
          hideTestSteps: hideTestSteps,
          flavor: flutterOpts.flavor,
          clearTestSteps: clearTestSteps,
          videoConfig: videoConfig,
          pullScreenshots: true,
          screenshotsOutputDir: screenshotsOutputDir,
          resultsJsonPath: resultsJsonPath,
        );
        final package = android.packageName;
        if (package != null && uninstall) {
          finalizer = () => _androidTestBackend.uninstall(package, device);
        }
      case TargetPlatform.macOS:
        action = () => _macosTestBackend.execute(macos, device);
      case TargetPlatform.iOS:
        action = () => _iosTestBackend.execute(
          ios,
          device,
          showFlutterLogs: showFlutterLogs,
          hideTestSteps: hideTestSteps,
          clearTestSteps: clearTestSteps,
          videoConfig: videoConfig,
          screenshotsOutputDir: screenshotsOutputDir,
          resultsJsonPath: resultsJsonPath,
        );
        final bundleId = ios.bundleId;
        if (bundleId != null && uninstall) {
          finalizer = () => _iosTestBackend.uninstall(
            appId: bundleId,
            flavor: ios.flutter.flavor,
            device: device,
          );
        }
      case TargetPlatform.web:
        action = () => _webTestBackend.execute(
          web,
          device,
          showFlutterLogs: showFlutterLogs,
          hideTestSteps: hideTestSteps,
          clearTestSteps: clearTestSteps,
          coverageEnabled: coverageEnabled,
          webIsolation: webIsolation,
          resultsJsonPath: resultsJsonPath,
        );
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        action = () => _desktopTestBackend.execute(
          desktop,
          device,
          showFlutterLogs: showFlutterLogs,
          hideTestSteps: hideTestSteps,
          clearTestSteps: clearTestSteps,
          resultsJsonPath: resultsJsonPath,
        );
    }

    return await runThenUninstall(
      action,
      uninstall: finalizer,
      logger: _logger,
      failureMessage: defaultFailureMessage,
    );
  }

  void useCoverageOptions() {
    argParser
      ..addFlag(
        'coverage',
        help:
            'Generate coverage. On the web, reports only covered/uncovered '
            'lines, without the per-line hit counts available on other '
            'platforms.',
      )
      ..addFlag(
        'coverage-workspace',
        help:
            'Include every package declared under the top-level `workspace:` '
            'key of the resolved pubspec.yaml in the coverage report. '
            'Has no effect outside a Pub workspace. Can be combined with '
            '--coverage-package.',
      )
      ..addMultiOption(
        'coverage-ignore',
        help: 'Exclude files from coverage using glob patterns.',
      )
      ..addMultiOption(
        'coverage-package',
        help:
            'A regular expression matching packages names '
            'to include in the coverage report (if coverage is enabled). '
            'If unset, matches the current package name.',
        valueHelp: 'package-name-regexp',
        splitCommas: false,
      )
      ..addOption(
        'web-isolation',
        help:
            'Browser isolation strategy for web tests.\n'
            '"context" creates a fresh BrowserContext per test (strongest '
            'isolation — separate cookies, storage, JS globals).\n'
            '"page" reuses a shared context with a new page per test '
            '(shared cookies/storage — useful for OAuth flows).',
        allowed: ['context', 'page'],
        defaultsTo: 'context',
      );
  }
}

/// Runs the tests with [action], then [uninstall], and returns whether the
/// tests passed.
///
/// A failed uninstall is logged as a warning; see [uninstallAfterRun].
@visibleForTesting
Future<bool> runThenUninstall(
  Future<void> Function() action, {
  required Future<void> Function()? uninstall,
  required Logger logger,
  required String failureMessage,
}) async {
  var allPassed = true;
  try {
    await action();
  } catch (err, st) {
    logger
      ..err('$err')
      ..detail('$st')
      ..err(failureMessage);
    allPassed = false;
  } finally {
    await uninstallAfterRun(uninstall, logger: logger);
  }
  return allPassed;
}

/// Whether a REAL `--web-trace` (i.e. not explicitly `off`, the default
/// meaning "no trace is produced at all") is combined with a mechanism that
/// types or otherwise handles a real secret on the page -- `--web-auth-flow`,
/// `--web-auth-flow-module`, or `--web-smoke-flow-module` -- the case where
/// `--web-redact-artifacts`'s pixel-only masking does not reach a secret
/// that Playwright's own trace still records verbatim. Extracted as a pure
/// function because [TestCommand] has no existing unit-test harness (it is
/// the one command with no `test/commands/test_command_test.dart`, and
/// building a full mocktail harness for it is out of scope for this one
/// warning condition).
///
/// `trace == 'off'` must NOT warn: `off` is one of `--web-trace`'s own
/// allowed values (`patrol_command.dart`'s `allowed: ['off', 'on',
/// 'only-on-failure', 'on-first-failure']`) and means no trace file is
/// produced at all, so there is nothing for a secret to leak into.
///
/// Each value is the flag, or else the `PATROL_WEB_*` variable already set in
/// [environment], which the web runner inherits when the flag is absent (see
/// [effectiveWebSetting]).
@visibleForTesting
bool shouldWarnTraceAuthFlowCombo({
  required String? trace,
  required String? authFlow,
  required String? authFlowModule,
  String? smokeFlowModule,
  Map<String, String> environment = const {},
}) {
  final effectiveTrace = effectiveWebSetting(
    trace,
    'PATROL_WEB_TRACE',
    environment,
  );
  return effectiveTrace != null &&
      effectiveTrace != 'off' &&
      (effectiveWebSetting(authFlow, 'PATROL_WEB_AUTH_FLOW', environment) !=
              null ||
          effectiveWebSetting(
                authFlowModule,
                'PATROL_WEB_AUTH_FLOW_MODULE',
                environment,
              ) !=
              null ||
          effectiveWebSetting(
                smokeFlowModule,
                'PATROL_WEB_SMOKE_FLOW_MODULE',
                environment,
              ) !=
              null);
}

/// The value the web runner ends up with for a setting it reads from
/// [envKey]: the [flag] when given, since the CLI then sets the variable;
/// otherwise the variable as already set in [environment], which the
/// Playwright process inherits. An empty variable counts as unset.
@visibleForTesting
String? effectiveWebSetting(
  String? flag,
  String envKey,
  Map<String, String> environment,
) {
  if (flag != null) {
    return flag;
  }
  final inherited = environment[envKey];
  return inherited == null || inherited.isEmpty ? null : inherited;
}

/// Combines every `--web-redact-selector` value into the single JSON array the
/// web runner reads from `PATROL_WEB_REDACT_SELECTORS`.
///
/// The flag is repeatable. When it was a single-value option, a second use
/// replaced the first without a warning, so `--web-redact-selector '["#iban"]'
/// --web-redact-selector '["#cvv"]'` masked only `#cvv`. Returns null when the
/// flag was not given. Throws a [FormatException] naming the bad value when one
/// is not a JSON array of strings, so a typo fails the run instead of leaving
/// a secret unmasked.
@visibleForTesting
String? mergeRedactSelectorArgs(List<String> values) {
  if (values.isEmpty) {
    return null;
  }
  final selectors = <String>[];
  for (final value in values) {
    final Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      throw FormatException(
        '--web-redact-selector must be a JSON array of CSS selectors, '
        'got: $value',
      );
    }
    if (decoded is! List || decoded.any((selector) => selector is! String)) {
      throw FormatException(
        '--web-redact-selector must be a JSON array of CSS selectors, '
        'got: $value',
      );
    }
    selectors.addAll(decoded.cast<String>());
  }
  return jsonEncode(selectors);
}

/// Whether `patrol test` should warn that a custom auth or smoke flow module
/// may leak secrets into the html report through `locator.fill()` step
/// titles. The built-in `--web-auth-flow` prelude fills its password without
/// one, so it does not trigger the warning.
@visibleForTesting
bool shouldWarnCustomFlowFillSteps({
  required String? authFlowModule,
  required String? smokeFlowModule,
  Map<String, String> environment = const {},
}) =>
    effectiveWebSetting(
          authFlowModule,
          'PATROL_WEB_AUTH_FLOW_MODULE',
          environment,
        ) !=
        null ||
    effectiveWebSetting(
          smokeFlowModule,
          'PATROL_WEB_SMOKE_FLOW_MODULE',
          environment,
        ) !=
        null;
