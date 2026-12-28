// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import 'package:file/memory.dart';
import 'package:patrol_cli_plus/src/test_results_json.dart';
import 'package:test/test.dart';

void main() {
  late MemoryFileSystem fs;

  setUp(() {
    fs = MemoryFileSystem.test();
    fs.directory('/project/patrol_test').createSync(recursive: true);
    fs.currentDirectory = '/project/patrol_test';
  });

  String prepare(String path) =>
      prepareResultsJsonPath(fs, path, rootDirectory: fs.directory('/project'));

  test('resolves a relative path against the project root', () {
    expect(prepare('out/results.json'), '/project/out/results.json');
  });

  test('keeps an absolute path', () {
    expect(prepare('/tmp/results.json'), '/tmp/results.json');
  });

  // A run that stops before it writes must not leave the last run's outcome.
  test('deletes the file of an earlier run', () {
    final old = fs.file('/project/results.json')..writeAsStringSync('{}');

    prepare('results.json');

    expect(old.existsSync(), isFalse);
  });
}
