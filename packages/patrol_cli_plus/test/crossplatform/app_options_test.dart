// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:convert' show base64Decode, utf8;

import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:test/test.dart';

import '../src/fixtures.dart';

void main() {
  const flutterCommand = FlutterCommand('flutter');

  group('FlutterAppOptions.toFlutterTestDiscoveryInvocation', () {
    const flutterOptions = FlutterAppOptions(
      command: flutterCommand,
      target: 'patrol_test/test_bundle.dart',
      buildMode: BuildMode.debug,
      flavor: null,
      buildName: null,
      buildNumber: null,
      dartDefines: {'TARGET_ENV': 'staging'},
      dartDefineFromFilePaths: [],
    );

    test('runs only the explorer test and forwards the dart-defines', () {
      final invocation = flutterOptions.toFlutterTestDiscoveryInvocation(
        manifestOutputPath: '/tmp/manifest.json',
        targetPlatform: TargetPlatform.iOS,
      );

      expect(
        invocation,
        equals([
          'flutter',
          'test',
          'patrol_test/test_bundle.dart',
          '--suppress-analytics',
          // Restricting the run to the explorer keeps the user's setUp/tearDown
          // (however they were registered) from executing during discovery.
          '--plain-name',
          'patrol_test_explorer',
          '--dart-define',
          'PATROL_TEST_DISCOVERY=true',
          '--dart-define',
          'PATROL_MANIFEST_OUTPUT=/tmp/manifest.json',
          // The run happens on the host, so the bundle is told which platform
          // it's discovering for (this backs `patrolTargetPlatform`).
          '--dart-define',
          'PATROL_TEST_DISCOVERY_PLATFORM=ios',
          '--dart-define',
          'TARGET_ENV=staging',
        ]),
      );
    });

    test('reports the platform each backend builds for', () {
      String platformDefine(TargetPlatform targetPlatform) {
        final invocation = flutterOptions.toFlutterTestDiscoveryInvocation(
          manifestOutputPath: '/tmp/manifest.json',
          targetPlatform: targetPlatform,
        );
        return invocation.firstWhere(
          (arg) => arg.startsWith('PATROL_TEST_DISCOVERY_PLATFORM='),
        );
      }

      expect(
        platformDefine(TargetPlatform.android),
        'PATROL_TEST_DISCOVERY_PLATFORM=android',
      );
      expect(
        platformDefine(TargetPlatform.macOS),
        'PATROL_TEST_DISCOVERY_PLATFORM=macos',
      );
    });
  });

  group('AndroidAppOptions', () {
    late AndroidAppOptions options;

    group('correctly encodes default invocation', () {
      test('on Windows', () {
        const flutterOptions = FlutterAppOptions(
          command: flutterCommand,
          target: r'C:\Users\john\app\patrol_test\app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: ['somePath.json', 'someOtherPath.json'],
        );
        options = const AndroidAppOptions(
          flutter: flutterOptions,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: false,
        );

        final invocation = options.toGradleAssembleTestInvocation(
          isWindows: true,
        );
        expect(
          invocation,
          equals([
            r'.\gradlew.bat',
            ':app:assembleDebugAndroidTest',
            r'-Ptarget=C:\Users\john\app\patrol_test\app_test.dart',
            '-Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true',
            '-Papp-server-port=1',
            '-Ptest-server-port=2',
            '-Ppatrol-enabled=true',
          ]),
        );
      });

      test('on macOS', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: '/Users/john/app/patrol_test/app_test.dart',
          buildMode: BuildMode.release,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: ['somePath.json', 'someOtherPath.json'],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: false,
        );

        final invocation = options.toGradleAssembleTestInvocation(
          isWindows: false,
        );
        expect(
          invocation,
          equals([
            './gradlew',
            ':app:assembleReleaseAndroidTest',
            '-Ptarget=/Users/john/app/patrol_test/app_test.dart',
            '-Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true',
            '-Papp-server-port=1',
            '-Ptest-server-port=2',
            '-Ppatrol-enabled=true',
          ]),
        );
      });
    });

    test('appends the androidTestUtil export when requested', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: '/app/patrol_test/app_test.dart',
        buildMode: BuildMode.debug,
        flavor: null,
        buildName: null,
        buildNumber: null,
        dartDefines: {},
        dartDefineFromFilePaths: [],
      );
      options = const AndroidAppOptions(
        flutter: flutterOpts,
        appServerPort: 1,
        testServerPort: 2,
        uninstall: true,
      );

      final invocation = options.toGradleAssembleTestInvocation(
        isWindows: false,
        testUtilExport: (
          initScript: '/app/build/patrol/export.gradle',
          outputDir: '/app/build/patrol/android_test_util',
        ),
      );
      expect(
        invocation,
        equals([
          './gradlew',
          ':app:assembleDebugAndroidTest',
          '-Ptarget=/app/patrol_test/app_test.dart',
          '-Papp-server-port=1',
          '-Ptest-server-port=2',
          '-Ppatrol-enabled=true',
          ':app:patrolExportAndroidTestUtil',
          '--init-script',
          '/app/build/patrol/export.gradle',
          '-Ppatrol-test-util-dir=/app/build/patrol/android_test_util',
        ]),
      );
    });

    group('correctly encodes customized invocation', () {
      const dartDefines = {
        'EMAIL': 'user@example.com',
        'PASSWORD': 'ny4ncat',
        'foo': 'bar',
      };

      test('on Windows', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: r'C:\Users\john\app\patrol_test\app_test.dart',
          buildMode: BuildMode.release,
          flavor: 'dev',
          buildName: null,
          buildNumber: null,
          dartDefines: dartDefines,
          dartDefineFromFilePaths: [],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: true,
        );

        final invocation = options.toGradleAssembleTestInvocation(
          isWindows: true,
        );
        expect(
          invocation,
          equals([
            r'.\gradlew.bat',
            ':app:assembleDevReleaseAndroidTest',
            r'-Ptarget=C:\Users\john\app\patrol_test\app_test.dart',
            '-Papp-server-port=1',
            '-Ptest-server-port=2',
            '-Ppatrol-enabled=true',
          ]),
        );
        // SECURITY: dart-defines must never appear on this process's own
        // argv (readable via `ps`/Task Manager) -- see
        // toGradleDartDefinesEnvironment's doc comment. The value still
        // reaches Gradle, via the environment the caller must merge in.
        expect(
          invocation.any((arg) => arg.startsWith('-Pdart-defines=')),
          isFalse,
        );
        expect(
          options.toGradleDartDefinesEnvironment(),
          equals({
            dartDefinesGradleEnvVar:
                'RU1BSUw9dXNlckBleGFtcGxlLmNvbQ==,UEFTU1dPUkQ9bnk0bmNhdA==,Zm9vPWJhcg==',
          }),
        );
      });

      test('on macOS', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: '/Users/john/app/patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: 'dev',
          buildName: null,
          buildNumber: null,
          dartDefines: dartDefines,
          dartDefineFromFilePaths: [],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: true,
        );

        final invocation = options.toGradleAssembleTestInvocation(
          isWindows: false,
        );
        expect(
          invocation,
          equals([
            './gradlew',
            ':app:assembleDevDebugAndroidTest',
            '-Ptarget=/Users/john/app/patrol_test/app_test.dart',
            '-Papp-server-port=1',
            '-Ptest-server-port=2',
            '-Ppatrol-enabled=true',
          ]),
        );
        expect(
          invocation.any((arg) => arg.startsWith('-Pdart-defines=')),
          isFalse,
        );
        expect(
          options.toGradleDartDefinesEnvironment(),
          equals({
            dartDefinesGradleEnvVar:
                'RU1BSUw9dXNlckBleGFtcGxlLmNvbQ==,UEFTU1dPUkQ9bnk0bmNhdA==,Zm9vPWJhcg==',
          }),
        );
      });

      test('on macOS with no uninstall', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: '/Users/john/app/patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: 'dev',
          buildName: null,
          buildNumber: null,
          dartDefines: dartDefines,
          dartDefineFromFilePaths: [],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: false,
        );

        final invocation = options.toGradleConnectedTestInvocation(
          isWindows: false,
        );
        expect(
          invocation,
          equals([
            './gradlew',
            ':app:connectedDevDebugAndroidTest',
            '-Ptarget=/Users/john/app/patrol_test/app_test.dart',
            '-Pandroid.injected.androidTest.leaveApksInstalledAfterRun=true',
            '-Papp-server-port=1',
            '-Ptest-server-port=2',
            '-Ppatrol-enabled=true',
          ]),
        );
        expect(
          invocation.any((arg) => arg.startsWith('-Pdart-defines=')),
          isFalse,
        );
        expect(
          options.toGradleDartDefinesEnvironment(),
          equals({
            dartDefinesGradleEnvVar:
                'RU1BSUw9dXNlckBleGFtcGxlLmNvbQ==,UEFTU1dPUkQ9bnk0bmNhdA==,Zm9vPWJhcg==',
          }),
        );
      });

      test('extraDartDefinesFromFile (the --dart-define-from-file content) is '
          'folded into the environment, never into argv', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: '/Users/john/app/patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {'PATROL_WAIT': '0'},
          dartDefineFromFilePaths: ['defines.json'],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: false,
          extraDartDefinesFromFile: {'FILE_KEY': 'file_value'},
        );

        final invocation = options.toGradleAssembleTestInvocation(
          isWindows: false,
        );

        // Reproduces the reviewer's own probe on PR #67 (NEEDS-CHANGES at
        // 552768a): before this fix, neither the file's path nor its
        // values reached any Gradle invocation -- Gradle's only define
        // channel (`-Pdart-defines`) was built from flutter.dartDefines
        // alone, which never included extraDartDefinesFromFile.
        expect(
          invocation.any((arg) => arg.startsWith('-Pdart-defines=')),
          isFalse,
        );
        final env = options.toGradleDartDefinesEnvironment();
        final decoded = env[dartDefinesGradleEnvVar]!
            .split(',')
            .map(base64Decode)
            .map(utf8.decode)
            .toList();
        expect(decoded, containsAll(['PATROL_WAIT=0', 'FILE_KEY=file_value']));
      });

      test('a --dart-define/internal key wins over a file entry with the same '
          "key, matching Flutter's own --dart-define-from-file precedence", () {
        // Reproduces the reviewer's exact probe on PR #67 (NEEDS-CHANGES at
        // 182aa42): a file entry must NOT override a same-keyed CLI/internal
        // define -- Flutter's own flutter_command.dart documents "Entries
        // from '--dart-define' with identical keys take precedence over
        // entries from these files", so Android must behave the same way as
        // every other platform.
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: '/Users/john/app/patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {
            'API_URL': 'from-cli',
            'PATROL_APP_PACKAGE_NAME': 'com.example.app',
          },
          dartDefineFromFilePaths: ['defines.json'],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: false,
          extraDartDefinesFromFile: {
            'API_URL': 'from-file',
            'PATROL_APP_PACKAGE_NAME': 'oops',
          },
        );

        final env = options.toGradleDartDefinesEnvironment();
        final decoded = env[dartDefinesGradleEnvVar]!
            .split(',')
            .map(base64Decode)
            .map(utf8.decode)
            .toList();
        expect(
          decoded,
          containsAll([
            'API_URL=from-cli',
            'PATROL_APP_PACKAGE_NAME=com.example.app',
          ]),
        );
        expect(decoded, isNot(contains('API_URL=from-file')));
        expect(decoded, isNot(contains('PATROL_APP_PACKAGE_NAME=oops')));
      });

      test('toGradleDartDefinesEnvironment never returns a key with an invalid '
          'shell/environment-variable identifier name', () {
        // Cheap unit guard the reviewer suggested on PR #67's round-2
        // review: ORG_GRADLE_PROJECT_dart-defines broke on dash precisely
        // because its name wasn't a valid identifier. Assert the property
        // holds for every key this method can ever emit, not just today's
        // single dartDefinesGradleEnvVar literal.
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: '/Users/john/app/patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {'PATROL_WAIT': '0'},
          dartDefineFromFilePaths: [],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: false,
        );

        final env = options.toGradleDartDefinesEnvironment();
        final validIdentifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
        expect(env.keys, isNotEmpty);
        for (final key in env.keys) {
          expect(
            validIdentifier.hasMatch(key),
            isTrue,
            reason: '"$key" is not a valid shell identifier',
          );
        }
      });

      test(
        'toGradleAssembleInvocation/toGradleAssembleTestInvocation/'
        'toGradleConnectedTestInvocation add --init-script when given a path',
        () {
          const flutterOpts = FlutterAppOptions(
            command: flutterCommand,
            target: '/Users/john/app/patrol_test/app_test.dart',
            buildMode: BuildMode.debug,
            flavor: null,
            buildName: null,
            buildNumber: null,
            dartDefines: {},
            dartDefineFromFilePaths: [],
          );
          options = const AndroidAppOptions(
            flutter: flutterOpts,
            appServerPort: 1,
            testServerPort: 2,
            uninstall: false,
          );

          const path = '/tmp/patrol_dart_defines.init.gradle';

          expect(
            options.toGradleAssembleInvocation(
              isWindows: false,
              dartDefinesGradleInitScriptPath: path,
            ),
            containsAllInOrder(['--init-script', path]),
          );
          expect(
            options.toGradleAssembleTestInvocation(
              isWindows: false,
              dartDefinesGradleInitScriptPath: path,
            ),
            containsAllInOrder(['--init-script', path]),
          );
          expect(
            options.toGradleConnectedTestInvocation(
              isWindows: false,
              dartDefinesGradleInitScriptPath: path,
            ),
            containsAllInOrder(['--init-script', path]),
          );

          // null (the default -- nothing to deliver) adds nothing.
          expect(
            options.toGradleAssembleInvocation(isWindows: false),
            isNot(contains('--init-script')),
          );
        },
      );

      // A build with dart-defines and emit_test_manifest passes two init
      // scripts to the same assembleAndroidTest call. Gradle needs each one
      // after its own --init-script.
      test('toGradleAssembleTestInvocation passes both init scripts', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: '/Users/john/app/patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {'KEY': 'value'},
          dartDefineFromFilePaths: [],
        );
        options = const AndroidAppOptions(
          flutter: flutterOpts,
          appServerPort: 1,
          testServerPort: 2,
          uninstall: false,
        );

        final invocation = options.toGradleAssembleTestInvocation(
          isWindows: false,
          dartDefinesGradleInitScriptPath: '/tmp/dart_defines.init.gradle',
          testUtilExport: (
            initScript: '/app/build/patrol/export_android_test_util.gradle',
            outputDir: '/app/build/patrol/android_test_util',
          ),
        );

        expect(
          invocation,
          containsAllInOrder([
            '--init-script',
            '/tmp/dart_defines.init.gradle',
          ]),
        );
        expect(
          invocation,
          containsAllInOrder([
            '--init-script',
            '/app/build/patrol/export_android_test_util.gradle',
          ]),
        );
        expect(invocation.where((arg) => arg == '--init-script'), hasLength(2));
        // Each script directly after its own --init-script.
        for (final script in [
          '/tmp/dart_defines.init.gradle',
          '/app/build/patrol/export_android_test_util.gradle',
        ]) {
          expect(invocation[invocation.indexOf(script) - 1], '--init-script');
        }
        expect(
          invocation,
          contains(
            '-P${AndroidAppOptions.androidTestUtilDirProperty}='
            '/app/build/patrol/android_test_util',
          ),
        );
      });
    });
  });

  group('IOSAppOptions', () {
    late IOSAppOptions options;

    group(
      'correctly encodes default xcodebuild invocation for simulator with dartDefineFromFile path',
      () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: ['somePath.json', 'someOtherPath.json'],
        );

        setUp(() {
          options = IOSAppOptions(
            flutter: flutterOpts,
            scheme: 'Runner',
            configuration: 'Debug',
            simulator: true,
            osVersion: 'latest',
            testServerPort: 8081,
            appServerPort: 8082,
          );
        });

        test('when building tests', () {
          final flutterInvocation = options.toFlutterBuildInvocation(
            flutterOpts.buildMode,
          );

          expect(
            flutterInvocation,
            equals([
              ...['flutter', 'build', 'ios'],
              '--no-version-check',
              '--suppress-analytics',
              ...['--config-only', '--no-codesign', '--debug', '--simulator'],
              ...['--target', 'patrol_test/app_test.dart'],
              ...['--dart-define-from-file', 'somePath.json'],
              ...['--dart-define-from-file', 'someOtherPath.json'],
            ]),
          );

          final xcodebuildInvocation = options.buildForTestingInvocation();

          expect(
            xcodebuildInvocation,
            equals([
              ...['xcodebuild', 'build-for-testing'],
              ...['-workspace', 'Runner.xcworkspace'],
              ...['-scheme', 'Runner'],
              ...['-configuration', 'Debug'],
              ...['-sdk', 'iphonesimulator'],
              ...['-destination', 'generic/platform=iOS Simulator'],
              '-quiet',
              ...['-derivedDataPath', '../build/ios_integ'],
              r'OTHER_SWIFT_FLAGS=$(inherited) -D PATROL_ENABLED',
              r'OTHER_LDFLAGS=$(inherited) -weak_framework XCTest -F$(PLATFORM_DIR)/Developer/Library/Frameworks -L$(PLATFORM_DIR)/Developer/usr/lib',
              r'OTHER_CFLAGS=$(inherited) -D FULL_ISOLATION=0 -D CLEAR_PERMISSIONS=0 -D PATROL_SCREENSHOT_ON_FAILURE=0',
            ]),
          );
        });

        test('when executing tests', () {
          const xcTestRunPath =
              '/Users/charlie/awesome_app/build/ios_integ/Build/Products/Runner_iphonesimulator16.4-arm64-x86_64.xctestrun';

          final xcodebuildInvocation = options.testWithoutBuildingInvocation(
            iosDevice,
            xcTestRunPath: xcTestRunPath,
            resultBundlePath: '',
          );

          expect(
            xcodebuildInvocation,
            equals([
              ...['xcodebuild', 'test-without-building'],
              ...['-xctestrun', xcTestRunPath],
              ...['-only-testing', 'RunnerUITests/RunnerUITests'],
              ...['-destination', 'platform=iOS,id=$iosDeviceId'],
              ...['-destination-timeout', '30'],
              ...['-resultBundlePath', ''],
            ]),
          );
        });
      },
    );

    group(
      'correctly encodes default xcodebuild invocation for simulator without dartDefineFromFile path',
      () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );

        setUp(() {
          options = IOSAppOptions(
            flutter: flutterOpts,
            scheme: 'Runner',
            configuration: 'Debug',
            simulator: true,
            osVersion: '17.5',
            testServerPort: 8081,
            appServerPort: 8082,
          );
        });

        test('when building tests', () {
          final flutterInvocation = options.toFlutterBuildInvocation(
            flutterOpts.buildMode,
          );

          expect(
            flutterInvocation,
            equals([
              ...['flutter', 'build', 'ios'],
              '--no-version-check',
              '--suppress-analytics',
              ...['--config-only', '--no-codesign', '--debug', '--simulator'],
              ...['--target', 'patrol_test/app_test.dart'],
            ]),
          );

          final xcodebuildInvocation = options.buildForTestingInvocation();

          expect(
            xcodebuildInvocation,
            equals([
              ...['xcodebuild', 'build-for-testing'],
              ...['-workspace', 'Runner.xcworkspace'],
              ...['-scheme', 'Runner'],
              ...['-configuration', 'Debug'],
              ...['-sdk', 'iphonesimulator'],
              ...['-destination', 'generic/platform=iOS Simulator'],
              '-quiet',
              ...['-derivedDataPath', '../build/ios_integ'],
              r'OTHER_SWIFT_FLAGS=$(inherited) -D PATROL_ENABLED',
              r'OTHER_LDFLAGS=$(inherited) -weak_framework XCTest -F$(PLATFORM_DIR)/Developer/Library/Frameworks -L$(PLATFORM_DIR)/Developer/usr/lib',
              r'OTHER_CFLAGS=$(inherited) -D FULL_ISOLATION=0 -D CLEAR_PERMISSIONS=0 -D PATROL_SCREENSHOT_ON_FAILURE=0',
            ]),
          );
        });

        test('when executing tests', () {
          const xcTestRunPath =
              '/Users/charlie/awesome_app/build/ios_integ/Build/Products/Runner_iphonesimulator16.4-arm64-x86_64.xctestrun';

          final xcodebuildInvocation = options.testWithoutBuildingInvocation(
            iosDevice,
            xcTestRunPath: xcTestRunPath,
            resultBundlePath: '',
          );

          expect(
            xcodebuildInvocation,
            equals([
              ...['xcodebuild', 'test-without-building'],
              ...['-xctestrun', xcTestRunPath],
              ...['-only-testing', 'RunnerUITests/RunnerUITests'],
              ...['-destination', 'platform=iOS,id=$iosDeviceId'],
              ...['-destination-timeout', '30'],
              ...['-resultBundlePath', ''],
            ]),
          );
        });
      },
    );

    group('correctly encodes customized xcodebuild invocation for real device', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: 'patrol_test/app_test.dart',
        buildMode: BuildMode.release,
        flavor: 'prod',
        buildName: '1.2.3',
        buildNumber: '123',
        dartDefines: {
          'EMAIL': 'user@example.com',
          'PASSWORD': 'ny4ncat',
          'foo': 'bar',
        },
        dartDefineFromFilePaths: [],
      );

      setUp(() {
        options = IOSAppOptions(
          flutter: flutterOpts,
          scheme: 'prod',
          configuration: 'Release-prod',
          simulator: false,
          osVersion: 'latest',
          testServerPort: 8081,
          appServerPort: 8082,
          fullIsolation: true,
          screenshotOnFailure: true,
        );
      });

      test('when building tests', () {
        final flutterInvocation = options.toFlutterBuildInvocation(
          flutterOpts.buildMode,
        );

        expect(
          flutterInvocation,
          equals([
            ...['flutter', 'build', 'ios'],
            '--no-version-check',
            '--suppress-analytics',
            ...['--config-only', '--no-codesign', '--release'],
            ...['--flavor', 'prod'],
            ...['--build-name', '1.2.3'],
            ...['--build-number', '123'],
            ...['--target', 'patrol_test/app_test.dart'],
            ...['--dart-define', 'EMAIL=user@example.com'],
            ...['--dart-define', 'PASSWORD=ny4ncat'],
            ...['--dart-define', 'foo=bar'],
          ]),
        );

        final xcodebuildInvocation = options.buildForTestingInvocation();

        expect(
          xcodebuildInvocation,
          equals([
            ...['xcodebuild', 'build-for-testing'],
            ...['-workspace', 'Runner.xcworkspace'],
            ...['-scheme', 'prod'],
            ...['-configuration', 'Release-prod'],
            ...['-sdk', 'iphoneos'],
            ...['-destination', 'generic/platform=iOS'],
            '-quiet',
            ...['-derivedDataPath', '../build/ios_integ'],
            r'OTHER_SWIFT_FLAGS=$(inherited) -D PATROL_ENABLED',
            r'OTHER_LDFLAGS=$(inherited) -weak_framework XCTest -F$(PLATFORM_DIR)/Developer/Library/Frameworks -L$(PLATFORM_DIR)/Developer/usr/lib',
            r'OTHER_CFLAGS=$(inherited) -D FULL_ISOLATION=1 -D CLEAR_PERMISSIONS=0 -D PATROL_SCREENSHOT_ON_FAILURE=1',
          ]),
        );
      });
    });

    group('works when device name contains a comma', () {
      setUp(() {
        options = IOSAppOptions(
          flutter: const FlutterAppOptions(
            command: flutterCommand,
            target: 'patrol_test/app_test.dart',
            buildMode: BuildMode.debug,
            flavor: null,
            buildName: null,
            buildNumber: null,
            dartDefines: {},
            dartDefineFromFilePaths: [],
          ),
          scheme: 'Runner',
          configuration: 'Debug',
          simulator: false,
          osVersion: 'latest',
          testServerPort: 8081,
          appServerPort: 8082,
        );
      });

      test('testWithoutBuildingInvocation', () {
        const deviceWithCommaInName = Device(
          name: 'Test, test device',
          id: iosDeviceId,
          targetPlatform: TargetPlatform.iOS,
          real: true,
        );

        const xcTestRunPath =
            '/Users/charlie/awesome_app/build/ios_integ/Build/Products/Runner_iphoneos.xctestrun';

        final xcodebuildInvocation = options.testWithoutBuildingInvocation(
          deviceWithCommaInName,
          xcTestRunPath: xcTestRunPath,
          resultBundlePath: '',
        );

        expect(
          xcodebuildInvocation,
          equals([
            ...['xcodebuild', 'test-without-building'],
            ...['-xctestrun', xcTestRunPath],
            ...['-only-testing', 'RunnerUITests/RunnerUITests'],
            ...['-destination', 'platform=iOS,id=$iosDeviceId'],
            ...['-destination-timeout', '30'],
            ...['-resultBundlePath', ''],
          ]),
        );
      });
    });

    group('correctly targets a simulator device by UDID', () {
      test('test-without-building uses -destination id=<udid>', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );
        final simOptions = IOSAppOptions(
          flutter: flutterOpts,
          scheme: 'Runner',
          configuration: 'Debug',
          simulator: true,
          // Intentionally `latest` to prove it no longer affects the
          // simulator destination (targeting is now by exact UDID).
          osVersion: 'latest',
          testServerPort: 8081,
          appServerPort: 8082,
        );

        final xcodebuildInvocation = simOptions.testWithoutBuildingInvocation(
          iosSimulatorDevice,
          xcTestRunPath: 'some.xctestrun',
          resultBundlePath: '',
        );

        // A booted simulator is targeted by its exact UDID, NOT by
        // `platform=iOS Simulator,OS=latest,name=...` which xcodebuild fails to
        // resolve ("Unable to find a device matching ..." -> exit 70).
        expect(
          xcodebuildInvocation,
          equals([
            ...['xcodebuild', 'test-without-building'],
            ...['-xctestrun', 'some.xctestrun'],
            ...['-only-testing', 'RunnerUITests/RunnerUITests'],
            ...['-destination', 'id=$iosSimulatorDeviceId'],
            ...['-destination-timeout', '30'],
            ...['-resultBundlePath', ''],
          ]),
        );
      });

      test('test-without-building emits one -only-testing per selector', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );
        final simOptions = IOSAppOptions(
          flutter: flutterOpts,
          scheme: 'Runner',
          configuration: 'Debug',
          simulator: true,
          osVersion: 'latest',
          testServerPort: 8081,
          appServerPort: 8082,
        );

        final xcodebuildInvocation = simOptions.testWithoutBuildingInvocation(
          iosSimulatorDevice,
          xcTestRunPath: 'some.xctestrun',
          resultBundlePath: '',
          onlyTesting: ['RunnerUITests/testA', 'RunnerUITests/testB'],
        );

        expect(
          xcodebuildInvocation,
          equals([
            ...['xcodebuild', 'test-without-building'],
            ...['-xctestrun', 'some.xctestrun'],
            ...['-only-testing', 'RunnerUITests/RunnerUITests/testA'],
            ...['-only-testing', 'RunnerUITests/RunnerUITests/testB'],
            ...['-destination', 'id=$iosSimulatorDeviceId'],
            ...['-destination-timeout', '30'],
            ...['-resultBundlePath', ''],
          ]),
        );
      });
    });

    const realDevice = Device(
      name: 'iPhone',
      id: iosDeviceId,
      targetPlatform: TargetPlatform.iOS,
      real: true,
    );

    test('one -only-testing per selector, target-prefixed', () {
      final invocation = options.testWithoutBuildingInvocation(
        realDevice,
        xcTestRunPath: 'run.xctestrun',
        resultBundlePath: '',
        onlyTesting: [
          'PatrolGeneratedTests_example_test',
          'PatrolGeneratedTests_app_test/test_taps',
        ],
        staticRunner: true,
      );

      expect(
        invocation,
        containsAllInOrder(<String>[
          '-only-testing',
          'RunnerUITests/PatrolGeneratedTests_example_test',
          '-only-testing',
          'RunnerUITests/PatrolGeneratedTests_app_test/test_taps',
        ]),
      );
      // The base class holds no tests, so it must not be selected.
      expect(invocation, isNot(contains('RunnerUITests/RunnerUITests')));
    });

    test('static runner with nothing selected leaves the run unrestricted', () {
      final invocation = options.testWithoutBuildingInvocation(
        realDevice,
        xcTestRunPath: 'run.xctestrun',
        resultBundlePath: '',
        staticRunner: true,
      );

      expect(invocation, isNot(contains('-only-testing')));
    });
  });

  group('MacOSAppOptions', () {
    late MacOSAppOptions options;

    group('correctly encodes Flutter build invocation with build flags', () {
      test('with build name and number', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.release,
          flavor: 'prod',
          buildName: '2.1.0',
          buildNumber: '210',
          dartDefines: {'ENV': 'production'},
          dartDefineFromFilePaths: [],
        );

        options = MacOSAppOptions(
          flutter: flutterOpts,
          scheme: 'prod',
          configuration: 'Release-prod',
          appServerPort: 8082,
          testServerPort: 8081,
        );

        final flutterInvocation = options.toFlutterBuildInvocation(
          flutterOpts.buildMode,
        );

        expect(
          flutterInvocation,
          equals([
            ...['flutter', 'build', 'macos'],
            '--no-version-check',
            '--suppress-analytics',
            ...['--config-only', '--release'],
            ...['--flavor', 'prod'],
            ...['--build-name', '2.1.0'],
            ...['--build-number', '210'],
            ...['--target', 'patrol_test/app_test.dart'],
            ...['--dart-define', 'ENV=production'],
          ]),
        );
      });

      test('without build name and number', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );

        options = MacOSAppOptions(
          flutter: flutterOpts,
          scheme: 'Runner',
          configuration: 'Debug',
          appServerPort: 8082,
          testServerPort: 8081,
        );

        final flutterInvocation = options.toFlutterBuildInvocation(
          flutterOpts.buildMode,
        );

        expect(
          flutterInvocation,
          equals([
            ...['flutter', 'build', 'macos'],
            '--no-version-check',
            '--suppress-analytics',
            ...['--config-only', '--debug'],
            ...['--target', 'patrol_test/app_test.dart'],
          ]),
        );
      });
    });
  });

  group('WebAppOptions', () {
    late WebAppOptions options;

    group('correctly encodes Flutter build invocation', () {
      test('with minimal configuration', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );

        options = const WebAppOptions(flutter: flutterOpts);

        final flutterInvocation = options.toFlutterBuildInvocation();

        expect(
          flutterInvocation,
          equals([
            'flutter',
            'build',
            'web',
            '--target=patrol_test/app_test.dart',
            '--debug',
          ]),
        );
      });

      test('with release build mode', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'integration_test/app_test.dart',
          buildMode: BuildMode.release,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );

        options = const WebAppOptions(flutter: flutterOpts);

        final flutterInvocation = options.toFlutterBuildInvocation();

        expect(
          flutterInvocation,
          equals([
            'flutter',
            'build',
            'web',
            '--target=integration_test/app_test.dart',
            '--release',
          ]),
        );
      });

      test('with dart defines', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {
            'EMAIL': 'user@example.com',
            'PASSWORD': 'ny4ncat',
            'API_KEY': 'secret123',
          },
          dartDefineFromFilePaths: [],
        );

        options = const WebAppOptions(flutter: flutterOpts);

        final flutterInvocation = options.toFlutterBuildInvocation();

        expect(
          flutterInvocation,
          equals([
            'flutter',
            'build',
            'web',
            '--target=patrol_test/app_test.dart',
            '--debug',
            '--dart-define=EMAIL=user@example.com',
            '--dart-define=PASSWORD=ny4ncat',
            '--dart-define=API_KEY=secret123',
          ]),
        );
      });

      test('with dart define from file paths', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.release,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: ['defines.json', 'secrets.env'],
        );

        options = const WebAppOptions(flutter: flutterOpts);

        final flutterInvocation = options.toFlutterBuildInvocation();

        expect(
          flutterInvocation,
          equals([
            'flutter',
            'build',
            'web',
            '--target=patrol_test/app_test.dart',
            '--release',
            '--dart-define-from-file=defines.json',
            '--dart-define-from-file=secrets.env',
          ]),
        );
      });

      test('with both dart defines and dart define from file', () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/web_test.dart',
          buildMode: BuildMode.profile,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {'ENV': 'production', 'DEBUG_MODE': 'false'},
          dartDefineFromFilePaths: ['config.json'],
        );

        options = const WebAppOptions(flutter: flutterOpts);

        final flutterInvocation = options.toFlutterBuildInvocation();

        expect(
          flutterInvocation,
          equals([
            'flutter',
            'build',
            'web',
            '--target=patrol_test/web_test.dart',
            '--profile',
            '--dart-define=ENV=production',
            '--dart-define=DEBUG_MODE=false',
            '--dart-define-from-file=config.json',
          ]),
        );
      });

      test('with custom flutter command arguments', () {
        const customFlutterCommand = FlutterCommand('flutter', [
          '--verbose',
          '--no-pub',
        ]);

        const flutterOpts = FlutterAppOptions(
          command: customFlutterCommand,
          target: 'test/my_test.dart',
          buildMode: BuildMode.debug,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );

        options = const WebAppOptions(flutter: flutterOpts);

        final flutterInvocation = options.toFlutterBuildInvocation();

        expect(
          flutterInvocation,
          equals([
            'flutter',
            '--verbose',
            '--no-pub',
            'build',
            'web',
            '--target=test/my_test.dart',
            '--debug',
          ]),
        );
      });

      test('flavor is ignored for web builds', () {
        // Note: Web builds don't support flavors, so this should be handled
        // by not including --flavor in the command
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.release,
          flavor: 'production', // This should be ignored for web
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );

        options = const WebAppOptions(flutter: flutterOpts);

        final flutterInvocation = options.toFlutterBuildInvocation();

        // Verify that --flavor is NOT included in the invocation
        expect(
          flutterInvocation,
          equals([
            'flutter',
            'build',
            'web',
            '--target=patrol_test/app_test.dart',
            '--release',
          ]),
        );
        expect(flutterInvocation, isNot(contains('--flavor')));
      });
    });

    group('carries web tag filters for the Playwright runner', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: 'patrol_test/app_test.dart',
        buildMode: BuildMode.profile,
        flavor: null,
        buildName: null,
        buildNumber: null,
        dartDefines: {},
        dartDefineFromFilePaths: [],
      );

      test('grep / grepInvert default to null (no filter)', () {
        options = const WebAppOptions(flutter: flutterOpts);
        expect(options.grep, isNull);
        expect(options.grepInvert, isNull);
      });

      test('grep / grepInvert are carried through (from --tags / '
          '--exclude-tags)', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          grep: '@billing-plans,@tap-hosted-checkout',
          grepInvert: '@slow',
        );
        expect(options.grep, '@billing-plans,@tap-hosted-checkout');
        expect(options.grepInvert, '@slow');
      });
    });

    group('carries the web error gate config for the Playwright runner '
        '(F-B)', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: 'patrol_test/app_test.dart',
        buildMode: BuildMode.profile,
        flavor: null,
        buildName: null,
        buildNumber: null,
        dartDefines: {},
        dartDefineFromFilePaths: [],
      );

      test('errorDetection defaults to false and errorAllow to null '
          '(gate off by default)', () {
        options = const WebAppOptions(flutter: flutterOpts);
        expect(options.errorDetection, isFalse);
        expect(options.errorAllow, isNull);
      });

      test('errorDetection / errorAllow are carried through (from '
          '--web-error-detection / --web-error-allow)', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          errorDetection: true,
          errorAllow: 'is unimplemented,UNIMPLEMENTED',
        );
        expect(options.errorDetection, isTrue);
        expect(options.errorAllow, 'is unimplemented,UNIMPLEMENTED');
      });
    });

    group(
      'carries the artifact redaction config for the Playwright runner',
      () {
        const flutterOpts = FlutterAppOptions(
          command: flutterCommand,
          target: 'patrol_test/app_test.dart',
          buildMode: BuildMode.profile,
          flavor: null,
          buildName: null,
          buildNumber: null,
          dartDefines: {},
          dartDefineFromFilePaths: [],
        );

        test('redactArtifacts defaults to true; redactSelectors/redactColor '
            'default to null (on by default, with the built-in password '
            'selector only)', () {
          options = const WebAppOptions(flutter: flutterOpts);
          expect(options.redactArtifacts, isTrue);
          expect(options.redactSelectors, isNull);
          expect(options.redactColor, isNull);
        });

        test('redactArtifacts / redactSelectors / redactColor are carried '
            'through (from --no-web-redact-artifacts / --web-redact-selector / '
            '--web-redact-color)', () {
          options = const WebAppOptions(
            flutter: flutterOpts,
            redactArtifacts: false,
            redactSelectors: '["[data-sensitive]"]',
            redactColor: '#000000',
          );
          expect(options.redactArtifacts, isFalse);
          expect(options.redactSelectors, '["[data-sensitive]"]');
          expect(options.redactColor, '#000000');
        });
      },
    );

    group('carries the auto-semantics config for the Playwright runner', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: 'patrol_test/app_test.dart',
        buildMode: BuildMode.profile,
        flavor: null,
        buildName: null,
        buildNumber: null,
        dartDefines: {},
        dartDefineFromFilePaths: [],
      );

      test('autoSemantics defaults to true (on by default)', () {
        options = const WebAppOptions(flutter: flutterOpts);
        expect(options.autoSemantics, isTrue);
      });

      test('autoSemantics is carried through (from '
          '--no-web-auto-semantics)', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          autoSemantics: false,
        );
        expect(options.autoSemantics, isFalse);
      });
    });

    group('carries the cross-origin auth-flow spec for the Playwright '
        'runner (F-A)', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: 'patrol_test/app_test.dart',
        buildMode: BuildMode.profile,
        flavor: null,
        buildName: null,
        buildNumber: null,
        dartDefines: {},
        dartDefineFromFilePaths: [],
      );

      test('authFlow defaults to null (no auth prelude runs)', () {
        options = const WebAppOptions(flutter: flutterOpts);
        expect(options.authFlow, isNull);
      });

      test('authFlow is carried through (from --web-auth-flow)', () {
        const spec =
            '{"loginUrlPattern":"https://dev-auth.invora.app",'
            '"loginNameSelector":"input[name=loginName]",'
            '"loginNameEnvVar":"E2E_USERNAME",'
            '"passwordSelector":"input[type=password]",'
            '"passwordEnvVar":"E2E_PASSWORD",'
            '"submitSelector":"button[type=submit]",'
            '"successUrlPattern":"https://dev-dashboard.invora.app"}';
        options = const WebAppOptions(flutter: flutterOpts, authFlow: spec);
        expect(options.authFlow, spec);
      });

      test(
        'authStateFile defaults to null (auth flow runs fresh every time)',
        () {
          options = const WebAppOptions(flutter: flutterOpts);
          expect(options.authStateFile, isNull);
        },
      );

      test('authStateFile is carried through (from --web-auth-state-file)', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          authStateFile: '.patrol_auth_state.json',
        );
        expect(options.authStateFile, '.patrol_auth_state.json');
      });

      test(
        'authFlowModule defaults to null (registration escape hatch unused)',
        () {
          options = const WebAppOptions(flutter: flutterOpts);
          expect(options.authFlowModule, isNull);
        },
      );

      test(
        'authFlowModule is carried through (from --web-auth-flow-module)',
        () {
          options = const WebAppOptions(
            flutter: flutterOpts,
            authFlowModule: 'patrol_test/ci/real_dev_register_flow.ts',
          );
          expect(
            options.authFlowModule,
            'patrol_test/ci/real_dev_register_flow.ts',
          );
        },
      );
    });

    group('carries the deployed-URL smoke mode config (F-URL)', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: 'patrol_test/app_test.dart',
        buildMode: BuildMode.profile,
        flavor: null,
        buildName: null,
        buildNumber: null,
        dartDefines: {},
        dartDefineFromFilePaths: [],
      );

      test('webBaseUrl defaults to null (the normal local build-and-serve flow '
          'runs)', () {
        options = const WebAppOptions(flutter: flutterOpts);
        expect(options.webBaseUrl, isNull);
      });

      test('webBaseUrl is carried through (from --web-base-url)', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          webBaseUrl: 'https://staging.example.com',
        );
        expect(options.webBaseUrl, 'https://staging.example.com');
      });

      test(
        'webSmokeFlowModule defaults to null (only the built-in check runs)',
        () {
          options = const WebAppOptions(flutter: flutterOpts);
          expect(options.webSmokeFlowModule, isNull);
        },
      );

      test('webSmokeFlowModule is carried through (from '
          '--web-smoke-flow-module)', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          webBaseUrl: 'https://staging.example.com',
          webSmokeFlowModule: 'patrol_test/ci/queue_smoke.ts',
        );
        expect(options.webSmokeFlowModule, 'patrol_test/ci/queue_smoke.ts');
      });
    });

    group('toEnvironmentVariables', () {
      const flutterOpts = FlutterAppOptions(
        command: flutterCommand,
        target: 'patrol_test/app_test.dart',
        buildMode: BuildMode.debug,
        flavor: null,
        buildName: null,
        buildNumber: null,
        dartDefines: {},
        dartDefineFromFilePaths: [],
      );

      test('omits unset options (only the always-on flags remain)', () {
        options = const WebAppOptions(flutter: flutterOpts);

        expect(
          options.toEnvironmentVariables(),
          equals({
            'PATROL_WEB_ERROR_DETECTION': 'false',
            'PATROL_WEB_REDACT_ARTIFACTS': 'true',
            'PATROL_WEB_AUTO_SEMANTICS': 'true',
          }),
        );
      });

      test('includes only the options that were set', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          timeout: 30000,
          headless: true,
          channel: 'chrome',
        );

        expect(
          options.toEnvironmentVariables(),
          equals({
            'PATROL_WEB_TIMEOUT': '30000',
            'PATROL_WEB_HEADLESS': 'true',
            'PATROL_WEB_CHANNEL': 'chrome',
            'PATROL_WEB_ERROR_DETECTION': 'false',
            'PATROL_WEB_REDACT_ARTIFACTS': 'true',
            'PATROL_WEB_AUTO_SEMANTICS': 'true',
          }),
        );
      });

      test('stringifies every supported option', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          retries: 2,
          video: 'on',
          timeout: 30000,
          workers: 4,
          reporter: 'html',
          locale: 'en-US',
          timezone: 'UTC',
          colorScheme: 'dark',
          geolocation: '{"latitude":1,"longitude":2}',
          permissions: '["geolocation"]',
          userAgent: 'test-agent',
          viewport: '{"width":800,"height":600}',
          globalTimeout: 60000,
          shard: '1/2',
          headless: false,
          browserArgs: '["--no-sandbox"]',
          channel: 'msedge',
          executablePath: '/usr/bin/chromium',
          slowMo: 100,
          chromiumSandbox: false,
          downloadsPath: '/tmp/downloads',
          ignoreDefaultArgs: 'true',
          proxy: '{"server":"http://localhost:8080"}',
          browserTimeout: 5000,
          tracesDir: '/tmp/traces',
          bypassCsp: true,
          storagePartitioning: true,
          ignoreHttpsErrors: true,
          offline: false,
          httpCredentials: '{"username":"user","password":"pass"}',
          extraHttpHeaders: '{"X-Test":"1"}',
          screenshot: 'only-on-failure',
          trace: 'retain-on-failure',
          storageState: '/tmp/state.json',
          acceptDownloads: true,
          initTimeout: 120000,
          grep: '@billing,@checkout',
          grepInvert: '@slow',
          errorDetection: true,
          errorAllow: 'is unimplemented,UNIMPLEMENTED',
          errorExpect: '[{"test":"(1)","endpoint":"x","status":404}]',
          redactArtifacts: false,
          redactSelectors: '["[data-sensitive]"]',
          redactColor: '#000000',
          autoSemantics: false,
          authFlow: '{"loginUrlPattern":"https://idp.example"}',
          authStateFile: '.patrol_auth_state.json',
          authFlowModule: 'patrol_test/ci/flow.ts',
          webBaseUrl: 'https://staging.example.com',
          webSmokeFlowModule: 'patrol_test/ci/queue_smoke.ts',
        );

        expect(
          options.toEnvironmentVariables(),
          equals({
            'PATROL_WEB_RETRIES': '2',
            'PATROL_WEB_VIDEO': 'on',
            'PATROL_WEB_TIMEOUT': '30000',
            'PATROL_WEB_WORKERS': '4',
            'PATROL_WEB_REPORTER': 'html',
            'PATROL_WEB_LOCALE': 'en-US',
            'PATROL_WEB_TIMEZONE': 'UTC',
            'PATROL_WEB_COLOR_SCHEME': 'dark',
            'PATROL_WEB_GEOLOCATION': '{"latitude":1,"longitude":2}',
            'PATROL_WEB_PERMISSIONS': '["geolocation"]',
            'PATROL_WEB_USER_AGENT': 'test-agent',
            'PATROL_WEB_VIEWPORT': '{"width":800,"height":600}',
            'PATROL_WEB_GLOBAL_TIMEOUT': '60000',
            'PATROL_WEB_SHARD': '1/2',
            'PATROL_WEB_HEADLESS': 'false',
            'PATROL_WEB_BROWSER_ARGS': '["--no-sandbox"]',
            'PATROL_WEB_CHANNEL': 'msedge',
            'PATROL_WEB_EXECUTABLE_PATH': '/usr/bin/chromium',
            'PATROL_WEB_SLOW_MO': '100',
            'PATROL_WEB_CHROMIUM_SANDBOX': 'false',
            'PATROL_WEB_DOWNLOADS_PATH': '/tmp/downloads',
            'PATROL_WEB_IGNORE_DEFAULT_ARGS': 'true',
            'PATROL_WEB_PROXY': '{"server":"http://localhost:8080"}',
            'PATROL_WEB_BROWSER_TIMEOUT': '5000',
            'PATROL_WEB_TRACES_DIR': '/tmp/traces',
            'PATROL_WEB_BYPASS_CSP': 'true',
            'PATROL_WEB_STORAGE_PARTITIONING': 'true',
            'PATROL_WEB_IGNORE_HTTPS_ERRORS': 'true',
            'PATROL_WEB_OFFLINE': 'false',
            'PATROL_WEB_HTTP_CREDENTIALS':
                '{"username":"user","password":"pass"}',
            'PATROL_WEB_EXTRA_HTTP_HEADERS': '{"X-Test":"1"}',
            'PATROL_WEB_SCREENSHOT': 'only-on-failure',
            'PATROL_WEB_TRACE': 'retain-on-failure',
            'PATROL_WEB_STORAGE_STATE': '/tmp/state.json',
            'PATROL_WEB_ACCEPT_DOWNLOADS': 'true',
            'PATROL_WEB_INIT_TIMEOUT': '120000',
            'PATROL_WEB_GREP': '@billing,@checkout',
            'PATROL_WEB_GREP_INVERT': '@slow',
            'PATROL_WEB_ERROR_DETECTION': 'true',
            'PATROL_WEB_ERROR_ALLOW': 'is unimplemented,UNIMPLEMENTED',
            'PATROL_WEB_ERROR_EXPECT':
                '[{"test":"(1)","endpoint":"x","status":404}]',
            'PATROL_WEB_REDACT_ARTIFACTS': 'false',
            'PATROL_WEB_REDACT_SELECTORS': '["[data-sensitive]"]',
            'PATROL_WEB_REDACT_COLOR': '#000000',
            'PATROL_WEB_AUTO_SEMANTICS': 'false',
            'PATROL_WEB_AUTH_FLOW': '{"loginUrlPattern":"https://idp.example"}',
            'PATROL_WEB_AUTH_STATE_FILE': '.patrol_auth_state.json',
            'PATROL_WEB_AUTH_FLOW_MODULE': 'patrol_test/ci/flow.ts',
            // webBaseUrl itself is NOT expected here — see the dedicated
            // test below: it is passed as BASE_URL by the caller instead.
            'PATROL_WEB_SMOKE_FLOW_MODULE': 'patrol_test/ci/queue_smoke.ts',
          }),
        );
      });

      test('webBaseUrl is never emitted as an environment variable — it is '
          'passed as BASE_URL by the caller instead, same as the locally-'
          'served flow already does', () {
        options = const WebAppOptions(
          flutter: flutterOpts,
          webBaseUrl: 'https://staging.example.com',
        );

        expect(
          options.toEnvironmentVariables().keys,
          isNot(contains('PATROL_WEB_BASE_URL')),
        );
      });
    });
  });
}
