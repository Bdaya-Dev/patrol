import 'dart:convert';

import 'package:file/file.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_log_plus/patrol_log.dart';

/// The `--results-json` document for a desktop run: [testNames] in run
/// order, each with what runDartTest returned for it in [results]
/// (`success`, `skipped`, anything else a failure). A test with no result
/// never ran, because the run stopped first.
Map<String, Object?> desktopTestResults(
  List<String> testNames,
  Map<String, String> results,
) => buildTestResultsJson([
  for (final name in testNames)
    (
      name: name,
      status: switch (results[name]) {
        null => TestResultStatus.unfinished,
        'success' => TestResultStatus.passed,
        'skipped' => TestResultStatus.skipped,
        _ => TestResultStatus.failed,
      },
    ),
]);

/// Writes [json] to [path], creating its folder.
void writeTestResultsJson(
  FileSystem fs,
  String path,
  Map<String, Object?> json,
) {
  try {
    fs.file(path)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
  } on FileSystemException catch (err) {
    throwToolExit(
      'Could not write the --results-json file $path: '
      '${err.osError?.message ?? err.message}',
    );
  }
}
