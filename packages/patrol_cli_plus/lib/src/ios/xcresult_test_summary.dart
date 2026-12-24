import 'dart:convert';

import 'package:patrol_log_plus/patrol_log.dart' show AnsiCodes;

/// Test results of an `.xcresult` bundle, read from the JSON of
/// `xcrun xcresulttool get test-results tests` (Xcode 16+).
///
/// xcodebuild writes the bundle itself, so it has every test. The device log,
/// which the run is also followed on, can drop lines.
class XcresultTestSummary {
  XcresultTestSummary._();

  /// Reads the JSON in [output]. Returns null when it isn't that JSON or lists
  /// no test case. [dartNamesBySelector] renames the generated static XCTest
  /// methods back to their Dart test names.
  static XcresultTestSummary? tryParse(
    String output, {
    Map<String, String> dartNamesBySelector = const {},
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
      .._visit(json['testNodes'], dartNamesBySelector);
    return summary.total == 0 ? null : summary;
  }

  int _successful = 0;
  int _skipped = 0;
  final _failed = <String>[];
  final _incomplete = <String>[];

  /// The number of test cases in the bundle.
  int get total => _successful + _skipped + _failed.length + _incomplete.length;

  void _visit(Object? nodes, Map<String, String> dartNamesBySelector) {
    if (nodes is! List) {
      return;
    }
    for (final node in nodes) {
      if (node is! Map<String, dynamic>) {
        continue;
      }
      // What hangs under a test case (retries, failure messages) is part of it.
      if (node['nodeType'] != 'Test Case') {
        _visit(node['children'], dartNamesBySelector);
        continue;
      }
      // A Swift test's identifier ends in `()`; a selector doesn't.
      final selector = '${node['nodeIdentifier']}'.replaceFirst('()', '');
      final name = dartNamesBySelector[selector] ?? '${node['name']}';
      switch (node['result']) {
        case 'Passed' || 'Expected Failure':
          _successful++;
        case 'Skipped':
          _skipped++;
        case 'Failed':
          _failed.add(name);
        default:
          _incomplete.add(name);
      }
    }
  }

  /// The summary, laid out like the one of `PatrolLogReader`, plus the tests
  /// that have no result.
  String format({required String reportPath, required Duration duration}) {
    String list(List<String> names) =>
        names.map((name) => '  - $name\n').join();

    return '\n${AnsiCodes.bold}Test summary:${AnsiCodes.reset}\n'
        '📝 Total: $total\n'
        '✅ Successful: $_successful\n'
        '❌ Failed: ${_failed.length}\n'
        '${list(_failed)}'
        '⏩ Skipped: $_skipped\n'
        '${_incomplete.isEmpty ? '' : '❓ Incomplete: ${_incomplete.length}\n${list(_incomplete)}'}'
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
