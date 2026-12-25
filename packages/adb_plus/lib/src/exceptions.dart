// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
/// Used when `adb` command fails.
abstract class AdbException implements Exception {
  /// Creates a new [AdbException].
  const AdbException({required this.message});

  /// Raw error output that caused this exception.
  final String message;

  @override
  String toString() => 'AdbException: $message';
}

/// Indicates that `adb` executable was not found.
class AdbExecutableNotFound extends AdbException {
  /// Creates a new [AdbExecutableNotFound].
  const AdbExecutableNotFound({required super.message});

  @override
  String toString() => 'AdbExecutableNotFound: $message';
}

/// Indicates that `adbd` (ADB daemon) was not running when `adb` (ADB client)
/// was called.
///
/// See also:
///  - https://developer.android.com/studio/command-line/adb
class AdbDaemonNotRunning extends AdbException {
  /// Creates a new [AdbDaemonNotRunning].
  const AdbDaemonNotRunning({required super.message});

  /// If this string occurs in `adb`'s stderr, there's a good chance that
  /// [AdbDaemonNotRunning] should be thrown.
  static const trigger = 'daemon not running; starting now at';

  @override
  String toString() => 'AdbDaemonNotRunning: $message';
}

/// Indicates that `adb install` call failed with
/// INSTALL_FAILED_UPDATE_INCOMPATIBLE.
class AdbInstallFailedUpdateIncompatible extends AdbException {
  /// Creates a new [AdbInstallFailedUpdateIncompatible];
  const AdbInstallFailedUpdateIncompatible({required super.message});

  /// If this string occurs in `adb`'s stderr, there's a good chance that
  /// [AdbInstallFailedUpdateIncompatible] should be thrown.
  static const trigger = 'INSTALL_FAILED_UPDATE_INCOMPATIBLE';

  @override
  String toString() => 'AdbInstallFailedUpdateIncompatible: $message';
}

/// Indicates that `adb uninstall` call failed with
/// DELETE_FAILED_INTERNAL_ERROR.
class AdbDeleteFailedInternalError extends AdbException {
  /// Creates a new [AdbDeleteFailedInternalError];
  const AdbDeleteFailedInternalError({required super.message});

  /// If this string occurs in `adb`'s stderr, there's a good chance that
  /// [AdbDeleteFailedInternalError] should be thrown.
  static const trigger = 'DELETE_FAILED_INTERNAL_ERROR';

  @override
  String toString() => 'AdbDeleteFailedInternalError: $message';
}

/// Indicates that the ADB server or a device service did not become ready in
/// time.
class AdbTimeout extends AdbException {
  /// Creates a new [AdbTimeout].
  const AdbTimeout({required super.message});

  @override
  String toString() => 'AdbTimeout: $message';
}

/// An `adb` command that didn't finish in time and was killed.
class AdbCommandTimeout extends AdbTimeout {
  /// Creates a new [AdbCommandTimeout].
  AdbCommandTimeout({
    required this.arguments,
    required this.limit,
    this.exitCode,
    this.devices,
    this.treeKill = true,
  }) : super(message: _describe(arguments, limit, exitCode, devices, treeKill));

  /// The arguments `adb` was started with.
  final List<String> arguments;

  /// How long the command was given.
  final Duration limit;

  /// The code `adb` had exited with while its output stayed open, or null if it
  /// was still running.
  final int? exitCode;

  /// What `adb devices -l` reported after the command was stopped, or null if
  /// it wasn't asked.
  final String? devices;

  /// False if the processes `adb` started couldn't be killed, so they may still
  /// run.
  final bool treeKill;

  static String _describe(
    List<String> arguments,
    Duration limit,
    int? exitCode,
    String? devices,
    bool treeKill,
  ) {
    final state = exitCode == null
        ? 'adb was still running'
        : 'adb had exited with code $exitCode but its output stayed open';
    return '`${['adb', ...arguments].join(' ')}` did not finish within '
        '${limit.inSeconds} s ($state).'
        '${treeKill ? '' : ' What `adb` started was not killed and may still run.'}'
        '${devices == null ? '' : ' `adb devices -l`:\n$devices'}';
  }
}
