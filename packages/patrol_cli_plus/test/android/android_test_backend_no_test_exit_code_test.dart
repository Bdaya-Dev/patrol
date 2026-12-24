import 'dart:io' show ProcessResult;

import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/android/android_test_backend.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:platform/platform.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

const _device = Device(
  name: 'Pixel',
  id: 'emulator-5554',
  targetPlatform: TargetPlatform.android,
  real: false,
);

const _options = AndroidAppOptions(
  flutter: FlutterAppOptions(
    command: FlutterCommand('flutter'),
    target: 'patrol_test/test_bundle.dart',
    flavor: null,
    buildMode: BuildMode.debug,
    dartDefines: {},
    dartDefineFromFilePaths: [],
    buildName: null,
    buildNumber: null,
  ),
  packageName: 'com.example.app',
  appServerPort: 8082,
  testServerPort: 8081,
  uninstall: false,
);

void main() {
  group('a run with no test exits with code 79', () {
    late MemoryFileSystem fs;
    late AndroidTestBackend backend;

    /// Gradle and `am instrument` both exit 0, and logcat reports no test.
    setUp(() {
      fs = MemoryFileSystem.test();
      final adb = MockAdb();
      final processManager = MockProcessManager();
      final logger = MockLogger();
      final task = MockTask();
      final process = MockProcess();
      when(() => process.stdout).thenAnswer((_) => const Stream.empty());
      when(() => process.stderr).thenAnswer((_) => const Stream.empty());
      when(() => process.exitCode).thenAnswer((_) async => 0);
      when(process.kill).thenReturn(true);
      when(() => logger.task(any())).thenReturn(task);
      when(
        () => adb.logcat(
          device: any(named: 'device'),
          arguments: any(named: 'arguments'),
          filter: any(named: 'filter'),
        ),
      ).thenAnswer((_) async => process);
      when(
        () => adb.instrument(
          packageName: any(named: 'packageName'),
          intentClass: any(named: 'intentClass'),
          device: any(named: 'device'),
          arguments: any(named: 'arguments'),
        ),
      ).thenAnswer((_) async => process);
      when(
        () => processManager.start(
          any(),
          runInShell: any(named: 'runInShell'),
          environment: any(named: 'environment'),
          workingDirectory: any(named: 'workingDirectory'),
        ),
      ).thenAnswer((_) async => process);
      when(
        () => processManager.run(any(), runInShell: any(named: 'runInShell')),
      ).thenAnswer((_) async => ProcessResult(0, 0, '', ''));

      backend = AndroidTestBackend(
        adb: adb,
        processManager: processManager,
        platform: FakePlatform(operatingSystem: Platform.linux, environment: {}),
        rootDirectory: fs.currentDirectory,
        parentDisposeScope: DisposeScope(),
        logger: logger,
      )..javaPath = null;
    });

    Matcher noTestExit(String message) => throwsA(
      isA<ToolExit>()
          .having((e) => e.message, 'message', contains(message))
          .having((e) => e.exitCode, 'exitCode', 79),
    );

    test('through Gradle', () async {
      await expectLater(
        backend.execute(
          _options,
          _device,
          showFlutterLogs: false,
          hideTestSteps: false,
          clearTestSteps: false,
        ),
        noTestExit('Gradle succeeded but ZERO tests executed'),
      );
    });

    test('through am instrument', () async {
      const javaDir = 'android/app/src/androidTest/java/com/example/app';
      fs.file('$javaDir/MainActivityTest.java')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'package com.example.app;\n'
          'PatrolJUnitRunner i = getInstrumentation(); i.setUp(a);',
        );
      fs.file('$javaDir/PatrolGeneratedTests_app_test.java').createSync();
      for (final apk in [
        'build/app/outputs/apk/debug/app-debug.apk',
        'build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk',
      ]) {
        fs.file(apk).createSync(recursive: true);
      }

      await expectLater(
        backend.executeWithoutBuilding(
          _options,
          _device,
          showFlutterLogs: false,
          hideTestSteps: false,
          clearTestSteps: false,
        ),
        noTestExit('am instrument succeeded but ZERO tests executed'),
      );
    });
  });
}
