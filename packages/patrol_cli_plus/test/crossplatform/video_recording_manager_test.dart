// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'package:patrol_cli_plus/src/crossplatform/video_recording_manager.dart';
import 'package:patrol_log_plus/patrol_log.dart';
import 'package:test/test.dart';

class _Recorder extends VideoRecordingManager {
  final calls = <String>[];

  @override
  Future<void> startRecording(String testName) async =>
      calls.add('start $testName');

  @override
  Future<void> stopRecording() async => calls.add('stop');
}

void main() {
  // A test that calls markTestSkipped() ends with a skip, not a success.
  test('stops the recording of a test that skipped itself', () async {
    final recorder = _Recorder();
    recorder.wrapOnLogEntry(null)(
      TestEntry(name: 'a_test skips', status: TestEntryStatus.start),
    );
    recorder.wrapOnLogEntry(null)(
      TestEntry(name: 'a_test skips', status: TestEntryStatus.skip),
    );
    await Future<void>.delayed(Duration.zero);

    expect(recorder.calls, ['start a_test skips', 'stop']);
  });
}
