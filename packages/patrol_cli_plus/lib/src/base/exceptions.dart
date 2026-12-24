// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
const exitCodeInterrupted = 130;

/// Throw a specialized exception for expected situations where the tool should
/// exit with a clear message to the user and no stack trace unless the
/// --verbose option is specified. For example: network errors.
Never throwToolExit(String message, {int? exitCode}) {
  throw ToolExit(message, exitCode: exitCode);
}

/// The exit code of a run that ran no test, the one `dart test` uses for that.
const noTestsRanExitCode = 79;

/// The exit code of a test command whose run failed with [error].
int testFailureExitCode(Object error) =>
    error is ToolExit && error.exitCode == noTestsRanExitCode
    ? noTestsRanExitCode
    : 1;

/// Throw a specialized exception for when the tool is interrupted by the user.
///
/// Details should document what exactly was interrupted. They shouldn't be
/// shown unless --verbose is specified.
Never throwToolInterrupted(String details) {
  throw ToolInterrupted(details);
}

/// Specialized exception for expected situations where the tool should exit
/// with a clear message to the user and no stack trace unless the --verbose
/// option is specified. For example: network errors.
class ToolExit implements Exception {
  const ToolExit(this.message, {int? exitCode}) : exitCode = exitCode ?? 1;

  final String message;
  final int exitCode;

  @override
  String toString() => 'Error: $message';
}

/// Sspecialized exception for when the tool is interrupted by the user.
///
/// Details should document what exactly was interrupted. They shouldn't be
/// shown unless --verbose is specified.
class ToolInterrupted implements Exception {
  const ToolInterrupted(this.details);

  final message = 'Interrupted';
  final String details;
  final exitCode = exitCodeInterrupted;

  @override
  String toString() => '$message: $details';
}
