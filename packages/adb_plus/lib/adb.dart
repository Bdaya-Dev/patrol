// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
/// Provides basic adb functionality.
///
/// See also:
///  * https://developer.android.com/studio/command-line/adb
library;

export 'src/adb.dart';
export 'src/exceptions.dart';
export 'src/internals.dart'
    show AdbInternals, MarkedProcessFinder, ProcessStarter, ToolRunner;
