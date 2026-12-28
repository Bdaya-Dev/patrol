/// Keeps the values of Dart defines, which are often API keys or client
/// secrets, out of everything Patrol logs.
///
/// Flutter and the build tools repeat the defines in forms no pattern covers,
/// so [rememberDefines] records each value Patrol passes on, and every filter
/// here hides those values wherever they appear.
///
/// Masking belongs where text is printed (Patrol's `Logger`). What Patrol
/// parses, such as tool output and device lists, must stay as it is.
library;

import 'dart:convert';

final _defineValue = RegExp(
  r'(--dart-define[= ][^=]*=|(?<![\w-])-D[^=\s]+=|DartDefines=).*',
);

/// Xcode and Gradle print the defines base64 encoded, as an environment
/// variable or a property. The value has no spaces.
final _encodedDefines = RegExp(
  r'((?:DART_DEFINES\\?[ \t]*=|DartDefines=|dart-defines=)[ \t]*)\S+',
);

/// Shorter values, such as `true` or `dev`, would mask ordinary words, and are
/// hidden only next to their key or where a pattern finds them.
const _minSecretLength = 6;

/// Not secrets, and part of the DevTools and VM service URLs that Patrol
/// prints for the user to open.
const _loopbackHosts = {'localhost', '127.0.0.1', '10.0.2.2', '0.0.0.0', '::1'};

/// Defines Patrol sets itself. They aren't secrets, and their values (app
/// names, bundle ids) are worth reading in a log.
final _ownDefine = RegExp(r'^(PATROL_|INTEGRATION_TEST_|COVERAGE_ENABLED$)');

final _secrets = <String>{};

/// `KEY=value` of each define, with what replaces it.
final _secretPairs = <String, String>{};

/// Records the value of the define [keyValue] (`KEY=value`). Each line of a
/// value with line breaks is recorded too.
void rememberDefine(String keyValue) {
  final separator = keyValue.indexOf('=');
  if (separator < 0 || _ownDefine.hasMatch(keyValue)) {
    return;
  }
  final value = keyValue.substring(separator + 1);
  // Only a value that is nothing but the host: a path or query can hold a
  // secret.
  final host = RegExp(r'^(?:\w+://)?([^/]+)/?$').firstMatch(value)?.group(1);
  if (value.isEmpty || _loopbackHosts.contains(host)) {
    return;
  }
  _secretPairs[keyValue] = '${keyValue.substring(0, separator)}=***';
  _secrets.addAll(
    [
      value,
      ...const LineSplitter().convert(value).map((l) => l.trim()),
    ].where((v) => v.length >= _minSecretLength),
  );
}

/// Records the defines a process gets: `--dart-define` in [command], the
/// `dart-defines` payload in [environment] (how they reach Gradle), and the
/// files named by `--dart-define-from-file`, read with [readDefineFile].
void rememberDefines(
  List<Object> command, {
  Map<String, String>? environment,
  Map<String, Object?> Function(String path)? readDefineFile,
}) {
  const define = '--dart-define';
  const fromFile = '--dart-define-from-file';
  var previous = '';
  for (final argument in command.map((e) => e.toString())) {
    String? path;
    if (previous == define) {
      rememberDefine(argument);
    } else if (argument.startsWith('$define=')) {
      rememberDefine(argument.substring(define.length + 1));
    } else if (previous == fromFile) {
      path = argument;
    } else if (argument.startsWith('$fromFile=')) {
      path = argument.substring(fromFile.length + 1);
    }
    if (path != null && readDefineFile != null) {
      try {
        readDefineFile(path).forEach((k, v) => rememberDefine('$k=$v'));
      } on Exception {
        // Flutter reports a file it can't read.
      }
    }
    previous = argument;
  }

  final encoded = environment?['PATROL_GRADLE_DART_DEFINES'];
  for (final pair in encoded?.split(',') ?? const <String>[]) {
    rememberDefine(utf8.decode(base64Decode(pair)));
  }
}

/// [text] with every recorded define value hidden.
String maskDefineValues(String text) {
  // The longest first, so a value that contains another is hidden whole.
  List<String> longestFirst(Iterable<String> values) =>
      values.toList()..sort((a, b) => b.length.compareTo(a.length));

  final withoutPairs = longestFirst(
    _secretPairs.keys,
  ).fold(text, (result, pair) => result.replaceAll(pair, _secretPairs[pair]!));
  return longestFirst(
    _secrets,
  ).fold(withoutPairs, (result, v) => result.replaceAll(v, '***'));
}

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
    return maskDefineValues(
      line.replaceFirstMapped(_defineValue, (match) => '${match[1]}***'),
    );
  };
}

/// [flutterOutputRedactor] applied to a whole block of text.
String redactText(String text) => maskDefineValues(
  text,
).split('\n').map(flutterOutputRedactor()).nonNulls.join('\n');

/// [command] with the values of its defines hidden.
List<String> redactArguments(List<Object> command) {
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
  return arguments.map(maskDefineValues).toList();
}

/// [command] as one line for the log.
String redactCommand(List<Object> command) =>
    redactArguments(command).join(' ');

/// [text], about to be printed, without define values.
String redactForLog(String text) =>
    maskDefineValues(redactEncodedDartDefines(text));

/// Hides base64 encoded Dart defines in a line of a build tool's output.
String redactEncodedDartDefines(String line) =>
    line.replaceAllMapped(_encodedDefines, (match) => '${match[1]}***');
