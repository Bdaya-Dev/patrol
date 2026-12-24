import 'dart:convert';

import 'package:patrol_cli_plus/src/ios/xcresult_test_summary.dart';
import 'package:test/test.dart';

void main() {
  group('XcresultTestSummary', () {
    String results(Map<String, dynamic> testCase) => jsonEncode({
      'testNodes': [
        {
          'name': 'app_test',
          'nodeType': 'Test Suite',
          'children': [testCase],
        },
      ],
    });

    String format(XcresultTestSummary summary) => summary.format(
      reportPath: '/a b.xcresult',
      duration: const Duration(hours: 1, seconds: 5),
    );

    test('names a static-runner test by its Dart name', () {
      final summary = XcresultTestSummary.tryParse(
        results({
          'name': 'test_logs_in',
          'nodeIdentifier': 'app_test/test_logs_in',
          'nodeType': 'Test Case',
          'result': 'Failed',
        }),
        dartName: (id) =>
            {'app_test/test_logs_in': 'app_test logs in'}[id] ?? id,
      )!;

      expect(format(summary), contains('  - logs in '));
      expect(format(summary), contains('Report: /a%20b.xcresult\n'));
      expect(format(summary), contains('Duration: 1h 0m 5s\n'));
    });

    test('counts a retried test case once', () {
      final summary = XcresultTestSummary.tryParse(
        results({
          'name': 'logs in',
          'nodeType': 'Test Case',
          'result': 'Passed',
          'children': [
            {'name': 'Retry 1', 'nodeType': 'Repetition', 'result': 'Failed'},
            {'name': 'Retry 2', 'nodeType': 'Repetition', 'result': 'Passed'},
          ],
        }),
        dartName: (id) => id,
      )!;

      expect(summary.total, 1);
    });
  });
}
