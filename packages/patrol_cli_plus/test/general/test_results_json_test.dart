import 'dart:convert';

import 'package:file/memory.dart';
import 'package:patrol_cli_plus/src/test_results_json.dart';
import 'package:test/test.dart';

void main() {
  group('desktopTestResults', () {
    // The desktop backend runs each discovered test in its own app launch
    // and gets back `success`, `skipped` or `failure` from runDartTest.
    test('maps runDartTest results, and tests that never ran', () {
      expect(
        desktopTestResults(
          ['a', 'b', 'c', 'd'],
          {'a': 'success', 'b': 'skipped', 'c': 'failure'},
        ),
        {
          'schema': 'patrol.test_results/1',
          'total': 4,
          'passed': 1,
          'failed': 1,
          'skipped': 1,
          'unfinished': 1,
          'tests': [
            {'name': 'a', 'status': 'passed'},
            {'name': 'b', 'status': 'skipped'},
            {'name': 'c', 'status': 'failed'},
            {'name': 'd', 'status': 'unfinished'},
          ],
        },
      );
    });

    test('an unknown result counts as a failure', () {
      final json = desktopTestResults(['a'], {'a': 'weird'});
      expect(json['failed'], 1);
    });
  });

  group('writeTestResultsJson', () {
    test('writes the JSON, creating the folder', () {
      final fs = MemoryFileSystem.test();
      writeTestResultsJson(fs, '/out/reports/results.json', {
        'total': 0,
      }, source: 'device-log');
      expect(
        jsonDecode(fs.file('/out/reports/results.json').readAsStringSync()),
        {'total': 0, 'source': 'device-log'},
      );
    });
  });
}
