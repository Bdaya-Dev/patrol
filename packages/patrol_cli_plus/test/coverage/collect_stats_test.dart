import 'package:mason_logger/mason_logger.dart' show Level;
import 'package:patrol_cli_plus/src/coverage/collect_stats.dart';
import 'package:test/test.dart';

void main() {
  group('CoverageCollectStats.of', () {
    test('counts scripts and (line, count) pairs', () {
      final stats = CoverageCollectStats.of({
        'type': 'CodeCoverage',
        'coverage': [
          {
            'source': 'package:a/a.dart',
            'script': 'a',
            'hits': [1, 2, 3, 0, 5, 1],
          },
          {
            'source': 'package:b/b.dart',
            'script': 'b',
            'hits': [7, 1],
          },
        ],
      }, elapsed: const Duration(milliseconds: 1500));

      expect(stats.scripts, 2);
      expect(stats.hitEntries, 4, reason: '3 pairs in a, 1 pair in b');
      expect(stats.elapsed, const Duration(milliseconds: 1500));
    });

    test('measures the JSON size of the report', () {
      final small = CoverageCollectStats.of({
        'coverage': [
          {
            'source': 's',
            'hits': [1, 1],
          },
        ],
      }, elapsed: Duration.zero);
      final large = CoverageCollectStats.of({
        'coverage': [
          for (var i = 0; i < 200; i++)
            {
              'source': 'package:a/f$i.dart',
              'hits': [
                for (var l = 0; l < 100; l++) ...[l, l],
              ],
            },
        ],
      }, elapsed: Duration.zero);

      expect(small.jsonBytes, greaterThan(0));
      expect(large.jsonBytes, greaterThan(small.jsonBytes! * 1000));
    });

    test('counts bytes, not characters', () {
      // "é" is one character and two bytes in UTF-8.
      final stats = CoverageCollectStats.of({
        'coverage': [
          {'source': 'package:é/é.dart', 'hits': <int>[]},
        ],
      }, elapsed: Duration.zero);

      const ascii = '[{"source":"package:e/e.dart","hits":[]}]';
      expect(stats.jsonBytes, ascii.length + 2);
    });

    test('a failed or timed out collect measures as empty', () {
      final stats = CoverageCollectStats.of(
        null,
        elapsed: const Duration(seconds: 3),
      );

      expect(stats.scripts, 0);
      expect(stats.hitEntries, 0);
      expect(stats.jsonBytes, 0);
      expect(stats.elapsed, const Duration(seconds: 3));
    });

    test('ignores entries without a hits list', () {
      final stats = CoverageCollectStats.of({
        'coverage': [
          {'source': 'x'},
          {'source': 'y', 'hits': 'not a list'},
          {
            'source': 'z',
            'hits': [1, 1, 2, 2],
          },
        ],
      }, elapsed: Duration.zero);

      expect(stats.scripts, 3);
      expect(stats.hitEntries, 2);
    });
  });

  test('describe() puts the duration, counts and size on one line', () {
    const stats = CoverageCollectStats(
      elapsed: Duration(milliseconds: 2750),
      scripts: 12,
      hitEntries: 340,
      jsonBytes: 10240,
    );

    expect(
      stats.describe(),
      'coverage.collect() took 2750 ms for 12 scripts, 340 hit entries, '
      '~10.0 KiB of JSON',
    );
  });

  group('measureSize: false', () {
    test('does not encode the report', () {
      // An Object() cannot be JSON-encoded, so encoding would throw.
      final stats = CoverageCollectStats.of(
        {
          'coverage': [
            {
              'source': 'package:a/a.dart',
              'hits': [1, 1],
              'extra': Object(),
            },
          ],
        },
        elapsed: Duration.zero,
        measureSize: false,
      );

      expect(stats.jsonBytes, isNull);
      expect(stats.scripts, 1);
      expect(stats.hitEntries, 1);
    });

    test('describe() leaves the size out', () {
      const stats = CoverageCollectStats(
        elapsed: Duration(milliseconds: 5),
        scripts: 1,
        hitEntries: 2,
        jsonBytes: null,
      );
      expect(
        stats.describe(),
        'coverage.collect() took 5 ms for 1 scripts, 2 hit entries',
      );
    });
  });

  test('logsCollectStats is true only for the verbose level', () {
    expect(logsCollectStats(Level.verbose), isTrue);
    for (final level in Level.values.where((l) => l != Level.verbose)) {
      expect(logsCollectStats(level), isFalse, reason: '$level');
    }
  });
}
