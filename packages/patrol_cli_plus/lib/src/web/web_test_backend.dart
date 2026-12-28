// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io' as io;
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/local.dart';
import 'package:meta/meta.dart';
import 'package:package_config/package_config.dart';
import 'package:path/path.dart' as p;
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/base/process.dart';
import 'package:patrol_cli_plus/src/coverage/vm_connection_details.dart';
import 'package:patrol_cli_plus/src/crossplatform/app_options.dart';
import 'package:patrol_cli_plus/src/crossplatform/flutter_tool.dart';
import 'package:patrol_cli_plus/src/devices.dart';
import 'package:patrol_cli_plus/src/test_results_json.dart';
import 'package:patrol_log_plus/patrol_log.dart';
import 'package:patrol_log_plus/patrol_log_reader.dart';
import 'package:process/process.dart';

const _kDefaultWebServerTimeoutSeconds = 120;
const _maxFlutterOutputLines = 60;

/// Resolves a `--web-auth-state-file`/`--web-auth-flow-module` path against
/// [Directory.current] (the invocation directory, i.e. the Flutter/patrol
/// project root) when it isn't already absolute. Without this, a relative
/// path like `.patrol_auth_state.json` or `patrol_test/ci/foo.ts` would be
/// forwarded verbatim to the Node/Playwright runner process, which resolves
/// it relative to the runner's OWN working directory (`web_runner/`), not
/// the caller's project root — silently reading/writing/importing the wrong
/// file.
String _resolveRelativeToCwd(String path) {
  return p.isAbsolute(path) ? path : p.join(Directory.current.path, path);
}

/// Resolves `--web-results-dir`/`--web-report-dir` the same way as
/// [_resolveRelativeToCwd]: a relative value must land inside the invoking
/// project, not inside Playwright's own cwd (`web_runner/`). Extracted (and
/// made public to this file's tests via [resolveTestResultsDir] /
/// [resolveTestReportDir]) because the previous shape --
/// `options.resultsDir ?? '${Directory.current.path}/test-results'` -- only
/// ever anchored the DEFAULT to the invoking cwd; a caller-supplied relative
/// value was forwarded to Playwright verbatim.
@visibleForTesting
String resolveTestResultsDir(WebAppOptions options) {
  return options.resultsDir != null
      ? _resolveRelativeToCwd(options.resultsDir!)
      : '${Directory.current.path}/test-results';
}

@visibleForTesting
String resolveTestReportDir(WebAppOptions options) {
  return options.reportDir != null
      ? stripTrailingSeparators(_resolveRelativeToCwd(options.reportDir!))
      : '${Directory.current.path}/playwright-report';
}

/// [path] without trailing `/` or `\` separators, except that a root (`/`,
/// `C:\`) is left alone. The CLI may run on Windows while a path uses either
/// separator, so both are stripped whatever the host. `--web-report-dir /ci/report/` must give
/// `/ci/report`, or [machineReportsDirFor] would put the machine reports
/// inside the html report folder.
@visibleForTesting
String stripTrailingSeparators(String path) {
  final stripped = path.replaceFirst(RegExp(r'[/\\]+$'), '');
  if (stripped.isEmpty || RegExp(r'^[A-Za-z]:$').hasMatch(stripped)) {
    return path;
  }
  return stripped;
}

/// Where the json and junit reporters write, mirroring
/// `machineReportsDirFor` in `web_runner/tests/reporterConfig.ts`: a sibling
/// of the html report folder, because the html reporter wipes its own folder
/// when it finishes.
@visibleForTesting
String machineReportsDirFor(String reportDir) =>
    '${stripTrailingSeparators(reportDir)}-machine-reports';

/// The commands `_ensureNodeDependencies` runs, in order.
///
/// `npm install` is skipped when [npmDependenciesUpToDate]. `npx playwright
/// install chromium` always runs: it returns at once when the browser is
/// already installed, and the browser lives outside `web_runner/` (in
/// `ms-playwright` or `PLAYWRIGHT_BROWSERS_PATH`), so an up-to-date
/// `node_modules` says nothing about it. A restored pub cache on a fresh CI
/// runner has the first without the second.
@visibleForTesting
List<List<String>> nodeSetupCommands({required bool npmDependenciesUpToDate}) =>
    [
      if (!npmDependenciesUpToDate) ['npm', 'install'],
      ['npx', 'playwright', 'install', 'chromium'],
    ];

/// The `flutter run` command line that serves the app under test.
///
/// Extracted from [WebTestBackend] so the flag set can be asserted without
/// starting a process. The list was previously built inline inside the method
/// that spawns Flutter, so no test could reach it -- which is how an http-only
/// server URL scan and a missing `--web-hostname` both went unnoticed.
@visibleForTesting
List<String> buildFlutterWebRunArgs(
  WebAppOptions options, {
  required bool useChrome,
  required bool develop,
  required bool coverageEnabled,
}) {
  final certPath = options.webTlsCertPath;
  final certKeyPath = options.webTlsCertKeyPath;
  if ((certPath == null) != (certKeyPath == null)) {
    // Flutter rejects a half-pair on its own: `flutter run` routes both flags
    // through `HttpsConfig.parse`, which throws. Validating here buys the
    // failure before a process is spawned, and a message that names the option
    // the caller actually set rather than Flutter's flag spelling.
    throw ArgumentError(
      'webTlsCertPath and webTlsCertKeyPath must be set together; got '
      'cert=$certPath key=$certKeyPath.',
    );
  }

  return [
    options.flutter.command.executable,
    ...options.flutter.command.arguments,
    'run',
    '-d',
    if (useChrome) 'chrome' else 'web-server',
    ...(develop || coverageEnabled) ? ['--verbose'] : [],
    if (coverageEnabled && !develop) '--web-browser-flag=--headless=new',
    if (options.webPort != null) '--web-port=${options.webPort}',
    if (options.webHostname != null) '--web-hostname=${options.webHostname}',
    if (certPath != null) '--web-tls-cert-path=$certPath',
    if (certKeyPath != null) '--web-tls-cert-key-path=$certKeyPath',
    '--target=${options.flutter.target}',
    '--${options.flutter.buildMode.name}',
    // Note: --flavor is not supported for web, so we don't include it
    ...options.flutter.dartDefines.entries.map(
      (e) => '--dart-define=${e.key}=${e.value}',
    ),
    ...options.flutter.dartDefineFromFilePaths.map(
      (e) => '--dart-define-from-file=$e',
    ),
  ];
}

/// The server URL Flutter announces on stdout, or null for any other line.
///
/// Matches https as well as http. It previously matched `http://` only, so
/// enabling TLS would have left this scan blind: the completer never fires,
/// and the run hangs to the server timeout instead of failing -- a worse
/// outcome than the http-only server it replaced.
///
/// `ws://` is excluded deliberately; the DevTools notice arrives on the same
/// stream and is not the app server.
@visibleForTesting
String? parseWebServerUrl(String line) =>
    RegExp(r'https?://[^/\s]+:\d+').firstMatch(line)?.group(0);

