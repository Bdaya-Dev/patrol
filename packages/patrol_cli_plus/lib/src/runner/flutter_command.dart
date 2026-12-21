// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'package:patrol_cli_plus/src/base/command_line.dart';

class FlutterCommand {
  const FlutterCommand(this.executable, [this.arguments = const []]);

  factory FlutterCommand.parse(String command) {
    final parts = splitCommandLine(command);
    if (parts.isEmpty) {
      return FlutterCommand(command);
    }
    return FlutterCommand(parts[0], parts.skip(1).toList());
  }

  final String executable;
  final List<String> arguments;

  @override
  String toString() => '$executable ${arguments.join(" ")}';
}
