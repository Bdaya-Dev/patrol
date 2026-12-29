// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dispose_scope/dispose_scope.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/base/redact.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/ios/ios_test_backend.dart';
import 'package:patrol_cli_plus/src/runner/flutter_command.dart';
import 'package:patrol_cli_plus/src/web/web_test_backend.dart';
import 'package:test/test.dart';

import '../src/mocks.dart';
import '../src/self_signed_certificate.dart';

const _webDevice = Device(
  name: 'Chrome',
  id: 'chrome',
  targetPlatform: TargetPlatform.web,
  real: false,
);

const _options = WebAppOptions(
  flutter: FlutterAppOptions(
    command: FlutterCommand('flutter'),
    target: 'patrol_test/app_test.dart',
    buildMode: BuildMode.debug,
    flavor: null,
    buildName: null,
    buildNumber: null,
    dartDefines: {},
    dartDefineFromFilePaths: [],
  ),
);

void main() {
  group('checkStoragePartitioningSupport', () {
    late Directory webRunner;

    setUp(() {
      webRunner = Directory.systemTemp.createTempSync('web_runner');
      addTearDown(() => webRunner.deleteSync(recursive: true));
    });

    test('refuses a patrol_plus whose web_runner would ignore the option', () {
      expect(
        () => WebTestBackend.checkStoragePartitioningSupport(webRunner.path),
        throwsA(
          isA<ToolExit>().having(
            (e) => e.message,
            'message',
            contains('--web-storage-partitioning'),
          ),
        ),
      );
    });

    test('accepts a web_runner that implements it', () {
      File(
        '${webRunner.path}/tests/storagePartitioning.ts',
      ).createSync(recursive: true);

      WebTestBackend.checkStoragePartitioningSupport(webRunner.path);
    });
  });

  setUpAll(() => registerFallbackValue(ProcessSignal.sigterm));

  group('WebTestBackend.execute', () {
    late DisposeScope parentDisposeScope;
    late MockProcessManager processManager;
    late MockProcess flutterProcess;
    late Completer<int> flutterExitCode;
    late MockLogger logger;
    late WebTestBackend webTestBackend;

    setUp(() {
      parentDisposeScope = DisposeScope();
      processManager = MockProcessManager();
      flutterExitCode = Completer<int>();
      flutterProcess = _killableProcess(flutterExitCode);
      logger = MockLogger();
      when(() => logger.info(any())).thenReturn(null);
      when(() => logger.detail(any())).thenReturn(null);

      when(
        () => processManager.start(any()),
      ).thenAnswer((_) async => flutterProcess);

      webTestBackend = WebTestBackend(
        processManager: processManager,
        parentDisposeScope: parentDisposeScope,
        logger: logger,
      );
    });

    test(
      'stops the Flutter web server when interrupted while it builds',
      () async {
        final execution = webTestBackend.execute(_options, _webDevice);
        await untilCalled(() => processManager.start(any()));

        await parentDisposeScope.dispose();

        await expectLater(execution, throwsA(isA<ToolInterrupted>()));
        verify(() => flutterProcess.kill(any())).called(greaterThan(0));
        verify(() => processManager.start(any())).called(1);
      },
    );

    test('develop stops the Flutter web server when interrupted', () async {
      final output = StreamController<List<int>>();
      addTearDown(output.close);
      when(() => flutterProcess.stdout).thenAnswer((_) => output.stream);
      final execution = webTestBackend.develop(
        MockFlutterTool(),
        _options,
        _webDevice,
        stdin: const Stream.empty(),
      );
      final ended = expectLater(execution, throwsA(anything));
      await untilCalled(() => processManager.start(any()));
      await pumpEventQueue();

      await parentDisposeScope.dispose();

      verify(() => flutterProcess.kill(any())).called(greaterThan(0));
      await output.close();
      await ended;
    });

    test('does not start the Flutter web server when interrupted before '
        'execution', () async {
      await parentDisposeScope.dispose();

      await expectLater(
        webTestBackend.execute(_options, _webDevice),
        throwsA(isA<ToolInterrupted>()),
      );
      verifyNever(() => processManager.start(any()));
    });

    test('prints the Flutter output when the app does not compile', () async {
      // The compiler output arrives after the exit code, as it can in a real
      // process.
      final stderr = StreamController<List<int>>();
      when(() => flutterProcess.stderr).thenAnswer((_) => stderr.stream);
      final execution = webTestBackend.execute(_options, _webDevice);
      final failure = expectLater(
        execution,
        throwsA(contains('Flutter process exited unexpectedly with code 1')),
      );
      await untilCalled(() => processManager.start(any()));

      flutterExitCode.complete(1);
      await pumpEventQueue();
      stderr.add(utf8.encode("lib/main.dart:3:1: Error: Expected ';'.\n"));
      await stderr.close();

      await failure;
      verify(
        () => logger.err(any(that: contains("Error: Expected ';'."))),
      ).called(1);
    });

    test('hides Dart define values in the printed Flutter output', () async {
      // As `flutter run --verbose` prints a value with a space and a line
      // break.
      final output = [
        '[   +8 ms] dartaotruntime -DFILE_KEY=first-secret one',
        '           second-secret -DAPI_KEY=third-secret --output-dill a.dill',
        "[ +258 ms] Error reading '-DFILE_KEY=first-secret%0Asecond-secret'",
        '[   +1 ms] run --dart-define=API_KEY=third-secret',
        '[   +1 ms] assemble -dDartDefines=dGhpcmQtc2VjcmV0',
        "lib/main.dart:3:1: Error: Expected ';'.",
      ];
      when(
        () => flutterProcess.stdout,
      ).thenAnswer((_) => Stream.value(utf8.encode(output.join('\n'))));
      final execution = webTestBackend.execute(_options, _webDevice);
      final failure = expectLater(execution, throwsA(anything));
      await untilCalled(() => processManager.start(any()));

      flutterExitCode.complete(1);

      await failure;
      final printed =
          verify(() => logger.err(captureAny())).captured.single as String;
      expect(printed, isNot(contains('secret')));
      expect(printed, isNot(contains('dGhpcmQtc2VjcmV0')));
      expect(printed, contains('-DFILE_KEY=***'));
      expect(printed, contains('--dart-define=API_KEY=***'));
      expect(printed, contains("Error: Expected ';'."));
      final logged = verify(
        () => logger.detail(captureAny()),
      ).captured.join('\n');
      expect(logged, contains('Flutter: '));
      expect(logged, isNot(contains('secret')));
      expect(logged, isNot(contains('dGhpcmQtc2VjcmV0')));
    });

    test('hides Dart define values in the Flutter error output', () async {
      when(() => flutterProcess.stderr).thenAnswer(
        (_) => Stream.value(
          utf8.encode('Failed to bind --dart-define=API_KEY=secret'),
        ),
      );

      await expectLater(
        webTestBackend.execute(_options, _webDevice),
        throwsA(allOf(contains('API_KEY=***'), isNot(contains('secret')))),
      );
      final logged = verify(
        () => logger.detail(captureAny()),
      ).captured.join('\n');
      expect(logged, contains('Flutter stderr: '));
      expect(logged, isNot(contains('secret')));
    });

    test('hides Dart define values when the web build fails', () async {
      when(() => processManager.run(any())).thenAnswer(
        (_) async =>
            ProcessResult(0, 1, '', 'bad --dart-define=API_KEY=secret'),
      );

      await expectLater(
        webTestBackend.build(_options),
        throwsA(
          isA<ProcessException>().having(
            (e) => e.message,
            'message',
            allOf(contains('API_KEY=***'), isNot(contains('secret'))),
          ),
        ),
      );
    });

    test('keeps output that only looks like a define', () {
      final redact = flutterOutputRedactor();
      const lines = [
        'run --dart-define-from-file=defines.json',
        'Built with non-Dart-Defined=1',
        '    indented line of a stack trace',
      ];
      expect(lines.map(redact), lines);
    });

    test('fails when Flutter exits with code 0 before serving', () async {
      final execution = webTestBackend.execute(_options, _webDevice);
      await untilCalled(() => processManager.start(any()));

      flutterExitCode.complete(0);

      await expectLater(
        execution,
        throwsA(contains('Flutter process exited unexpectedly with code 0')),
      );
    });
  });

  group('playwrightUnsupportedPlatformHint', () {
    test('suggests an update and the matching override on Ubuntu', () {
      final hint = WebTestBackend.playwrightUnsupportedPlatformHint(
        'Error: ERROR: Playwright does not support chromium on '
        'ubuntu26.04-arm64\n    at Registry._installExecutables',
      );

      expect(hint, contains('cannot install Chromium on ubuntu26.04-arm64'));
      expect(hint, contains('Update the patrol package'));
      expect(
        hint,
        contains('PLAYWRIGHT_HOST_PLATFORM_OVERRIDE=ubuntu24.04-arm64'),
      );
    });

    test('says the OS is too old on Ubuntu older than 20.04', () {
      final hint = WebTestBackend.playwrightUnsupportedPlatformHint(
        'Playwright does not support chromium on ubuntu18.04-x64',
      );

      expect(hint, contains('too old'));
      expect(hint, isNot(contains('Update the patrol package')));
      expect(hint, isNot(contains('PLAYWRIGHT_HOST_PLATFORM_OVERRIDE')));
    });

    test('suggests only an update on other platforms', () {
      final hint = WebTestBackend.playwrightUnsupportedPlatformHint(
        'Playwright does not support chromium on <unknown>',
      );

      expect(hint, contains('Update the patrol package'));
      expect(hint, isNot(contains('PLAYWRIGHT_HOST_PLATFORM_OVERRIDE')));
    });

    test('returns null for an unrelated failure', () {
      expect(
        WebTestBackend.playwrightUnsupportedPlatformHint('ECONNRESET'),
        isNull,
      );
    });
  });

  group('WebTestBackend.execute in the Playwright phase', () {
    late DisposeScope parentDisposeScope;
    late MockProcessManager processManager;
    late MockLogger logger;
    late MockProcess playwrightProcess;
    late Completer<int> playwrightExitCode;
    late Directory projectDir;
    late WebTestBackend webTestBackend;

    /// A project whose package config resolves `patrol_plus` to a web_runner with
    /// the files the backend requires.
    Directory createProject() {
      final dir = Directory.systemTemp.createTempSync('patrol_web_test_');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final file in [
        'package.json',
        'playwright.config.ts',
        'tests/test.spec.ts',
        'tests/develop.ts',
        'tests/smokeTest.spec.ts',
      ]) {
        File('${dir.path}/patrol/web_runner/$file').createSync(recursive: true);
      }
      File('${dir.path}/.dart_tool/package_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'configVersion': 2,
            'packages': [
              {
                'name': 'patrol_plus',
                'rootUri': Directory('${dir.path}/patrol').uri.toString(),
                'packageUri': 'lib/',
              },
            ],
          }),
        );
      return dir;
    }

    Future<void> execute({String? resultsJsonPath}) => IOOverrides.runZoned(
      () => webTestBackend.execute(
        _options,
        _webDevice,
        resultsJsonPath: resultsJsonPath,
      ),
      getCurrentDirectory: () => projectDir,
    );

    Future<Process> startPlaywright() => processManager.start(
      any(that: contains('playwright')),
      workingDirectory: any(named: 'workingDirectory'),
      environment: any(named: 'environment'),
      runInShell: any(named: 'runInShell'),
    );

    setUp(() {
      parentDisposeScope = DisposeScope();
      processManager = MockProcessManager();
      logger = MockLogger();
      when(() => logger.info(any())).thenReturn(null);
      when(() => logger.detail(any())).thenReturn(null);
      when(() => logger.warn(any())).thenReturn(null);
      projectDir = createProject();

      final flutterProcess = _killableProcess(
        Completer<int>(),
        stdout: 'lib/main.dart is being served at http://localhost:8080\n',
      );
      when(
        () => processManager.start(any(that: contains('web-server'))),
      ).thenAnswer((_) async => flutterProcess);
      when(
        () => processManager.run(
          any(),
          workingDirectory: any(named: 'workingDirectory'),
          runInShell: any(named: 'runInShell'),
        ),
      ).thenAnswer((_) async => ProcessResult(0, 0, '', ''));

      playwrightExitCode = Completer<int>();
      playwrightProcess = _killableProcess(playwrightExitCode);

      webTestBackend = _ReadyWebTestBackend(
        processManager: processManager,
        parentDisposeScope: parentDisposeScope,
        logger: logger,
      );
    });

    test(
      'kills Playwright and reports the interrupt after the summary',
      () async {
        when(startPlaywright).thenAnswer((_) async => playwrightProcess);
        final execution = execute();
        await untilCalled(() => playwrightProcess.exitCode);
        final interrupted = expectLater(
          execution,
          throwsA(isA<ToolInterrupted>()),
        );

        await parentDisposeScope.dispose();

        await interrupted;
        verify(() => playwrightProcess.kill(any())).called(1);
        verify(
          () => logger.info(any(that: contains('Test summary:'))),
        ).called(1);
      },
    );

    test('fails when the results JSON cannot be written', () async {
      when(startPlaywright).thenAnswer((_) async => playwrightProcess);
      // A directory where the file should go.
      final execution = execute(resultsJsonPath: projectDir.path);
      await untilCalled(() => playwrightProcess.exitCode);
      final failed = expectLater(
        execution.timeout(const Duration(seconds: 10)),
        throwsA(
          isA<ToolExit>().having(
            (e) => e.message,
            'message',
            contains('--results-json'),
          ),
        ),
      );

      playwrightExitCode.complete(0);

      await failed;
      // The results are still printed.
      verify(() => logger.info(any(that: contains('Total: ')))).called(1);
    });

    /// A PATROL_LOG line for [name], as the browser console prints it.
    String testLog(String name, String status) =>
        'PATROL_LOG ${jsonEncode({'type': 'test', 'name': name, 'status': status, 'timestamp': '2026-01-01T00:00:00.000'})}\n';

    /// Runs Playwright: every test logs that it passed, and the report it
    /// leaves is [report], if any. Returns the `--results-json` document.
    Future<Object?> resultsJson({String? report, int exitCode = 1}) async {
      const names = ['app passes', 'app gate fails after pass', 'app flaky'];
      // One chunk per line, which is what the log reader expects.
      when(() => playwrightProcess.stdout).thenAnswer(
        (_) => Stream.fromIterable([
          for (final name in names) ...[
            utf8.encode(testLog(name, 'start')),
            utf8.encode(testLog(name, 'success')),
          ],
        ]),
      );
      when(startPlaywright).thenAnswer((_) async {
        if (report != null) {
          File('${projectDir.path}/playwright-report/$internalResultsFilename')
            ..createSync(recursive: true)
            ..writeAsStringSync(report);
        }
        return playwrightProcess;
      });
      final path = '${projectDir.path}/results.json';

      final execution = execute(resultsJsonPath: path);
      await untilCalled(() => playwrightProcess.exitCode);
      final done = execution.then<void>((_) {}, onError: (Object _) {});
      // Let the log reader take in the output before Playwright exits.
      await pumpEventQueue();
      playwrightExitCode.complete(exitCode);
      await done;

      return jsonDecode(File(path).readAsStringSync());
    }

    Map<String, Object> passedInLog() => {
      'schema': 'patrol.test_results/1',
      'total': 3,
      'passed': 3,
      'failed': 0,
      'skipped': 0,
      'unfinished': 0,
      'tests': [
        {'name': 'app passes', 'status': 'passed'},
        {'name': 'app gate fails after pass', 'status': 'passed'},
        {'name': 'app flaky', 'status': 'passed'},
      ],
      'source': 'patrol-log',
    };

    test(
      "writes Playwright's outcome of each test to the results JSON",
      () async {
        final report = File(
          'test/web/fixtures/playwright_results.json',
        ).readAsStringSync();

        expect(await resultsJson(report: report), {
          'schema': 'patrol.test_results/1',
          'total': 7,
          'passed': 2,
          'failed': 1,
          'skipped': 2,
          'unfinished': 2,
          'tests': [
            {'name': 'app passes', 'status': 'passed'},
            {'name': 'app gate fails after pass', 'status': 'failed'},
            {'name': 'app flaky', 'status': 'passed'},
            {'name': 'app static skip', 'status': 'skipped'},
            {'name': 'app runtime skip', 'status': 'skipped'},
            {'name': 'app slow', 'status': 'unfinished'},
            {'name': 'app never reached', 'status': 'unfinished'},
          ],
          'source': 'playwright',
        });
      },
    );

    test('fails a run without a report when a test never finished, also with '
        'exit code 0', () async {
      when(() => playwrightProcess.stdout).thenAnswer(
        (_) => Stream.value(utf8.encode(testLog('app cut off', 'start'))),
      );
      when(startPlaywright).thenAnswer((_) async => playwrightProcess);

      final execution = execute();
      await untilCalled(() => playwrightProcess.exitCode);
      final failed = expectLater(
        execution,
        throwsA(predicate<Object>((e) => '$e'.contains('never finished'))),
      );
      await pumpEventQueue();
      playwrightExitCode.complete(0);

      await failed;
    });

    test(
      'leaves the empty-shard placeholder out of the results JSON',
      () async {
        final report = jsonEncode({
          'stats': {'expected': 1},
          'suites': [
            {
              'specs': [
                {
                  'title': 'patrol: no tests assigned to this shard',
                  'tests': [
                    {'status': 'expected', 'expectedStatus': 'passed'},
                  ],
                },
              ],
            },
          ],
        });

        expect(
          await resultsJson(report: report, exitCode: 0),
          containsPair('total', 0),
        );
      },
    );

    test('writes the logged outcomes when Playwright left no report', () async {
      expect(await resultsJson(), passedInLog());
    });

    test('does not read the report of an earlier run', () async {
      File('${projectDir.path}/playwright-report/$internalResultsFilename')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          File('test/web/fixtures/playwright_results.json').readAsStringSync(),
        );

      expect(await resultsJson(), passedInLog());
    });

    test('kills Playwright when interrupted while it starts', () async {
      final playwrightStarted = Completer<Process>();
      when(startPlaywright).thenAnswer((_) => playwrightStarted.future);
      final execution = execute();
      await untilCalled(startPlaywright);

      await parentDisposeScope.dispose();
      playwrightStarted.complete(playwrightProcess);

      await expectLater(execution, throwsA(isA<ToolInterrupted>()));
      verify(() => playwrightProcess.kill(any())).called(1);
    });
  });

  group('extractWebServerUrl', () {
    test('returns the http URL of the web server', () {
      const line = 'lib/main.dart is being served at http://localhost:62133';
      expect(
        WebTestBackend.extractWebServerUrl(line),
        'http://localhost:62133',
      );
    });

    test('returns the https URL when the web server serves TLS', () {
      const line =
          '/project/test_bundle.dart is being served at https://localhost:8443';
      expect(
        WebTestBackend.extractWebServerUrl(line),
        'https://localhost:8443',
      );
    });

    test('returns null for a line without a URL', () {
      const line = 'Launching test_bundle.dart on Web Server in debug mode...';
      expect(WebTestBackend.extractWebServerUrl(line), isNull);
    });

    test('returns null for the DevTools websocket URL', () {
      const line =
          '[CHROME]: DevTools listening on '
          'ws://127.0.0.1:38861/devtools/browser/431953d3-ef67-428f-9321';
      expect(WebTestBackend.extractWebServerUrl(line), isNull);
    });
  });

  group('verifyServerReady', () {
    late MockLogger logger;
    late WebTestBackend backend;

    /// Starts a server on 127.0.0.1 that responds with 200, or redirects
    /// requests for `/` to the URI that [redirect] returns for them. With
    /// [secure], it serves https with a self-signed certificate.
    Future<HttpServer> startServer({
      bool secure = false,
      Uri Function(Uri requestedUri)? redirect,
    }) async {
      final server = secure
          ? await HttpServer.bindSecure(
              InternetAddress.loopbackIPv4,
              0,
              selfSignedSecurityContext(),
            )
          : await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) {
        if (redirect != null && request.uri.path == '/') {
          request.response.redirect(redirect(request.requestedUri));
        } else {
          request.response.close();
        }
      });
      return server;
    }

    setUp(() {
      logger = MockLogger();
      backend = WebTestBackend(
        processManager: MockProcessManager(),
        parentDisposeScope: DisposeScope(),
        logger: logger,
      );
    });

    /// Fails unless the check failed on the TLS handshake, so that any other
    /// error (e.g. `localhost` not reaching the server) can't pass for it.
    void expectCertificateRejected() => verify(
      () => logger.detail(any(that: contains('HandshakeException'))),
    ).called(1);

    test('returns true for a responding http server', () async {
      final server = await startServer();

      expect(
        await backend.verifyServerReady('http://127.0.0.1:${server.port}'),
        isTrue,
      );
    });

    test(
      'accepts the self-signed certificate of the https server it checks',
      () async {
        final server = await startServer(secure: true);

        expect(
          await backend.verifyServerReady('https://127.0.0.1:${server.port}'),
          isTrue,
        );
      },
    );

    test('follows a redirect to the same host and port', () async {
      final server = await startServer(
        secure: true,
        redirect: (uri) => uri.replace(path: '/redirected'),
      );

      expect(
        await backend.verifyServerReady('https://127.0.0.1:${server.port}'),
        isTrue,
      );
    });

    test(
      'rejects a self-signed certificate after a redirect to another host',
      () async {
        // The same server, reached as localhost instead of 127.0.0.1.
        final server = await startServer(
          secure: true,
          redirect: (uri) =>
              uri.replace(host: 'localhost', path: '/redirected'),
        );

        expect(
          await backend.verifyServerReady('https://127.0.0.1:${server.port}'),
          isFalse,
        );
        expectCertificateRejected();
      },
    );

    test(
      'rejects a self-signed certificate after a redirect to another port',
      () async {
        final otherServer = await startServer(secure: true);
        final server = await startServer(
          secure: true,
          redirect: (uri) => uri.replace(port: otherServer.port),
        );

        expect(
          await backend.verifyServerReady('https://127.0.0.1:${server.port}'),
          isFalse,
        );
        expectCertificateRejected();
      },
    );
  });

  // A `group` in the spec file nests its tests one level down.
  test('parsePlaywrightRunResult reads the tests of nested suites', () {
    final result = parsePlaywrightRunResult(
      jsonEncode({
        'stats': {'expected': 1},
        'suites': [
          {
            'suites': [
              {
                'specs': [
                  {
                    'title': 'a_test nested',
                    'tests': [
                      {'status': 'expected', 'expectedStatus': 'passed'},
                    ],
                  },
                ],
              },
            ],
          },
        ],
      }),
    );

    expect(result!.tests!.single.name, 'a_test nested');
  });
}

MockProcess _killableProcess(Completer<int> exitCode, {String? stdout}) {
  final process = MockProcess();
  when(() => process.stdout).thenAnswer(
    (_) => stdout == null
        ? const Stream.empty()
        : Stream<List<int>>.value(utf8.encode(stdout)),
  );
  when(() => process.stderr).thenAnswer((_) => const Stream.empty());
  when(() => process.exitCode).thenAnswer((_) => exitCode.future);
  when(() => process.kill(any())).thenAnswer((invocation) {
    final signal = invocation.positionalArguments.first as ProcessSignal;
    if (!exitCode.isCompleted) {
      exitCode.complete(-signal.signalNumber);
    }
    return true;
  });
  return process;
}

class _ReadyWebTestBackend extends WebTestBackend {
  _ReadyWebTestBackend({
    required super.processManager,
    required super.parentDisposeScope,
    required super.logger,
  });

  @override
  Future<bool> verifyServerReady(String url, {String? tlsCertPath}) =>
      Future.value(true);
}