/// The app URL Flutter's verbose output announces when launching the browser,
/// as in `Launching Chromium (url = https://rp.oidc.test:22433, id = chrome)`.
///
/// Matches https as well as http, for the same reason as [parseWebServerUrl]:
/// Flutter builds this URL with the https scheme once TLS is configured
/// (`web_asset_server.dart` picks the scheme from the https config), so an
/// http-only pattern silently captures nothing and leaves the base URL unset.
@visibleForTesting
String? parseLaunchingBaseUrl(String line) =>
    RegExp(r'url = (https?://[^,\s]+)').firstMatch(line)?.group(1);

/// Trust configuration for the Dart-side web-server readiness probe.
///
/// Returns null when no certificate was supplied, leaving the default trust
/// store in place.
///
/// The probe is an [HttpClient], and its trust store is entirely separate from
/// the browser's -- `--web-browser-args`, and Chromium's
/// `--ignore-certificate-errors` with it, do not reach it. A self-signed
/// development certificate therefore fails the probe while the browser is
/// perfectly happy with it:
///
///     Server verification failed: HandshakeException: Handshake error in
///     client (OS Error: CERTIFICATE_VERIFY_FAILED: self signed certificate)
///
/// So the supplied certificate is added as a trusted root, rather than
/// verification being switched off. The probe stays a real check: a server
/// presenting some OTHER certificate still fails it. `withTrustedRoots` is kept
/// on so this is additive to the public roots.
@visibleForTesting
SecurityContext? webProbeSecurityContext(String? certPath) {
  if (certPath == null) {
    return null;
  }
  return SecurityContext(withTrustedRoots: true)
    ..setTrustedCertificates(certPath);
}

/// The filename Playwright's always-on internal JSON reporter writes inside
/// `PATROL_TEST_REPORT_DIR` — must match `INTERNAL_RESULTS_FILENAME` in
/// `playwright.config.ts` exactly; this is the two sides of the same
/// contract, kept in sync by hand since one is TS and the other Dart.
@visibleForTesting
const internalResultsFilename = 'patrol-internal-results.json';

/// The placeholder `tests/test.spec.ts` registers for a shard that has no
/// tests. It isn't a test of the app, so `--results-json` leaves it out.
const _noTestsInShardTitle = 'patrol: no tests assigned to this shard';

/// Ground-truth pass/fail/skip counts for one `npx playwright test` run,
/// read from Playwright's own JSON reporter output (see
/// `INTERNAL_RESULTS_FILENAME` / `internalResultsReporter` in
/// `playwright.config.ts`) rather than derived from `PATROL_LOG` parsing.
///
/// Fixes https://github.com/Bdaya-Dev/patrol/issues/61: a harness-level
/// failure — e.g. the F-B error gate throwing from fixture teardown AFTER
/// the Dart test body already logged a `PATROL_LOG` success entry — never
/// produces its own `PATROL_LOG` entry, so `PatrolLogReader`'s counts stay
/// green (`Successful: N / Failed: 0`) under a run Playwright itself marked
/// failed and exited 1 on. Playwright's own `stats.unexpected` always
/// reflects fixture-teardown failures correctly (confirmed live:
/// a body that completes cleanly, logging success, followed by a throwing
/// `afterEach`, reports `unexpected: 1`), because it counts what Playwright
/// itself decided about each test, not what any logging channel claims.
@visibleForTesting
class PlaywrightRunResult {
  const PlaywrightRunResult({
    required this.expected,
    required this.unexpected,
    required this.flaky,
    required this.skipped,
    this.tests,
  });

  /// Each test and its outcome, for `--results-json`. The name is Playwright's
  /// title of the test, which `tests/test.spec.ts` sets to the full Dart test
  /// name. Null when the report doesn't list its tests in the expected shape.
  final List<({String name, TestResultStatus status})>? tests;

  /// Tests that passed and were expected to (Playwright's `stats.expected`).
  final int expected;

  /// Tests that failed and were NOT expected to (Playwright's
  /// `stats.unexpected`) — the real failure count; see this class's doc
  /// comment for why this is the ground truth `PATROL_LOG` alone is not.
  final int unexpected;

  /// Tests that failed at least once but passed on retry
  /// (Playwright's `stats.flaky`).
  final int flaky;

  /// Tests Playwright skipped (`stats.skipped`).
  final int skipped;

  int get total => expected + unexpected + flaky + skipped;

  /// Counted as successful: a flaky test DID pass in the end.
  int get successful => expected + flaky;

  int get failed => unexpected;

  /// True when Playwright reported no tests of any kind. A genuinely empty
  /// or misconfigured target must fail loudly, not print a cheerful
  /// "Total: 0" and let the run exit 0 — same principle #61 is about, one
  /// level up: an absence of signal must never read as success.
  bool get ranNoTests => total == 0;

  bool get hasFailures => unexpected > 0;
}

/// Parses [jsonContent] (the contents of the internal JSON reporter's output
/// file) into a [PlaywrightRunResult]. Returns null on any malformed input
/// (missing/unparseable `stats`) rather than throwing — a caller falls back
/// to the pre-existing `PatrolLogReader`-derived behaviour when this returns
/// null, which only happens if Playwright itself crashed before any
/// reporter could flush (a strictly worse failure than the one #61 is
/// about, and one the fallback still reports on via the exit code).
@visibleForTesting
PlaywrightRunResult? parsePlaywrightRunResult(String jsonContent) {
  try {
    final decoded = jsonDecode(jsonContent);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    final stats = decoded['stats'];
    if (stats is! Map<String, dynamic>) {
      return null;
    }
    return PlaywrightRunResult(
      expected: stats['expected'] as int? ?? 0,
      unexpected: stats['unexpected'] as int? ?? 0,
      flaky: stats['flaky'] as int? ?? 0,
      skipped: stats['skipped'] as int? ?? 0,
      tests: _parsePlaywrightTests(decoded['suites']),
    );
  } catch (_) {
    return null;
  }
}

/// The tests under the report's `suites`, or null when they are malformed.
List<({String name, TestResultStatus status})>? _parsePlaywrightTests(
  Object? suites,
) {
  final tests = <({String name, TestResultStatus status})>[];
  void visit(Map<String, dynamic> suite) {
    for (final spec in (suite['specs'] as List? ?? const [])) {
      final {'title': String title, 'tests': List<dynamic> runs} =
          spec as Map<String, dynamic>;
      if (title == _noTestsInShardTitle) {
        continue;
      }
      // One run per Playwright project, and the config declares none.
      for (final run in runs) {
        final {'status': String status, 'expectedStatus': String expected} =
            run as Map<String, dynamic>;
        tests.add((
          name: title,
          status: switch (status) {
            // A flaky test passed on a retry.
            'expected' || 'flaky' => TestResultStatus.passed,
            'unexpected' => TestResultStatus.failed,
            // Playwright also says `skipped` for a test that was interrupted or
            // never run. Only a test that asked to be skipped expects it.
            'skipped' when expected == 'skipped' => TestResultStatus.skipped,
            'skipped' => TestResultStatus.unfinished,
            _ => throw FormatException('Unknown test status: $status'),
          },
        ));
      }
    }
    for (final child in (suite['suites'] as List? ?? const [])) {
      visit(child as Map<String, dynamic>);
    }
  }

  try {
    for (final suite in suites! as List) {
      visit(suite as Map<String, dynamic>);
    }
  } catch (_) {
    return null;
  }
  return tests;
}

