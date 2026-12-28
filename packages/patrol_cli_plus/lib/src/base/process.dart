// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';
import 'dart:convert' show Encoding, LineSplitter, Utf8Decoder;
import 'dart:io'
    show
        Process,
        ProcessException,
        ProcessResult,
        ProcessStartMode,
        systemEncoding;

import 'package:dispose_scope/dispose_scope.dart';
import 'package:file/local.dart';
import 'package:patrol_cli_plus/src/base/logger.dart';
import 'package:patrol_cli_plus/src/base/redact.dart';
import 'package:patrol_cli_plus/src/dart_defines_reader.dart';
import 'package:process/process.dart';

class LoggingLocalProcessManager extends LocalProcessManager {
  const LoggingLocalProcessManager({required Logger logger}) : _logger = logger;

  final Logger _logger;

  @override
  Future<Process> start(
    List<Object> command, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment = true,
    bool runInShell = false,
    ProcessStartMode mode = ProcessStartMode.normal,
  }) {
    _prepare(command, workingDirectory, environment);
    return _redactingFailure(
      command,
      () => super.start(
        command,
        workingDirectory: workingDirectory,
        environment: environment,
        includeParentEnvironment: includeParentEnvironment,
        runInShell: runInShell,
        mode: mode,
      ),
    );
  }

  @override
  Future<ProcessResult> run(
    List<Object> command, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment = true,
    bool runInShell = false,
    Encoding? stdoutEncoding = systemEncoding,
    Encoding? stderrEncoding = systemEncoding,
  }) {
    _prepare(command, workingDirectory, environment);
    return _redactingFailure(
      command,
      () => super.run(
        command,
        workingDirectory: workingDirectory,
        environment: environment,
        includeParentEnvironment: includeParentEnvironment,
        runInShell: runInShell,
        stdoutEncoding: stdoutEncoding,
        stderrEncoding: stderrEncoding,
      ),
    );
  }

  void _prepare(
    List<Object> command,
    String? workingDirectory,
    Map<String, String>? environment,
  ) {
    rememberDefines(
      command,
      environment: environment,
      readDefineFile: (path) {
        const fs = LocalFileSystem();
        final root = fs.directory(workingDirectory ?? fs.currentDirectory.path);
        return DartDefinesReader(
          projectRoot: root,
        ).extractDartDefineConfigJsonMap([
          if (fs.path.isAbsolute(path)) path else fs.path.join(root.path, path),
        ]);
      },
    );
    if (_logger.level == Level.verbose) {
      _logger.detail(cyan.wrap('\$ ${redactCommand(command)}'));
    }
  }

  /// A [ProcessException] prints the whole command line, and the commands log
  /// it themselves, so it leaves here without the define values.
  Future<T> _redactingFailure<T>(
    List<Object> command,
    Future<T> Function() body,
  ) async {
    try {
      return await body();
    } on ProcessException catch (err, st) {
      Error.throwWithStackTrace(
        ProcessException(
          err.executable,
          redactArguments(err.arguments),
          redactText(err.message),
          err.errorCode,
        ),
        st,
      );
    }
  }
}

extension ProcessListeners on Process {
  StreamSubscription<void> listenStdOut(
    void Function(String) onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .map(redactOutputLine)
        .listen(
          onData,
          onError: onError,
          onDone: onDone,
          cancelOnError: cancelOnError,
        );
  }

  StreamSubscription<void> listenStdErr(
    void Function(String) onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .map(redactOutputLine)
        .listen(
          onData,
          onError: onError,
          onDone: onDone,
          cancelOnError: cancelOnError,
        );
  }
}

extension ProcessDisposers on Process {
  void disposed(DisposeScope disposeScope) {
    disposeScope.addDispose(kill);
  }
}

extension ProcessResultX on ProcessResult {
  /// A shortcut to avoid typing `as String` every time.
  ///
  /// If [stdout] is not a String, this will crash.
  String get stdOut => stdout as String;

  /// A shortcut to avoid typing `as String` every time.
  ///
  /// If [stderr] is not a String, this will crash.
  String get stdErr => stderr as String;
}
