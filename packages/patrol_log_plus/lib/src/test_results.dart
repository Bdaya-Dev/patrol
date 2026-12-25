/// The schema of the JSON `patrol_plus test --results-json` writes.
const testResultsSchema = 'patrol.test_results/1';

/// How one test of a run ended.
enum TestResultStatus {
  passed,
  failed,
  skipped,

  /// Started (or discovered) but never reported a result: the run was cut
  /// short.
  unfinished,
}

/// The JSON `patrol_plus test --results-json` writes for [tests], in run
/// order: each test's name and outcome, and the totals.
Map<String, Object?> buildTestResultsJson(
  List<({String name, TestResultStatus status})> tests,
) {
  int count(TestResultStatus status) =>
      tests.where((t) => t.status == status).length;
  return {
    'schema': testResultsSchema,
    'total': tests.length,
    'passed': count(TestResultStatus.passed),
    'failed': count(TestResultStatus.failed),
    'skipped': count(TestResultStatus.skipped),
    'unfinished': count(TestResultStatus.unfinished),
    'tests': [
      for (final t in tests) {'name': t.name, 'status': t.status.name},
    ],
  };
}