/// Reads and parses the internal results file at [path]. Null when it is
/// missing, unreadable or malformed, which sends the caller to the
/// PATROL_LOG fallback instead of leaving the run hanging on a throw.
@visibleForTesting
PlaywrightRunResult? readPlaywrightRunResult(String path) {
  final content = _readReport(path);
  return content == null ? null : parsePlaywrightRunResult(content);
}

String? _readReport(String path) {
  try {
    final file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  } on FileSystemException {
    return null;
  }
}

final _defineValue = RegExp(
  r'(--dart-define=[^=]*=|(?<![\w-])-D[^=\s]+=|DartDefines=).*',
);

/// Returns a filter for one of `flutter run`'s output streams that hides the
/// values of Dart defines, which are often API keys or client secrets. With
/// `--verbose` (used for coverage) Flutter prints them in its compiler command
/// lines. The filter returns null for a line that must not be printed.
///
/// A value may contain spaces or line breaks, so everything after the first
/// define on a line is hidden, and so are the indented lines that continue it.
@visibleForTesting
String? Function(String line) flutterOutputRedactor() {
  var insideValue = false;
  return (line) {
    if (insideValue && (line.isEmpty || line.startsWith(' '))) {
      return null;
    }
    insideValue = _defineValue.hasMatch(line);
    return line.replaceFirstMapped(_defineValue, (match) => '${match[1]}***');
  };
}

const _maxFailureMessageLines = 20;

/// Why the run in [jsonContent] (the internal JSON reporter's output) failed:
/// one entry per error raised outside any test, then one per failed test.
///
/// `PATROL_LOG` only carries failures of the Dart test body. A timeout while
/// the page is set up, or a `globalSetup` error (which leaves the run with 0
/// tests), exists only in this report, so without these messages the run
/// ended in a bare "Failed: 1" or "Total: 0". Empty for a malformed report.
@visibleForTesting
List<String> playwrightFailureMessages(String jsonContent) {
  final Object? report;
  try {
    report = jsonDecode(jsonContent);
  } on FormatException {
    return const [];
  }

  return [
    ..._errorMessages(report),
    for (final spec in _specsIn(report))
      for (final test in _maps(spec, 'tests'))
        if (test['status'] == 'unexpected')
          _describeFailedTest(spec['title'], test),
  ];
}

Iterable<Map<String, dynamic>> _maps(Object? parent, String key) {
  final value = parent is Map<String, dynamic> ? parent[key] : null;
  return value is List ? value.whereType<Map<String, dynamic>>() : const [];
}

Iterable<Map<String, dynamic>> _specsIn(Object? suite) => [
  ..._maps(suite, 'specs'),
  for (final child in _maps(suite, 'suites')) ..._specsIn(child),
];

List<String> _errorMessages(Object? parent) => [
  for (final error in _maps(parent, 'errors'))
    if (error['message'] case final String message) _tidyMessage(message),
];

String _describeFailedTest(Object? title, Map<String, dynamic> test) {
  final messages = {
    for (final result in _maps(test, 'results')) ..._errorMessages(result),
  };
  final text = messages.isEmpty
      ? 'Playwright recorded no error message.'
      : messages.join('\n');
  return '$title\n${text.split('\n').map((line) => '  $line').join('\n')}';
}

String _tidyMessage(String message) {
  final lines = message
      .replaceAll(RegExp(r'\x1b\[[0-9;]*m'), '')
      .trimRight()
      .split('\n');
  final hidden = lines.length - _maxFailureMessageLines;
  return [
    ...lines.take(_maxFailureMessageLines),
    if (hidden > 0) '... $hidden more line(s) in the report',
  ].join('\n');
}

/// The outcome of a finished `npx playwright test` run.
@visibleForTesting
class PlaywrightRunVerdict {
  const PlaywrightRunVerdict({
    required this.failure,
    required this.printPatrolLogSummary,
  });

  /// Why the run failed, or null when it passed.
  final String? failure;

  /// Whether to print the PATROL_LOG-derived summary: only in the fallback,
  /// and never in smoke mode, which has no PATROL_LOG entries.
  final bool printPatrolLogSummary;
}

/// Decides whether a Playwright run passed (#61).
///
/// With [realResult] (Playwright's own counts), a run fails on any
/// unexpected result (failed or timed out), when no test ran, or on a
/// non-zero [exitCode]. Playwright counts an interrupted or never-run test as
/// skipped, so a global timeout or Ctrl+C shows up as skipped tests plus a
/// non-zero exit; the message says so instead of reporting a bare exit code.
/// Without [realResult], the PATROL_LOG counts and the exit code decide: a
/// failed test, or one that started and never finished, fails the run.
@visibleForTesting
PlaywrightRunVerdict decidePlaywrightRun({
  required PlaywrightRunResult? realResult,
  required int exitCode,
  required int patrolLogFailedCount,
  required bool smokeMode,
  int patrolLogUnfinishedCount = 0,
}) {
  if (realResult == null) {
    return PlaywrightRunVerdict(
      failure: patrolLogFailedCount > 0
          ? 'Some tests failed.'
          : patrolLogUnfinishedCount > 0
          ? '$patrolLogUnfinishedCount test(s) started and never finished.'
                '${exitCode != 0 ? ' Playwright process exited with code $exitCode.' : ''}'
          : exitCode != 0
          ? 'Playwright process exited unexpectedly with code $exitCode'
          : null,
      printPatrolLogSummary: !smokeMode,
    );
  }
  final String? failure;
  if (realResult.hasFailures) {
    failure = '${realResult.failed} test(s) failed.';
  } else if (realResult.ranNoTests) {
    failure =
        'No tests ran (Playwright reported zero expected, unexpected, '
        'flaky, or skipped tests).';
  } else if (exitCode != 0 && realResult.skipped > 0) {
    failure =
        'Playwright exited with code $exitCode and ${realResult.skipped} '
        'test(s) did not run: they were skipped, or the run was interrupted '
        'or hit its global timeout before reaching them.';
  } else if (exitCode != 0) {
    failure = 'Playwright process exited unexpectedly with code $exitCode';
  } else {
    failure = null;
  }
  return PlaywrightRunVerdict(failure: failure, printPatrolLogSummary: false);
}

/// The summary `patrol test` prints for a run with Playwright's own counts.
@visibleForTesting
String formatPlaywrightRunSummary(
  PlaywrightRunResult result, {
  required int exitCode,
  required String reportPath,
  required Duration duration,
}) {
  // Playwright counts an interrupted or never-run test as skipped. When the
  // report lists the tests, those are named apart from the skipped ones.
  final unfinished = [
    for (final (:name, :status) in result.tests ?? const [])
      if (status == TestResultStatus.unfinished) name,
  ];
  final skipped = result.skipped - unfinished.length;
  final notRun = exitCode != 0 && result.tests == null && skipped > 0;
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  return 'Test summary:\n'
      '📝 Total: ${result.total}\n'
      '✅ Successful: ${result.successful}\n'
      '❌ Failed: ${result.failed}\n'
      '⏩ ${notRun ? 'Skipped or not run' : 'Skipped'}: $skipped\n'
      '${unfinished.isNotEmpty ? '❓ Incomplete: ${unfinished.length}\n${unfinished.map((name) => '  - $name\n').join()}' : ''}'
      '📊 Report: ${reportPath.replaceAll(' ', '%20')}\n'
      '⏱️  Duration: ${minutes > 0 ? '${minutes}m ' : ''}${seconds}s';
}

