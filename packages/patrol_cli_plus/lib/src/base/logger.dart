// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:io' as io;

import 'package:mason_logger/mason_logger.dart' as mason_logger;
import 'package:mason_logger/mason_logger.dart' show darkGray, lightGreen, red;
import 'package:patrol_cli_plus/src/base/redact.dart';

export 'package:mason_logger/mason_logger.dart';

/// Like [mason_logger.Progress], but not animated.
class ProgressTask implements mason_logger.Progress {
  ProgressTask(this._message, this._stdout) : _stopwatch = Stopwatch() {
    _stopwatch.start();
    _stdout.write('$_dot ${redactForLog(_message)}...\n');
  }

  final Stopwatch _stopwatch;

  final String _message;
  final io.Stdout _stdout;

  @override
  void complete([String? message]) {
    _stopwatch.stop();
    _stdout.write(
      '${lightGreen.wrap('✓')} ${redactForLog(message ?? _message)} $_time\n',
    );
  }

  @override
  void fail([String? message]) {
    _stdout.write(
      '${red.wrap('✗')} ${redactForLog(message ?? _message)} $_time\n',
    );
    _stopwatch.stop();
  }

  final _dot = '${lightGreen.wrap("•")}';

  String get _time {
    final elapsedTime = _stopwatch.elapsed.inMilliseconds;
    final displayInMilliseconds = elapsedTime < 100;
    final time = displayInMilliseconds ? elapsedTime : elapsedTime / 1000;
    final formattedTime = displayInMilliseconds
        ? '${time}ms'
        : '${time.toStringAsFixed(1)}s';
    return '${darkGray.wrap('($formattedTime)')}';
  }

  @override
  void cancel() => throw UnsupportedError('cancel() is not supported');

  @override
  void update(String update) {
    throw UnsupportedError('update() is not supported');
  }
}

/// Everything printed through it has the values of Dart defines hidden.
class Logger extends mason_logger.Logger {
  Logger({super.level = mason_logger.Level.info});

  String? _redact(String? message) =>
      message == null ? null : redactForLog(message);

  @override
  void write(String? message) => super.write(_redact(message));

  @override
  void delayed(String? message) => super.delayed(_redact(message));

  @override
  void info(String? message, {mason_logger.LogStyle? style}) =>
      super.info(_redact(message), style: style);

  @override
  void detail(String? message, {mason_logger.LogStyle? style}) =>
      super.detail(_redact(message), style: style);

  @override
  void err(String? message, {mason_logger.LogStyle? style}) =>
      super.err(_redact(message), style: style);

  @override
  void alert(String? message, {mason_logger.LogStyle? style}) =>
      super.alert(_redact(message), style: style);

  @override
  void success(String? message, {mason_logger.LogStyle? style}) =>
      super.success(_redact(message), style: style);

  mason_logger.Progress task(String message) {
    return ProgressTask(message, io.stdout);
  }

  @override
  void warn(
    String? message, {
    String tag = 'WARN',
    mason_logger.LogStyle? style,
  }) {
    super.warn(_redact(message), tag: tag);
  }
}
