import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:file/memory.dart';
import 'package:mocktail/mocktail.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/coverage/coverage_tool.dart';
import 'package:patrol_cli_plus/src/test_results_json.dart';
import 'package:test/test.dart';

class _Logger extends Mock implements Logger {}

void main() {
  group('collectWithin', () {
    test('waits for a slow collection, then closes the connection', () {
      fakeAsync((async) {
        var closed = false;
        String? data;
        unawaited(
          collectWithin(
            coverageCollectTimeout,
            () => Future.delayed(const Duration(seconds: 30), () => 'hits'),
            close: () async => closed = true,
          ).then((d) => data = d),
        );

        async.elapse(const Duration(seconds: 29));
        expect(closed, isFalse);
        async.elapse(const Duration(seconds: 2));

        expect(data, 'hits');
        expect(closed, isTrue);
      });
    });

    test('fails and closes a connection that never answers', () {
      fakeAsync((async) {
        var closed = false;
        Object? error;
        unawaited(
          collectWithin(
            coverageCollectTimeout,
            () => Completer<String>().future,
            close: () async => closed = true,
          ).then<void>((_) {}, onError: (Object e) => error = e),
        );

        async.elapse(coverageCollectTimeout);

        expect(error, isA<TimeoutException>());
        expect(closed, isTrue);
      });
    });
  });

  test('reportCoverageErrors names them in the results file', () {
    final fs = MemoryFileSystem.test();
    fs.file('/r.json').writeAsStringSync('{"total": 1}');
    final logger = _Logger();

    final exitCode = reportCoverageErrors(
      ['lost'],
      fs: fs,
      resultsJsonPath: '/r.json',
      logger: logger,
    );

    expect(exitCode, 1);

    expect(fs.file('/r.json').readAsStringSync(), contains('"coverageErrors"'));
    verify(() => logger.err('  lost')).called(1);
  });

  group('missingCoverage', () {
    Map<String, dynamic> results(Map<String, String> tests) => {
      'tests': [
        for (final MapEntry(:key, :value) in tests.entries)
          {'name': key, 'status': value},
      ],
    };

    test('names each test that ran and was not collected', () {
      expect(
        missingCoverage(
          results({
            'a': 'passed',
            'b': 'failed',
            'c': 'unfinished',
            'd': 'skipped',
          }),
          ['a'],
        ),
        ['Coverage of 2 of 3 tests is missing.', 'b', 'c'],
      );
    });

    test('does not count a test that skipped itself for another', () {
      expect(missingCoverage(results({'a': 'passed', 'b': 'skipped'}), ['b']), [
        'Coverage of 1 of 1 tests is missing.',
        'a',
      ]);
    });

    test('counts collections of a patrol_plus that gives no name', () {
      expect(
        missingCoverage(results({'a': 'passed', 'b': 'passed'}), ['', '']),
        isEmpty,
      );
    });
  });
}