/// The Playwright spec file `execute` should run, given [options].
///
/// F-URL — deployed-URL smoke mode. When [WebAppOptions.webBaseUrl] is set,
/// the target is an already-deployed, ordinary (uninstrumented) Flutter web
/// build: the `__patrol__*` JS hooks `tests/test.spec.ts` depends on
/// (`initialise()`, `exposePatrolPlatformHandler`) were never compiled into
/// it, so running that spec against it would hang waiting for them.
/// `tests/smokeTest.spec.ts` skips that machinery entirely — see its doc
/// comment. Every other run (webBaseUrl unset) keeps using the normal,
/// Patrol-instrumented spec.
@visibleForTesting
String playwrightSpecFileFor(WebAppOptions options) =>
    options.webBaseUrl != null
    ? 'tests/smokeTest.spec.ts'
    : 'tests/test.spec.ts';

class WebTestBackend {
  WebTestBackend({
    required ProcessManager processManager,
    required DisposeScope parentDisposeScope,
    required Logger logger,
  }) : _processManager = processManager,
       _logger = logger,
       _disposeScope = DisposeScope() {
    _disposeScope.disposedBy(parentDisposeScope);
  }

  final ProcessManager _processManager;
  final Logger _logger;
  final DisposeScope _disposeScope;

  int? _webDebuggerPort;

  /// The Chrome DevTools debugger port discovered during [develop].
  int? get webDebuggerPort => _webDebuggerPort;

  final _vmConnectionController =
      StreamController<VMConnectionDetails>.broadcast();

  /// Stream of VM service connection details for coverage collection.
  Stream<VMConnectionDetails> get vmConnectionStream =>
      _vmConnectionController.stream;

  String? _capturedBaseUrl;

  Future<void> build(WebAppOptions options) async {
    _logger.detail('Building web app for testing...');

    final result = await _processManager.run(
      options.toFlutterBuildInvocation(),
    );

    if (result.exitCode != 0) {
      throw ProcessException(
        options.flutter.command.executable,
        ['build', 'web'],
        'Failed to build web app: ${result.stderr}',
        result.exitCode,
      );
    }
  }

  Future<void> buildForDevelop(WebAppOptions options) async {
    // this is just noop, because `flutter run` already builds the web app
  }

  Future<void> execute(
    WebAppOptions options,
    Device device, {
    bool showFlutterLogs = false,
    bool hideTestSteps = false,
    bool clearTestSteps = false,
    bool coverageEnabled = false,
    String webIsolation = 'context',
    String? resultsJsonPath,
  }) async {
    // F-URL — deployed-URL smoke mode (--web-base-url). There is no local
    // Flutter app to build or serve: the caller already deployed a site at
    // this URL (production or a preview channel), so skip straight to
    // Playwright, pointed at it directly. See playwrightSpecFileFor and
    // smokeTest.spec.ts for why this cannot reuse the normal flow's spec
    // file (that one depends on __patrol__ JS hooks a deployed, uninstrumented
    // build never compiled in).
    if (options.webBaseUrl case final baseUrl?) {
      _logger
        ..detail('--web-base-url set: skipping local Flutter build/serve.')
        ..info('Running Patrol web smoke tests against deployed URL: $baseUrl');

      await _runPlaywrightTests(
        baseUrl,
        options,
        showFlutterLogs: showFlutterLogs,
        hideTestSteps: hideTestSteps,
        clearTestSteps: clearTestSteps,
        webIsolation: webIsolation,
        specFile: playwrightSpecFileFor(options),
        smokeMode: true,
        resultsJsonPath: resultsJsonPath,
      );
      return;
    }

    _logger
      ..detail('Starting web test execution...')
      ..info('Building Flutter web app...');

    // V8 coverage is collected by Playwright directly — no chrome+DWDS needed.
    // Standard web-server mode works fine; PATROL_WEB_COVERAGE env var tells
    // Playwright to collect V8 JS coverage.
    _throwIfInterrupted();

    // Start Flutter web server
    final flutterProcess = await _startFlutterWebServer(
      options,
      develop: false,
    );

    try {
      _killOnDispose(flutterProcess);

      // Wait for server to be ready and get the URL
      final baseUrl = await _waitForWebServer(
        flutterProcess,
        serverTimeout: options.serverTimeout,
        tlsCertPath: options.webTlsCertPath,
      );

      // Run Playwright tests
      await _runPlaywrightTests(
        baseUrl,
        options,
        showFlutterLogs: showFlutterLogs,
        hideTestSteps: hideTestSteps,
        clearTestSteps: clearTestSteps,
        coverageEnabled: coverageEnabled,
        webIsolation: webIsolation,
        coverageDir: coverageEnabled
            ? '${Directory.current.path}/coverage'
            : null,
        resultsJsonPath: resultsJsonPath,
      );
    } catch (_) {
      _throwIfInterrupted();
      rethrow;
    } finally {
      // Clean up Flutter process gracefully
      _logger.detail('Stopping Flutter web server...');

      // Try graceful shutdown first
      flutterProcess.kill();

      // Wait a bit for graceful shutdown
      try {
        await flutterProcess.exitCode.timeout(const Duration(seconds: 5));
      } on TimeoutException {
        // Timeout occurred, force kill
        _logger.detail(
          'Graceful shutdown timed out, force killing Flutter process...',
        );
        flutterProcess.kill(ProcessSignal.sigkill);
        await flutterProcess.exitCode;
      }
    }
  }

  /// [_disposeScope] is disposed mid-run only by SIGINT.
  void _throwIfInterrupted() {
    if (_disposeScope.disposed) {
      throwToolInterrupted('web test run was interrupted');
    }
  }

  /// Kills [process] when the run is interrupted, including while [process]
  /// was starting.
  void _killOnDispose(Process process) {
    if (_disposeScope.disposed) {
      process.kill();
      _throwIfInterrupted();
    }
    process.disposedBy(_disposeScope);
  }

  Future<void> develop(
    FlutterTool flutterTool,
    WebAppOptions options,
    Device device, {
    bool showFlutterLogs = false,
    bool hideTestSteps = false,
    bool clearTestSteps = false,
    required Stream<List<int>> stdin,
  }) async {
    _logger.detail('Starting web develop execution...');

    // Start Flutter web server
    final flutterProcess = await _startFlutterWebServer(options, develop: true);

    StdinModes? previousStdinModes;
    try {
      if (io.stdin.hasTerminal) {
        previousStdinModes = flutterTool.enableInteractiveMode();
      }
    } on io.StdinException {
      // MCP or CI environments may report hasTerminal=true but fail
      // to access terminal modes. Safe to continue without interactive mode.
    }

    try {
      // Wait for server to be ready and get the URL
      final port = await _waitForWebDebugger(
        flutterProcess,
        serverTimeout: options.serverTimeout,
      );
      _webDebuggerPort = int.parse(port);

      _attachForHotRestart(flutterProcess, switch (previousStdinModes) {
        final stdinModes? => () => flutterTool.revertInteractiveMode(
          stdinModes,
        ),
        _ => null,
      }, stdin: stdin);

      // Run Playwright tests
      await _runPlaywrightDevelop(port, options);
    } finally {
      _webDebuggerPort = null;

      if (previousStdinModes != null) {
        flutterTool.revertInteractiveMode(previousStdinModes);
      }

      // Clean up Flutter process gracefully
      _logger.detail('Stopping Flutter web server...');

      // Try graceful shutdown first
      flutterProcess.kill();

      // Wait a bit for graceful shutdown
      try {
        await flutterProcess.exitCode.timeout(const Duration(seconds: 5));
      } on TimeoutException {
        // Timeout occurred, force kill
        _logger.detail(
          'Graceful shutdown timed out, force killing Flutter process...',
        );
        flutterProcess.kill(ProcessSignal.sigkill);
        await flutterProcess.exitCode;
      }
    }
  }

