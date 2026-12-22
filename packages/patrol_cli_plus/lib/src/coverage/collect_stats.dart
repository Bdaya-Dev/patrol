// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:convert';

/// How big and how slow one `coverage.collect()` call was.
///
/// The report travels from the app's VM service to the CLI over the same adb
/// connection that carries the test's logcat and gradle traffic, so its size
/// and duration are what to look at when a run loses the device mid-test.
class CoverageCollectStats {
  const CoverageCollectStats({
    required this.elapsed,
    required this.scripts,
    required this.hitEntries,
    required this.jsonBytes,
  });

  /// Measures a `coverage.collect()` result.
  ///
  /// [data] is the map `package:coverage` returns: `{'coverage': [{'source':
  /// ..., 'script': ..., 'hits': [line, count, line, count, ...]}, ...]}`.
  /// A null [data] (the call failed or timed out) measures as empty.
  factory CoverageCollectStats.of(
    Map<String, dynamic>? data, {
    required Duration elapsed,
  }) {
    final entries = data?['coverage'];
    if (entries is! List) {
      return CoverageCollectStats(
        elapsed: elapsed,
        scripts: 0,
        hitEntries: 0,
        jsonBytes: 0,
      );
    }
    var hitEntries = 0;
    for (final entry in entries) {
      if (entry is Map && entry['hits'] is List) {
        hitEntries += (entry['hits'] as List).length ~/ 2;
      }
    }
    return CoverageCollectStats(
      elapsed: elapsed,
      scripts: entries.length,
      hitEntries: hitEntries,
      jsonBytes: utf8.encode(jsonEncode(entries)).length,
    );
  }

  final Duration elapsed;

  /// Number of scripts (source files) in the report.
  final int scripts;

  /// Number of (line, count) pairs across all scripts.
  final int hitEntries;

  /// Size of the report serialized as JSON, in bytes.
  final int jsonBytes;

  /// One line for the CLI's detail log.
  String describe() {
    final kib = (jsonBytes / 1024).toStringAsFixed(1);
    return 'coverage.collect() took ${elapsed.inMilliseconds} ms for '
        '$scripts scripts, $hitEntries hit entries, ~$kib KiB of JSON';
  }
}
