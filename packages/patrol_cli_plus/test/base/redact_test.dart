import 'dart:io';

import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/base/process.dart';
import 'package:patrol_cli_plus/src/base/redact.dart';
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
}