  Future<Process> _startFlutterWebServer(
    WebAppOptions options, {
    required bool develop,
    bool coverageEnabled = false,
  }) async {
    final useChrome = develop || coverageEnabled;
    _logger.detail(
      'Starting Flutter web server (${useChrome ? "chrome" : "web-server"})...',
    );

    final process = await _processManager.start(
      buildFlutterWebRunArgs(
        options,
        useChrome: useChrome,
        develop: develop,
        coverageEnabled: coverageEnabled,
      ),
    );

    return process;
  }

  Future<String> _waitForWebServer(
    Process flutterProcess, {
    int? serverTimeout,
    String? tlsCertPath,
  }) {
    final timeoutDuration = Duration(
      seconds: serverTimeout ?? _kDefaultWebServerTimeoutSeconds,
    );
    _logger.detail(
      'Waiting for web server to start (timeout: ${timeoutDuration.inSeconds}s)...',
    );

    final completer = Completer<String>();
    late StreamSubscription<String> stdoutSubscription;
    late StreamSubscription<String> stderrSubscription;
    final stdoutDone = Completer<void>();
    final stderrDone = Completer<void>();

    // Flutter's output is only logged with --verbose, so keep the end of it to
    // explain a server that never starts (usually a compile error).
    final recentOutput = ListQueue<String>();
    void remember(String? line) {
      if (line == null) {
        return;
      }
      recentOutput.add(line);
      if (recentOutput.length > _maxFlutterOutputLines) {
        recentOutput.removeFirst();
      }
    }

    void printRecentOutput() {
      if (recentOutput.isNotEmpty) {
        _logger.err('Flutter output:\n${recentOutput.join('\n')}');
      }
    }

    final redactStdout = flutterOutputRedactor();
    final redactStderr = flutterOutputRedactor();

    stdoutSubscription = flutterProcess.stdout
        .transform(const SystemEncoding().decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _logger.detail('Flutter: $line');
          remember(redactStdout(line));

          // [CHROME]: DevTools listening on ws://127.0.0.1:38861/devtools/browser/431953d3-ef67-428f-9321-9317256022d0
          final url = parseWebServerUrl(line);
          if (url != null && !completer.isCompleted) {
            _logger.info('Web server started at: $url');

            // Verify server is actually responding before completing
            unawaited(() async {
              try {
                final isReady = await verifyServerReady(
                  url,
                  tlsCertPath: tlsCertPath,
                );
                if (!completer.isCompleted && isReady) {
                  // IMPORTANT: Do NOT cancel subscriptions here!
                  // Cancelling stdout/stderr subscriptions causes Flutter's
                  // web server to terminate unexpectedly. Keep them active
                  // so Flutter continues serving the app.
                  completer.complete(url);
                }
              } on Object catch (error) {
                _logger.detail('Server verification failed: $error');
                // Still complete with URL, let Playwright handle retries
                if (!completer.isCompleted) {
                  unawaited(stdoutSubscription.cancel());
                  unawaited(stderrSubscription.cancel());
                  completer.complete(url);
                }
              }
            }());
          }
        }, onDone: stdoutDone.complete);

