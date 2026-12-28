import 'dart:convert';
import 'dart:io';

import 'package:file/local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/base/process.dart';
import 'package:patrol_cli_plus/src/base/redact.dart';
import 'package:patrol_cli_plus/src/commands/test.dart';
import 'package:patrol_cli_plus/src/dart_defines_reader.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';

void main() {
  group('LoggingLocalProcessManager', () {
    late MockLogger logger;
    late LoggingLocalProcessManager processManager;

    // Both forms Patrol uses, with a space and a line break in a value.
    final command = [
      Platform.resolvedExecutable,
      '--version',
      '--dart-define=ONE=secret a\nsecret b',
      '--dart-define',
      'TWO=secret c',
      '--target=main.dart',
    ];

    setUp(() {
      logger = MockLogger();
      when(() => logger.level).thenReturn(Level.verbose);
      when(() => logger.detail(any())).thenReturn(null);
      processManager = LoggingLocalProcessManager(logger: logger);
    });

    void expectRedacted() {
      final logged =
          verify(() => logger.detail(captureAny())).captured.single as String;
      expect(logged, isNot(contains('secret')));
      expect(logged, contains('--dart-define=ONE=***'));
      expect(logged, contains('--dart-define TWO=***'));
      expect(logged, contains('--target=main.dart'));
    }

    test('hides Dart define values of a command it runs', () async {
      await processManager.run(command);
      expectRedacted();
    });

    test('hides Dart define values of a command it starts', () async {
      final process = await processManager.start(command);
      await Future.wait([
        process.stdout.drain<void>(),
        process.stderr.drain<void>(),
        process.exitCode,
      ]);
      expectRedacted();
    });
  });

  test('hides Dart define values in the text of a ProcessException', () {
    const error = ProcessException('flutter', [
      'run',
      '--dart-define',
      'API_KEY=secret',
    ]);
    expect(redactText('$error'), isNot(contains('secret')));
  });

  group('build tool output', () {
    const lines = [
      r'    export DART_DEFINES\=c2VjcmV0,b3RoZXI\=',
      '    DART_DEFINES = c2VjcmV0',
      'assemble -dDartDefines=c2VjcmV0 debug',
      '-Pdart-defines=c2VjcmV0',
    ];

    test('has no encoded Dart defines', () async {
      final process = MockProcess();
      when(() => process.stdout).thenAnswer(
        (_) => Stream.value(systemEncoding.encode(lines.join('\n'))),
      );
      when(() => process.stderr).thenAnswer(
        (_) => Stream.value(systemEncoding.encode(lines.join('\n'))),
      );

      final printed = <String>[];
      await Future.wait([
        process.listenStdOut(printed.add).asFuture<void>(),
        process.listenStdErr(printed.add).asFuture<void>(),
      ]);

      expect(printed, hasLength(2 * lines.length));
      expect(printed.join('\n'), isNot(contains('c2VjcmV0')));
      expect(printed.join('\n'), isNot(contains('b3RoZXI')));
    });

    test('keeps the rest of a line', () {
      expect(
        redactEncodedDartDefines(lines[2]),
        'assemble -dDartDefines=*** debug',
      );
    });
  });

  group('a value Patrol passed on', () {
    late MockLogger logger;
    late LoggingLocalProcessManager processManager;

    setUp(() {
      logger = MockLogger();
      when(() => logger.level).thenReturn(Level.info);
      when(() => logger.err(any())).thenReturn(null);
      processManager = LoggingLocalProcessManager(logger: logger);
    });

    test('is not in the error of a process that can not start', () async {
      await runThenUninstall(
        () => processManager.start([
          'patrol-no-such-executable',
          '--dart-define=CERT=topsecret-one',
          '--dart-define',
          'KEY=line-one-secret\nline-two-secret',
        ]),
        uninstall: null,
        logger: logger,
        failureMessage: 'failed',
      );

      final logged = verify(() => logger.err(captureAny())).captured.join('\n');
      expect(logged, contains('patrol-no-such-executable'));
      expect(logged, isNot(contains('secret')));
    });

    test('is hidden in any form of build output', () {
      final dir = Directory.systemTemp.createTempSync('patrol_redact_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/defines.env').writeAsStringSync('A=secret-from-file');
      rememberDefines(
        [
          '--dart-define=ONE=secret-argv',
          '--dart-define-from-file',
          '${dir.path}/defines.env',
        ],
        environment: {
          'PATROL_GRADLE_DART_DEFINES': base64Encode(
            utf8.encode('B=secret-gradle'),
          ),
        },
        readDefineFile: (path) => DartDefinesReader(
          projectRoot: const LocalFileSystem().directory(dir.path),
        ).extractDartDefineConfigJsonMap([path]),
      );

      expect(
        redactOutputLine(
          'frontend_server -DONE=secret-argv -DA=secret-from-file '
          '-DB=secret-gradle -DFOO=1 main.dart',
        ),
        'frontend_server -DONE=*** -DA=*** -DB=*** -DFOO=1 main.dart',
      );
      expect(
        redactText('Target failed: -DONE=x\nsecret-argv'),
        isNot(contains('secret')),
      );
    });

    test('does not hide short values or the defines Patrol sets itself', () {
      rememberDefines([
        '--dart-define=FLAG=true',
        '--dart-define=PATROL_ANDROID_APP_NAME=My Application',
      ]);
      const line = 'My Application: true';
      expect(redactOutputLine(line), line);
    });

    test('leaves PATROL_LOG lines as they are', () {
      const line = 'PATROL_LOG {"name":"app reads DART_DEFINES=x"}';
      expect(redactOutputLine(line), line);
    });
  });
}
