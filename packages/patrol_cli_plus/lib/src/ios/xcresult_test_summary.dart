import 'dart:convert';

import 'package:patrol_log_plus/patrol_log.dart'
    show
        AnsiCodes,
        TestEntry,
        TestEntryStatus,
        TestResultStatus,
        buildTestResultsJson;

/// Test results of an `.xcresult` bundle, read from the JSON of
/// `xcrun xcresulttool get test-results tests` (Xcode 16+).
///
/// xcodebuild writes the bundle itself, so it has every test. The device log,
/// which the run is also followed on, can drop lines.
class XcresultTestSummary {
  XcresultTestSummary._();

  /// Reads the JSON in [output]. Returns null when it isn't that JSON or lists
  /// no test case. [dartName] turns a test identifier (`<class>/<method>`) back
  /// into the Dart test name.
  static XcresultTestSummary? tryParse(
    String output, {
    required String Function(String testId) dartName,
  }) {
    final Object? json;
    try {
      json = jsonDecode(output);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, dynamic>) {
      return null;
    }
    final summary = XcresultTestSummary._()
      .._visit(json['testNodes'], dartName);
    return summary.total == 0 ? null : summary;
  }

  /// Every test case in the bundle, by its Dart name.
  final _tests = <({String name, TestResultStatus status})>[];

  /// The number of test cases in the bundle.
  int get total => _tests.length;

  int _count(TestResultStatus status) =>
      _tests.where((t) => t.status == status).length;

  /// The tests that ended with [status], rendered like the device-log summary:
  /// `signs in (dir/a_test.dart)`.
  List<String> _names(TestResultStatus status) => [
    for (final test in _tests)
      if (test.status == status)
        TestEntry(
          name: test.name,
          status: TestEntryStatus.failure,
        ).nameWithPath,
  ];

  /// The same tests as `patrol_plus test --results-json` writes them.
  Map<String, Object?> toResultsJson() => buildTestResultsJson(_tests);

  void _visit(Object? nodes, String Function(String testId) dartName) {
    if (nodes is! List) {
      return;
    }
    for (final node in nodes) {
      if (node is! Map<String, dynamic>) {
        continue;
      }
      // What hangs under a test case (retries, failure messages) is part of it.
      if (node['nodeType'] != 'Test Case') {
        _visit(node['children'], dartName);
        continue;
      }
      // A Swift test's identifier ends in `()`; a selector doesn't.
      final testId = '${node['nodeIdentifier'] ?? node['name']}'.replaceFirst(
        RegExp(r'\(\)$'),
        '',
      );
      _tests.add((
        name: dartName(testId),
        status: switch (node['result']) {
          'Passed' || 'Expected Failure' => TestResultStatus.passed,
          'Skipped' => TestResultStatus.skipped,
          'Failed' => TestResultStatus.failed,
          _ => TestResultStatus.unfinished,
        },
      ));
    }
  }

  /// The summary, laid out like the one of `PatrolLogReader`, plus the tests
  /// that have no result.
  String format({required String reportPath, required Duration duration}) {
    String list(List<String> names) =>
        names.map((name) => '  - $name\n').join();
    final failed = _names(TestResultStatus.failed);
    final incomplete = _names(TestResultStatus.unfinished);

    return '\n${AnsiCodes.bold}Test summary:${AnsiCodes.reset}\n'
        '📝 Total: $total\n'
        '✅ Successful: ${_count(TestResultStatus.passed)}\n'
        '❌ Failed: ${failed.length}\n'
        '${list(failed)}'
        '⏩ Skipped: ${_count(TestResultStatus.skipped)}\n'
        '${incomplete.isEmpty ? '' : '❓ Incomplete: ${incomplete.length}\n${list(incomplete)}'}'
        '📊 Report: ${reportPath.replaceAll(' ', '%20')}\n'
        '⏱️  Duration: ${_formatDuration(duration)}\n';
  }

  static String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    return '${hours > 0 ? '${hours}h ' : ''}'
        '${duration.inMinutes > 0 ? '${minutes}m ' : ''}'
        '${duration.inSeconds % 60}s';
  }
}