    // Listen to stderr for errors
    stderrSubscription = flutterProcess.stderr
        .transform(const SystemEncoding().decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _logger.detail('Flutter stderr: $line');
          remember(redactStderr(line));

          // Check for critical errors that would prevent server startup
          if (line.contains('FATAL') ||
              line.contains('Failed to bind') ||
              line.contains('Address already in use')) {
            if (!completer.isCompleted) {
              stdoutSubscription.cancel();
              stderrSubscription.cancel();
              completer.completeError(
                'Flutter web server failed to start: $line',
              );
            }
          }
        }, onDone: stderrDone.complete);

    // Check if process exits unexpectedly. `flutter` can exit with code 0 on
    // SIGINT.
    flutterProcess.exitCode.then((exitCode) async {
      if (completer.isCompleted) {
        return;
      }
      // The exit code can arrive before the last output does.
      await Future.wait([
        stdoutDone.future,
        stderrDone.future,
      ]).timeout(const Duration(seconds: 2), onTimeout: () => const []);
      if (!completer.isCompleted) {
        unawaited(stdoutSubscription.cancel());
        unawaited(stderrSubscription.cancel());
        printRecentOutput();
        completer.completeError(
          'Flutter process exited unexpectedly with code $exitCode',
        );
      }
    }).ignore();

    // Timeout after configured duration (default: 2 minutes)
    Timer(timeoutDuration, () {
      if (!completer.isCompleted) {
        stdoutSubscription.cancel();
        stderrSubscription.cancel();
        printRecentOutput();
        completer.completeError(
          'Timeout waiting for web server to start '
          '(after ${timeoutDuration.inSeconds}s). '
          'Consider increasing the timeout with --web-server-timeout.',
        );
      }
    });

    return completer.future;
  }

  Future<String> _waitForWebDebugger(
    Process flutterProcess, {
    int? serverTimeout,
  }) {
    final timeoutDuration = Duration(
      seconds: serverTimeout ?? _kDefaultWebServerTimeoutSeconds,
    );
    _logger.detail(
      'Waiting for debugger to start (timeout: ${timeoutDuration.inSeconds}s)...',
    );

    final completer = Completer<String>();
    late StreamSubscription<String> stdoutSubscription;
    late StreamSubscription<String> stderrSubscription;

    stdoutSubscription = flutterProcess.stdout
        .transform(const SystemEncoding().decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _logger.detail('Flutter: $line');

          // Capture VM service URI for coverage collection.
          // Web uses "is available at:" format, not "listening on".
          var vmDetails = VMConnectionDetails.tryExtractFromLogs(line);
          if (vmDetails == null) {
            final vmMatch = RegExp(
              r'is available at:\s+(http://\S+)',
            ).firstMatch(line);
            if (vmMatch != null) {
              final uri = Uri.parse(vmMatch.group(1)!);
              final auth =
                  uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? '';
              if (auth.isNotEmpty) {
                vmDetails = VMConnectionDetails(port: uri.port, auth: auth);
              }
            }
          }
          if (vmDetails != null) {
            _logger.detail('Captured VM service URI from web debugger');
            _vmConnectionController.add(vmDetails);
          }

          // Capture app base URL from verbose output:
          // "Launching Chromium (url = http://localhost:43185, ...)"
          final launchingBaseUrl = parseLaunchingBaseUrl(line);
          if (launchingBaseUrl != null && _capturedBaseUrl == null) {
            _capturedBaseUrl = launchingBaseUrl;
            _logger.detail('Captured base URL: $_capturedBaseUrl');
          }

          // [CHROME]: DevTools listening on ws://127.0.0.1:38861/devtools/browser/...
          final urlMatch = RegExp(
            r'DevTools listening on ws://[^/]+:(\d+)',
          ).firstMatch(line);

          if (urlMatch != null && !completer.isCompleted) {
            final port = urlMatch.group(1)!;
            _logger.info('Debugger started at port: $port');
            completer.complete(port);
          }
        });

    // Listen to stderr for errors
    stderrSubscription = flutterProcess.stderr
        .transform(const SystemEncoding().decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _logger.detail('Flutter stderr: $line');
        });

    // Check if process exits unexpectedly
    flutterProcess.exitCode.then((exitCode) {
      if (!completer.isCompleted && exitCode != 0) {
        stdoutSubscription.cancel();
        stderrSubscription.cancel();
        completer.completeError(
          'Flutter process exited unexpectedly with code $exitCode',
        );
      }
    }).ignore();

    // Timeout after configured duration (default: 2 minutes)
    Timer(timeoutDuration, () {
      if (!completer.isCompleted) {
        stdoutSubscription.cancel();
        stderrSubscription.cancel();
        completer.completeError(
          'Timeout waiting for web debugger to start '
          '(after ${timeoutDuration.inSeconds}s). '
          'Consider increasing the timeout with --web-server-timeout.',
        );
      }
    });

    return completer.future;
  }

  void _attachForHotRestart(
    Process flutterProcess,
    void Function()? revertInteractiveMode, {
    required Stream<List<int>> stdin,
  }) {
    final streamSubscription = stdin.listen((event) {
      final char = String.fromCharCode(event.first);

      _logger.detail('Flutter stdin: $char');

      if (char == 'r' || char == 'R') {
        // if (!_hotRestartActive) {
        //   _logger.warn('Hot Restart: not attached to the app yet!');
        //   return;
        // }

        // _logger.success(
        //   'Hot Restart for entrypoint ${basename(target)}...',
        // );
        flutterProcess.stdin.add('R'.codeUnits);
      } else if (char == 'h' || char == 'H') {
        final helpText = StringBuffer(
          'Patrol develop key commands:\n'
          'r Hot restart\n'
          'h Print this help message\n'
          'q Quit (terminate the process and application on the device)',
        );

        // if (_devtoolsUrl.isNotEmpty) {
        //   helpText.writeln('\nDevTools: $_devtoolsUrl');
        // } else {
        //   helpText.writeln('\nDevTools: not available yet');
        // }

        _logger.success(helpText.toString());
      } else if (char == 'q' || char == 'Q') {
        revertInteractiveMode?.call();

        _logger.success('Quitting process...');
        flutterProcess.kill();

        // Call the uninstall function if provided
        // if (onQuit != null) {
        //   try {
        //     await onQuit();
        //   } catch (err) {
        //     _logger.err('Failed to clean up app: $err');
        //   }
        // }

        exit(0);
      }
    });

    Timer(const Duration(minutes: 2), streamSubscription.cancel);
  }

  Future<void> _runPlaywrightTests(
    String baseUrl,
    WebAppOptions options, {
    required bool showFlutterLogs,
    required bool hideTestSteps,
    required bool clearTestSteps,
    String? debuggerPort,
    bool coverageEnabled = false,
    String webIsolation = 'context',
    String? coverageDir,
    String specFile = 'tests/test.spec.ts',
    bool smokeMode = false,
    String? resultsJsonPath,
  }) async {
    _throwIfInterrupted();

    _logger.info('Running Playwright tests against: $baseUrl');
    final completer = Completer<void>();

    await _disposeScope.run((scope) async {
      // Ensure web_runner directory exists and is properly set up
      await _ensureWebRunnerExists();

      final webRunnerPath = await _getWebRunnerPath();

      if (options.storagePartitioning ?? false) {
        checkStoragePartitioningSupport(webRunnerPath);
      }

      // Install Node.js dependencies if needed
      await _ensureNodeDependencies(webRunnerPath);

      final testResultsDir = resolveTestResultsDir(options);
      final testReportDir = resolveTestReportDir(options);

      _logger
        ..detail('Test results will be saved to: $testResultsDir')
        ..detail('Test report will be saved to: $testReportDir');

      // A report left by an earlier run must not be read as this run's, which
      // it would be if Playwright stopped before writing its own.
      final internalResultsPath = '$testReportDir/$internalResultsFilename';
      final staleResults = File(internalResultsPath);
      if (staleResults.existsSync()) {
        staleResults.deleteSync();
      }

      _throwIfInterrupted();
      final playwrightProcess = await _processManager.start(
        ['npx', 'playwright', 'test', specFile],
        workingDirectory: webRunnerPath,
        environment: {
          ...Platform.environment,
          'BASE_URL': baseUrl,
          'PATROL_DEBUGGER_PORT': ?debuggerPort,
          if (coverageEnabled) ...{
            'PATROL_WEB_COVERAGE': 'true',
            'PATROL_WEB_COVERAGE_DIR': coverageDir!,
          },
          'PATROL_WEB_ISOLATION': webIsolation,
          // F-URL: tells playwright.config.ts's globalSetup dispatcher
          // to skip the Patrol-instrumented bootstrap (setup.ts) — see
          // globalSetup.ts's doc comment for why running it against an
          // uninstrumented deployed page hangs instead of failing fast.
          'PATROL_WEB_SMOKE_MODE': smokeMode.toString(),
          'PATROL_TEST_RESULTS_DIR': testResultsDir,
          'PATROL_TEST_REPORT_DIR': testReportDir,
          ...options.toEnvironmentVariables(),
          // Auth/module paths are given relative to the user's cwd but
          // Playwright runs from the web_runner directory, so resolve
          // them here.
          if (options.authStateFile case final authStateFile?)
            'PATROL_WEB_AUTH_STATE_FILE': _resolveRelativeToCwd(authStateFile),
          if (options.authFlowModule case final authFlowModule?)
            'PATROL_WEB_AUTH_FLOW_MODULE': _resolveRelativeToCwd(
              authFlowModule,
            ),
          if (options.webSmokeFlowModule case final smokeFlowModule?)
            'PATROL_WEB_SMOKE_FLOW_MODULE': _resolveRelativeToCwd(
              smokeFlowModule,
            ),
        },
        runInShell: true,
      );
      _killOnDispose(playwrightProcess);
      final runStopwatch = Stopwatch()..start();

      final isShardedRun = (options.workers ?? 0) > 1;
      if (isShardedRun) {
        _logger.warn(
          'Web sharding is enabled (workers: ${options.workers}). '
          'Patrol hides per-test and step logs to avoid interleaved output. '
          'Use the final summary/report for results.',
        );
      }

      final patrolLogReader =
          PatrolLogReader(
              listenStdOut: playwrightProcess.listenStdOut,
              scope: scope,
              log: _logger.info,
              reportPath: testReportDir,
              // F-URL: smoke mode emits no PATROL_LOG entries at all (there
              // is no Dart test bundle), so PatrolLogReader.parse's default
              // branch is the ONLY thing that would ever surface Playwright's
              // own output (pass/fail, error traces) — without this, a real
              // failure prints nothing but "Total: 0" / a bare exit code.
              // Always on here; unaffected by showFlutterLogs otherwise.
              showFlutterLogs: showFlutterLogs || smokeMode,
              hideTestSteps: hideTestSteps || isShardedRun,
              clearTestSteps: clearTestSteps,
              hideTestLifecycle: isShardedRun,
            )
            ..listen()
            ..startTimer();

      // Listen to stderr for errors
      final stderrSubscription =
          playwrightProcess.stderr
              .transform(const SystemEncoding().decoder)
              .transform(const LineSplitter())
              .listen((line) {
                _logger.info('Playwright stderr: $line');
              })
            ..disposedBy(scope);

      // Check if process exits unexpectedly
      playwrightProcess.exitCode
          .then((exitCode) {
            if (!completer.isCompleted) {
              stderrSubscription.cancel();
              patrolLogReader.stopTimer();

              // #61: prefer Playwright's own ground-truth result over
              // PATROL_LOG-derived counts for BOTH the printed summary and the
              // pass/fail decision (decidePlaywrightRun). Falls back to the
              // PatrolLogReader-only behaviour only if the internal results file
              // is missing or unreadable (Playwright crashed before any reporter
              // could flush).
              // Read once: a second read could fail and leave the run hanging.
              final report = _readReport(internalResultsPath);
              final realResult = report == null
                  ? null
                  : parsePlaywrightRunResult(report);
              final verdict = decidePlaywrightRun(
                realResult: realResult,
                exitCode: exitCode,
                patrolLogFailedCount: patrolLogReader.failedTestsCount,
                patrolLogUnfinishedCount: patrolLogReader.unfinishedTestsCount,
                smokeMode: smokeMode,
              );

              // TODO: Don't print the summary in develop
              if (realResult != null) {
                _logger.info(
                  formatPlaywrightRunSummary(
                    realResult,
                    exitCode: exitCode,
                    reportPath: testReportDir,
                    duration: runStopwatch.elapsed,
                  ),
                );
              } else {
                _logger.detail(
                  'No Playwright results at $internalResultsPath; the summary '
                  'and the outcome come from PATROL_LOG and the exit code.',
                );
                // F-URL: smoke mode has no PATROL_LOG entries, so
                // patrolLogReader.summary would always print a flatly-wrong
                // "Total: 0 / Successful: 0 / Failed: 0". Playwright's own
                // list-reporter output (surfaced because showFlutterLogs is
                // forced on for this mode) is the summary there.
                if (verdict.printPatrolLogSummary) {
                  _logger.info(patrolLogReader.summary);
                }
              }

              // Before the results file, so a failed write can't hide why the
              // run failed.
              if (verdict.failure != null &&
                  report != null &&
                  realResult != null) {
                final messages = playwrightFailureMessages(report);
                if (messages.isNotEmpty) {
                  _logger.err('Failures:\n${messages.join('\n')}');
                }
              }

              // Playwright's view of each test, like the summary and the
              // verdict: it also fails a test whose Dart code passed. From
              // PATROL_LOG when Playwright left no report.
              if (resultsJsonPath != null) {
                final tests = realResult?.tests;
                writeTestResultsJson(
                  const LocalFileSystem(),
                  resultsJsonPath,
                  tests != null
                      ? buildTestResultsJson(tests)
                      : patrolLogReader.toResultsJson(),
                );
              }

              if (verdict.failure case final failure?) {
                completer.completeError(failure);
              } else {
                completer.complete();
              }
            }
          })
          .onError<Object>((err, st) {
            // Such as a --results-json path that can't be written. Nothing else
            // completes the run, so dropping the error would hang it.
            if (!completer.isCompleted) {
              completer.completeError(err, st);
            }
          })
          .ignore();
    });

    return await completer.future;
  }

  Future<void> _runPlaywrightDevelop(String port, WebAppOptions options) async {
    _logger.info('Running Playwright tests using debugger on port: $port');

    // Ensure web_runner directory exists and is properly set up
    await _ensureWebRunnerExists();

    final webRunnerPath = await _getWebRunnerPath();

    await _ensureNodeDependencies(webRunnerPath);

    final testResultsDir = resolveTestResultsDir(options);
    final testReportDir = resolveTestReportDir(options);

    _logger
      ..detail('Test results will be saved to: $testResultsDir')
      ..detail('Test report will be saved to: $testReportDir');

    final playwrightProcess = await _processManager.start(
      ['npx', 'ts-node', 'tests/develop.ts'],
      workingDirectory: webRunnerPath,
      environment: {
        ...Platform.environment,
        'DEBUGGER_PORT': port,
        'PATROL_TEST_RESULTS_DIR': testResultsDir,
        'PATROL_TEST_REPORT_DIR': testReportDir,
        'PATROL_WEB_JSON_OUTPUT_NAME': 'results.json',
        'PATROL_WEB_JSON_OUTPUT_DIR': machineReportsDirFor(testReportDir),
      },
      runInShell: true,
    );

    final completer = Completer<void>();
    late StreamSubscription<String> stdoutSubscription;
    late StreamSubscription<String> stderrSubscription;

    stdoutSubscription = playwrightProcess.stdout
        .transform(const SystemEncoding().decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _logger.detail('Playwright: $line');
        });

    // Listen to stderr for errors
    stderrSubscription = playwrightProcess.stderr
        .transform(const SystemEncoding().decoder)
        .transform(const LineSplitter())
        .listen((line) {
          _logger.detail('Playwright stderr: $line');
        });

    // Check if process exits unexpectedly
    playwrightProcess.exitCode.then((exitCode) {
      if (!completer.isCompleted) {
        stdoutSubscription.cancel();
        stderrSubscription.cancel();
        if (exitCode != 0) {
          completer.completeError(
            'Playwright process exited unexpectedly with code $exitCode',
          );
        } else {
          completer.complete();
        }
      }
    }).ignore();

    return await completer.future;
  }

  Future<String> _getWebRunnerPath() async {
    try {
      final packageConfig = await findPackageConfig(Directory.current);

      if (packageConfig == null) {
        throw Exception(
          'Package configuration not found.\n'
          'Please run "dart pub get" to generate the package configuration.',
        );
      }

      final patrolPackage = packageConfig['patrol_plus'];
      if (patrolPackage == null) {
        throw Exception(
          'patrol_plus package not found in package configuration.\n'
          'Please ensure patrol_plus is added as a dependency and run "dart pub get".',
        );
      }

      final packagePath = patrolPackage.root.toFilePath();
      return '$packagePath/web_runner';
    } catch (err) {
      throw Exception(
        'Failed to locate patrol package: $err\n'
        'Please ensure your project dependencies are properly resolved by running "dart pub get".',
      );
    }
  }

  /// An older `patrol_plus` web_runner ignores the option, and a run that was
  /// meant to have partitioning would pass without it.
  @visibleForTesting
  static void checkStoragePartitioningSupport(String webRunnerPath) {
    if (!File('$webRunnerPath/tests/storagePartitioning.ts').existsSync()) {
      throwToolExit(
        '--web-storage-partitioning needs a newer patrol_plus than this '
        'project resolves. Upgrade patrol_plus.',
      );
    }
  }

  Future<void> _ensureWebRunnerExists() async {
    final webRunnerPath = await _getWebRunnerPath();
    final webRunnerDir = Directory(webRunnerPath);

    if (!webRunnerDir.existsSync()) {
      throw Exception(
        'web_runner directory not found at: $webRunnerPath\n'
        'This should be automatically resolved from the patrol package.\n'
        'Please ensure patrol is properly installed and try running "dart pub get".',
      );
    }

    // Verify required files exist
    final requiredFiles = [
      'package.json',
      'playwright.config.ts',
      'tests/test.spec.ts',
      'tests/develop.ts',
      'tests/smokeTest.spec.ts',
    ];

    for (final file in requiredFiles) {
      if (!File('$webRunnerPath/$file').existsSync()) {
        throw Exception(
          'Missing required file: $webRunnerPath/$file\n'
          'This file should be present in the patrol package.\n'
          'Please ensure patrol is properly installed.',
        );
      }
    }
  }

  /// Extracts the web server URL from a `flutter run` output line, e.g.
  /// "lib/main.dart is being served at https://localhost:8080". Returns null
  /// unless [line] contains an http or https URL with a port.
  @visibleForTesting
  static String? extractWebServerUrl(String line) => parseWebServerUrl(line);

  /// Returns what to do when `npx playwright install chromium` failed because
  /// the bundled Playwright has no Chromium build for this OS, or null when
  /// [output] shows a different failure.
  @visibleForTesting
  static String? playwrightUnsupportedPlatformHint(String output) {
    final platform = RegExp(
      r'does not support chromium on (\S+)',
    ).firstMatch(output)?.group(1);
    if (platform == null) {
      return null;
    }

    final ubuntu = RegExp(
      r'^ubuntu(\d+)\.\d+-(x64|arm64)$',
    ).firstMatch(platform);
    final major = int.tryParse(ubuntu?.group(1) ?? '');
    if (major != null && major < 20) {
      return 'Playwright has no Chromium build for $platform because this '
          'Ubuntu version is too old. Run web tests on Ubuntu 20.04 or newer.';
    }

    final override = ubuntu == null
        ? ''
        : ', or set PLAYWRIGHT_HOST_PLATFORM_OVERRIDE=ubuntu24.04-${ubuntu.group(2)} '
              'to use a supported Chromium build';
    return 'The Playwright version bundled with the patrol package cannot '
        'install Chromium on $platform. Update the patrol package to the '
        'latest version$override.';
  }

  @visibleForTesting
  Future<bool> verifyServerReady(String url, {String? tlsCertPath}) async {
    try {
      _logger.detail('Verifying server is ready at: $url');

      // Try to make a simple HTTP request to verify server is responding.
      // A supplied TLS certificate (--web-tls-cert-path) is trusted as a root,
      // since this client does not share the browser's trust store.
      // Without one, a self-signed certificate is accepted only from this
      // server; whether the browser trusts it is up to
      // --web-ignore-https-errors.
      final uri = Uri.parse(url);
      final client = HttpClient(context: webProbeSecurityContext(tlsCertPath))
        ..connectionTimeout = const Duration(seconds: 5)
        ..badCertificateCallback = (cert, host, port) =>
            host == uri.host && port == uri.port;

      final request = await client.getUrl(uri);
      final response = await request.close();

      client.close();

      final isReady = response.statusCode == 200;
      _logger.detail(
        'Server verification: ${isReady ? 'SUCCESS' : 'FAILED'} (status: ${response.statusCode})',
      );

      return isReady;
    } catch (err) {
      _logger.detail('Server verification failed: $err');
      return false;
    }
  }

  Future<void> _ensureNodeDependencies(String webRunnerPath) async {
    // webRunnerPath is the patrol_plus package's OWN, persistent web_runner/
    // directory (resolved via _getWebRunnerPath from the package config), not
    // a fresh temp dir per run. `npm install` is skipped once
    // node_modules/package-lock.json's content matches what the last
    // successful install snapshotted. `playwright install chromium` always
    // runs; see nodeSetupCommands for why.
    final lockFile = File(p.join(webRunnerPath, 'package-lock.json'));
    final nodeModulesDir = Directory(p.join(webRunnerPath, 'node_modules'));
    final snapshotFile = File(
      p.join(webRunnerPath, 'node_modules', _nodeDepsSnapshotFileName),
    );

    final currentLockFileBytes = lockFile.existsSync()
        ? lockFile.readAsBytesSync()
        : null;
    final previousSnapshotBytes = snapshotFile.existsSync()
        ? snapshotFile.readAsBytesSync()
        : null;

    final npmUpToDate = nodeDependenciesUpToDate(
      nodeModulesExists: nodeModulesDir.existsSync(),
      currentLockFileBytes: currentLockFileBytes,
      previousSnapshotBytes: previousSnapshotBytes,
    );
    if (npmUpToDate) {
      _logger.detail(
        'Node.js dependencies already up to date (package-lock.json '
        'unchanged since the last install) -- skipping npm install.',
      );
    }

    for (final command in nodeSetupCommands(
      npmDependenciesUpToDate: npmUpToDate,
    )) {
      final isNpmInstall = command.first == 'npm';
      _logger.info(
        isNpmInstall
            ? 'Installing Node.js dependencies...'
            : 'Installing Playwright dependencies...',
      );
      final result = await _processManager.run(
        command,
        workingDirectory: webRunnerPath,
        runInShell: true,
      );
      if (result.exitCode != 0) {
        final hint = isNpmInstall
            ? null
            : playwrightUnsupportedPlatformHint(
                '${result.stdout}\n${result.stderr}',
              );
        throw ProcessException(
          command.first,
          command.sublist(1),
          '${hint == null ? '' : '$hint\n'}'
          'Failed to install '
          '${isNpmInstall ? 'Node.js' : 'Playwright'} dependencies:\n'
          'STDOUT: ${result.stdout}\n'
          'STDERR: ${result.stderr}',
          result.exitCode,
        );
      }
      if (isNpmInstall) {
        _logger.info('Node.js dependencies installed successfully.');
        // Snapshot the lockfile npm just installed against, so the next run
        // can skip npm install. Written only after npm install succeeded;
        // node_modules exists at this point.
        if (currentLockFileBytes != null) {
          snapshotFile.writeAsBytesSync(currentLockFileBytes);
        }
      }
    }
  }
}

const _nodeDepsSnapshotFileName = '.patrol_lockfile_snapshot';

/// Pure decision for [WebTestBackend._ensureNodeDependencies]: `npm install`
/// is skippable exactly
/// when node_modules already exists AND the lockfile's current content is
/// byte-identical to what the last successful install snapshotted. Either
/// bytes being null (lockfile or snapshot missing) always means "install"
/// -- never guess up-to-date from absence.
@visibleForTesting
bool nodeDependenciesUpToDate({
  required bool nodeModulesExists,
  required List<int>? currentLockFileBytes,
  required List<int>? previousSnapshotBytes,
}) {
  if (!nodeModulesExists) {
    return false;
  }
  if (currentLockFileBytes == null || previousSnapshotBytes == null) {
    return false;
  }
  return const ListEquality<int>().equals(
    currentLockFileBytes,
    previousSnapshotBytes,
  );
}
