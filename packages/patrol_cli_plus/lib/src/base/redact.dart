/// Keeps the values of Dart defines, which are often API keys or client
/// secrets, out of everything Patrol logs.
library;

final _defineValue = RegExp(
  r'(--dart-define[= ][^=]*=|(?<![\w-])-D[^=\s]+=|DartDefines=).*',
);

/// Xcode and Gradle print the defines base64 encoded, as an environment
/// variable or a property. The value has no spaces.
final _encodedDefines = RegExp(
  r'((?:DART_DEFINES\\?[ \t]*=|DartDefines=|dart-defines=)[ \t]*)\S+',
);

/// Returns a filter for one of `flutter run`'s output streams that hides the
/// values of Dart defines. With `--verbose` (used for coverage) Flutter prints
/// them in its compiler command lines. The filter returns null for a line that
/// must not be printed.
///
/// A value may contain spaces or line breaks, so everything after the first
/// define on a line is hidden, and so are the indented lines that continue it.
String? Function(String line) flutterOutputRedactor() {
  var insideValue = false;
  return (line) {
    if (insideValue && (line.isEmpty || line.startsWith(' '))) {
      return null;
    }
    insideValue = _defineValue.hasMatch(line);
    return line.replaceFirstMapped(_defineValue, (match) => '${match[1]}***');
  };
}

/// [flutterOutputRedactor] applied to a whole block of text.
String redactText(String text) =>
    text.split('\n').map(flutterOutputRedactor()).nonNulls.join('\n');

/// [command] as one line for the log.
String redactCommand(List<Object> command) {
  final arguments = <String>[];
  var previous = '';
  for (final argument in command.map((e) => e.toString())) {
    final match = _defineValue.firstMatch(argument);
    if (previous == '--dart-define') {
      arguments.add('${argument.split('=').first}=***');
    } else if (match != null) {
      arguments.add('${argument.substring(0, match.start)}${match[1]}***');
    } else {
      arguments.add(argument);
    }
    previous = argument;
  }
  return arguments.join(' ');
}

/// Hides base64 encoded Dart defines in a line of a build tool's output.
String redactEncodedDartDefines(String line) =>
    line.replaceAllMapped(_encodedDefines, (match) => '${match[1]}***');
