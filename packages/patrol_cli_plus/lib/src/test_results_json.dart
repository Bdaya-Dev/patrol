import 'dart:convert';

import 'package:file/file.dart';
import 'package:patrol_cli_plus/src/base/exceptions.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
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

/// The file `--results-json [path]` names: a relative path counts from
/// [rootDirectory]. Deletes the file an earlier run left there, so a run that
/// stops before writing doesn't leave that run's outcome.
String prepareResultsJsonPath(
  FileSystem fs,
  String path, {
  required Directory rootDirectory,
}) {
  final resolved = fs.path.isAbsolute(path)
      ? path
      : fs.path.join(rootDirectory.path, path);
  try {
    final file = fs.file(resolved);
    if (file.existsSync()) {
      file.deleteSync();
    }
  } on FileSystemException catch (err) {
    throwToolExit(
      'Could not replace the --results-json file $resolved: '
      '${err.osError?.message ?? err.message}',
    );
  }
  return resolved;
}

/// Writes [json] to [path], creating its folder.
///
/// [source] says where the outcomes come from, because the logs (`device-log`,
/// `patrol-log`) can drop lines and the others can't.
void writeTestResultsJson(
  FileSystem fs,
  String path,
  Map<String, Object?> json, {
  required String source,
}) {
  try {
    fs.file(path)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({...json, 'source': source}),
      );
  } on FileSystemException catch (err) {
    throwToolExit(
      'Could not write the --results-json file $path: '
      '${err.osError?.message ?? err.message}',
    );
  }
}

/// What coverage is missing: the tests of [results] (the `--results-json`
/// document) that ran and are not in [collected], one entry per test whose
/// coverage was read, its name where the app gave one. Empty when nothing is
/// missing.
///
/// Counting is what decides, so it doesn't matter how a test's coverage was
/// lost, or whether a name matches.
List<String> missingCoverage(
  Map<String, dynamic> results,
  List<String> collected,
) {
  final ran = <String>[];
  final skipped = <String>{};
  for (final test in (results['tests'] as List).cast<Map<String, dynamic>>()) {
    final name = test['name'] as String;
    if (test['status'] == TestResultStatus.skipped.name) {
      skipped.add(name);
    } else {
      ran.add(name);
    }
  }
  // A test that skipped itself while running was collected too.
  final count = collected.where((n) => !skipped.contains(n)).length;
  if (count >= ran.length) {
    return const [];
  }
  final unnamed = ran.where((n) => !collected.contains(n));
  return [
    'Coverage of ${ran.length - count} of ${ran.length} tests is missing.',
    ...unnamed,
  ];
}

/// Says why coverage that was asked for is incomplete, in the output and, as
/// `coverageErrors`, in the `--results-json` file at [resultsJsonPath] when
/// the run wrote one. Returns the exit code of the run, which fails.
int reportCoverageErrors(
  List<String> errors, {
  required FileSystem fs,
  required String? resultsJsonPath,
  required Logger logger,
}) {
  logger.err('Coverage is incomplete, so the run fails:');
  for (final error in errors) {
    logger.err('  $error');
  }
  if (resultsJsonPath == null || !fs.file(resultsJsonPath).existsSync()) {
    return 1;
  }
  final file = fs.file(resultsJsonPath);
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  file.writeAsStringSync(
    const JsonEncoder.withIndent(
      '  ',
    ).convert({...json, 'coverageErrors': errors}),
  );
  return 1;
}
