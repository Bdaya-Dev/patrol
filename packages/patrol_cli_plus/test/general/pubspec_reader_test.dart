// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'package:file/file.dart';
import 'package:file/memory.dart';
import 'package:patrol_cli_plus/src/base/extensions/platform.dart';
import 'package:patrol_cli_plus/src/pubspec_reader.dart';
import 'package:platform/platform.dart';
import 'package:test/test.dart';

import '../src/common.dart';

const _pubspecBase = '''
name: example
description: A new Flutter project.
publish_to: none
version: 1.0.0+1
''';

void main() {
  _test(initFakePlatform(Platform.macOS));
  _test(initFakePlatform(Platform.windows));
}

void _test(Platform platform) {
  group('PubspecReader', () {
    late PubspecReader reader;
    late FileSystem fs;

    setUp(() {
      fs = MemoryFileSystem.test(style: platform.fileSystemStyle);
      final wd = fs.directory(fs.path.join('projects', 'awesome_app'))
        ..createSync(recursive: true);
      fs.currentDirectory = wd;

      reader = PubspecReader(projectRoot: fs.currentDirectory);
    });

    group('getPatrolVersion() in a pub workspace', () {
      late PubspecReader memberReader;

      setUp(() {
        final member = fs.directory(fs.path.join('workspace', 'apps', 'app'))
          ..createSync(recursive: true);
        memberReader = PubspecReader(projectRoot: member);
      });

      void writePackageConfig(String contents) {
        fs.file(fs.path.join('workspace', '.dart_tool', 'package_config.json'))
          ..createSync(recursive: true)
          ..writeAsStringSync(contents);
      }

      void writePatrolAt(String rootUri) {
        writePackageConfig('''
{"configVersion": 2, "packages": [
  {"name": "patrol_plus", "rootUri": "$rootUri", "packageUri": "lib/"}
]}
''');
      }

      void writeFile(List<String> path, String contents) {
        fs.file(fs.path.joinAll(path))
          ..createSync(recursive: true)
          ..writeAsStringSync(contents);
      }

      test('reads the version of a patrol_plus package in the workspace', () {
        writePatrolAt('../packages/patrol_plus');
        writeFile([
          'workspace',
          'packages',
          'patrol_plus',
          'pubspec.yaml',
        ], 'name: patrol_plus\nversion: 6.1.0\n');

        expect(memberReader.getPatrolVersion(), '6.1.0');
      });

      test('reads the version of a hosted patrol_plus package', () {
        final hosted = fs.directory(fs.path.join('cache', 'patrol_plus-6.0.0'))
          ..createSync(recursive: true);
        writePatrolAt('${fs.path.toUri(hosted.absolute.path)}');
        hosted
            .childFile('pubspec.yaml')
            .writeAsStringSync('name: patrol_plus\nversion: 6.0.0\n');

        expect(memberReader.getPatrolVersion(), '6.0.0');
      });

      test('prefers the pubspec.lock of the project', () {
        writePatrolAt('../packages/patrol_plus');
        writeFile([
          'workspace',
          'packages',
          'patrol_plus',
          'pubspec.yaml',
        ], 'version: 6.1.0\n');
        writeFile([
          'workspace',
          'apps',
          'app',
          'pubspec.lock',
        ], 'packages:\n  patrol_plus:\n    version: "6.0.0"\n');

        expect(memberReader.getPatrolVersion(), '6.0.0');
      });

      test('returns null when the workspace does not use patrol_plus', () {
        writePackageConfig('{"configVersion": 2, "packages": []}');

        expect(memberReader.getPatrolVersion(), isNull);
      });

      test('returns null when the package configuration is invalid', () {
        writePackageConfig('not json');

        expect(memberReader.getPatrolVersion(), isNull);
      });
    });

    group('read()', () {
      test('returns empty config when `patrol` block does not exist', () {
        fs.file('pubspec.yaml').writeAsStringSync(_pubspecBase);

        expect(
          reader.read(),
          equals(PatrolPubspecConfig.empty(flutterPackageName: 'example')),
        );
      });

      test('reads top-level arguments', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  app_name: Example
  flavor: dev
''');

        expect(reader.read().android.appName, equals('Example'));
        expect(reader.read().ios.appName, equals('Example'));
        expect(reader.read().android.flavor, equals('dev'));
        expect(reader.read().ios.flavor, equals('dev'));
      });

      test('emit_test_manifest defaults to false', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  app_name: Example
''');

        expect(reader.read().emitTestManifest, isFalse);
      });

      test('reads emit_test_manifest', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  emit_test_manifest: true
''');

        expect(reader.read().emitTestManifest, isTrue);
      });

      test('reads `android` block', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  android:
    app_name: Example
    package_name: com.example.app
''');

        expect(reader.read().android.appName, equals('Example'));
        expect(reader.read().android.packageName, equals('com.example.app'));
      });

      test('reads `ios` block', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  ios:
    app_name: The Example
    bundle_id: com.example.ExampleApp
''');

        expect(reader.read().ios.appName, equals('The Example'));
        expect(reader.read().ios.bundleId, equals('com.example.ExampleApp'));
      });

      test('defaults `screenshot_on_failure` to false when absent', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  app_name: Example
''');

        expect(reader.read().screenshotOnFailure, isFalse);
      });

      test('reads `screenshot_on_failure`', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  app_name: Example
  screenshot_on_failure: true
''');

        expect(reader.read().screenshotOnFailure, isTrue);
      });

      test('overrides global values with platform-specific ones', () {
        fs.file('pubspec.yaml').writeAsStringSync('''
$_pubspecBase
patrol_plus:
  app_name: Example
  flavor: dev
  android:
    package_name: com.example.app
    flavor: devAndroid
  ios:
    app_name: The Example
    bundle_id: com.example.ExampleApp
    flavor: devApple
''');

        expect(reader.read().android.appName, equals('Example'));
        expect(reader.read().android.packageName, equals('com.example.app'));
        expect(reader.read().android.flavor, equals('devAndroid'));
        expect(reader.read().ios.appName, equals('The Example'));
        expect(reader.read().ios.bundleId, equals('com.example.ExampleApp'));
        expect(reader.read().ios.flavor, equals('devApple'));
      });
    });
  });
}
