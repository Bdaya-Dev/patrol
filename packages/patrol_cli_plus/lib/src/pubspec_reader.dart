// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
// TODO: manage immutable classes
// ignore_for_file: must_be_immutable

import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:file/file.dart';
import 'package:yaml/yaml.dart';

class PatrolPubspecConfig with Equatable {
  PatrolPubspecConfig({
    required this.flutterPackageName,
    required this.android,
    required this.ios,
    required this.macos,
    this.testDirectory = 'patrol_test',
    this.testFileSuffix = '_test.dart',
    this.screenshotOnFailure = false,
    this.emitTestManifest = false,
  });

  PatrolPubspecConfig.empty({required String flutterPackageName})
    : this(
        flutterPackageName: flutterPackageName,
        android: AndroidPubspecConfig.empty(),
        ios: IOSPubspecConfig.empty(),
        macos: MacOSPubspecConfig.empty(),
      );

  final String flutterPackageName;
  AndroidPubspecConfig android;
  IOSPubspecConfig ios;
  MacOSPubspecConfig macos;
  String testDirectory;
  String testFileSuffix;

  /// Whether patrol captures a native screenshot when a test fails (Android).
  bool screenshotOnFailure;

  /// Whether build-time test discovery + static native test codegen is enabled
  /// for this project (the persistent equivalent of the `--emit-test-manifest`
  /// CLI flag). See `patrol.emit_test_manifest` in pubspec.yaml.
  bool emitTestManifest;

  @override
  // flutterPackageName has never been part of equality; adding it would
  // change how configs compare.
  // ignore: leancode_lint/missing_equatable_props
  List<Object?> get props => [
    android,
    ios,
    macos,
    testDirectory,
    testFileSuffix,
    screenshotOnFailure,
    emitTestManifest,
  ];
}

class AndroidPubspecConfig with Equatable {
  AndroidPubspecConfig({this.packageName, this.appName, this.flavor});

  AndroidPubspecConfig.empty()
    : this(packageName: null, appName: null, flavor: null);

  String? packageName;
  String? appName;
  String? flavor;

  @override
  List<Object?> get props => [packageName, appName, flavor];
}

class IOSPubspecConfig with Equatable {
  IOSPubspecConfig({this.bundleId, this.appName, this.flavor});

  IOSPubspecConfig.empty() : this(bundleId: null, appName: null, flavor: null);

  String? bundleId;
  String? appName;
  String? flavor;

  @override
  List<Object?> get props => [bundleId, appName, flavor];
}

class MacOSPubspecConfig with Equatable {
  MacOSPubspecConfig({this.bundleId, this.appName, this.flavor});

  MacOSPubspecConfig.empty()
    : this(bundleId: null, appName: null, flavor: null);

  String? bundleId;
  String? appName;
  String? flavor;

  @override
  List<Object?> get props => [bundleId, appName, flavor];
}

/// Reads Patrol CLI configuration block from pubspec.yaml.
class PubspecReader {
  PubspecReader({required Directory projectRoot})
    : _projectRoot = projectRoot,
      _fs = projectRoot.fileSystem;

  final Directory _projectRoot;
  final FileSystem _fs;

  /// Gets the resolved version of `patrol_plus` used in the project.
  ///
  /// Reads the project's pubspec.lock. A member of a pub workspace has none of
  /// its own, and the workspace's lockfile doesn't list the members, so the
  /// version then comes from the pubspec.yaml of the `patrol_plus` package that
  /// the package configuration points to.
  String? getPatrolVersion() =>
      _versionFromLockfile() ?? _versionFromPackageConfig();

  String? _versionFromLockfile() {
    final filePath = _fs.path.join(_projectRoot.path, 'pubspec.lock');
    final file = _fs.file(filePath);

    if (!file.existsSync()) {
      return null;
    }

    final contents = file.readAsStringSync();
    if (contents.isEmpty) {
      return null;
    }

    try {
      final yaml = loadYaml(contents) as Map?;
      if (yaml == null) {
        return null;
      }

      final packages = yaml['packages'] as Map?;
      if (packages == null) {
        return null;
      }

      final patrol = packages['patrol_plus'] as Map?;
      if (patrol == null) {
        return null;
      }

      final version = patrol['version'];
      if (version == null) {
        return null;
      }

      return version.toString();
    } catch (err) {
      // Handle YAML parsing errors
      return null;
    }
  }

  String? _versionFromPackageConfig() {
    // A workspace keeps its package configuration in its root, above the member.
    var directory = _projectRoot.absolute;
    while (true) {
      final packageConfig = directory
          .childDirectory('.dart_tool')
          .childFile('package_config.json');
      if (packageConfig.existsSync()) {
        return _versionListedIn(packageConfig);
      }
      final parent = directory.parent;
      if (parent.path == directory.path) {
        return null;
      }
      directory = parent;
    }
  }

  String? _versionListedIn(File packageConfig) {
    try {
      final json = jsonDecode(packageConfig.readAsStringSync()) as Map;
      final patrol = (json['packages'] as List)
          .cast<Map<String, dynamic>>()
          .where((package) => package['name'] == 'patrol_plus')
          .firstOrNull;
      if (patrol == null) {
        return null;
      }
      // `rootUri` is relative to the package configuration file.
      final rootUri = patrol['rootUri'] as String;
      final root = _fs.path.fromUri(
        _fs.path
            .toUri(packageConfig.path)
            .resolve(rootUri.endsWith('/') ? rootUri : '$rootUri/'),
      );
      final pubspec = _fs.directory(root).childFile('pubspec.yaml');
      final yaml = loadYaml(pubspec.readAsStringSync()) as Map?;
      return yaml?['version']?.toString();
    } catch (err) {
      // An unreadable or malformed file.
      return null;
    }
  }

  PatrolPubspecConfig read() {
    final filePath = _fs.path.join(_projectRoot.path, 'pubspec.yaml');
    final file = _fs.file(filePath);

    if (!file.existsSync()) {
      throw FileSystemException("pubspec.yaml doesn't exist", filePath);
    }

    final contents = file.readAsStringSync();
    final yaml = loadYaml(contents) as Map;

    final androidConfig = AndroidPubspecConfig();
    final iosConfig = IOSPubspecConfig();
    final macosConfig = MacOSPubspecConfig();
    final config = PatrolPubspecConfig(
      flutterPackageName: yaml['name'] as String,
      android: androidConfig,
      ios: iosConfig,
      macos: macosConfig,
    );

    // This fork reads `patrol_plus`, but upstream patrol's docs still publish
    // `patrol:`. Accepting the legacy key avoids discarding a consumer's whole
    // config block (app_name, package_name, bundle ids, and with them the
    // per-platform uninstall finalizers) with no diagnostic. PubspecReader has
    // no logger, so the deprecation notice lives in the docs.
    final patrol = (yaml['patrol_plus'] ?? yaml['patrol']) as Map?;
    if (patrol == null) {
      return config;
    }

    final dynamic appName = patrol['app_name'];
    if (appName != null && appName is String?) {
      androidConfig.appName = appName;
      iosConfig.appName = appName;
      macosConfig.appName = appName;
    }
    final dynamic flavor = patrol['flavor'];
    if (flavor != null && flavor is String?) {
      config.android.flavor = flavor;
      config.ios.flavor = flavor;
    }

    final dynamic testDirectory = patrol['test_directory'];
    if (testDirectory != null && testDirectory is String) {
      config.testDirectory = testDirectory;
    }

    final dynamic testFileSuffix = patrol['test_file_suffix'];
    if (testFileSuffix != null && testFileSuffix is String) {
      config.testFileSuffix = testFileSuffix;
    }

    final dynamic screenshotOnFailure = patrol['screenshot_on_failure'];
    if (screenshotOnFailure != null && screenshotOnFailure is bool) {
      config.screenshotOnFailure = screenshotOnFailure;
    }

    final dynamic emitTestManifest = patrol['emit_test_manifest'];
    if (emitTestManifest != null && emitTestManifest is bool) {
      config.emitTestManifest = emitTestManifest;
    }

    final android = patrol['android'] as Map?;
    if (android != null) {
      config.android = androidConfig;

      final dynamic packageName = android['package_name'];
      if (packageName != null && packageName is String?) {
        androidConfig.packageName = packageName;
      }
      final dynamic appName = android['app_name'];
      if (appName != null && appName is String?) {
        androidConfig.appName = appName;
      }
      final dynamic flavor = android['flavor'];
      if (flavor != null && flavor is String?) {
        androidConfig.flavor = flavor;
      }
    }

    final ios = patrol['ios'] as Map?;
    if (ios != null) {
      config.ios = iosConfig;

      final dynamic bundleId = ios['bundle_id'];
      if (bundleId != null && bundleId is String?) {
        iosConfig.bundleId = bundleId;
      }
      final dynamic appName = ios['app_name'];
      if (appName != null && appName is String?) {
        iosConfig.appName = appName;
      }
      final dynamic flavor = ios['flavor'];
      if (flavor != null && flavor is String?) {
        iosConfig.flavor = flavor;
      }
    }

    final macos = patrol['macos'] as Map?;
    if (macos != null) {
      config.macos = macosConfig;

      final dynamic bundleId = macos['bundle_id'];
      if (bundleId != null && bundleId is String?) {
        macosConfig.bundleId = bundleId;
      }
      final dynamic appName = macos['app_name'];
      if (appName != null && appName is String?) {
        macosConfig.appName = appName;
      }
      final dynamic flavor = macos['flavor'];
      if (flavor != null && flavor is String?) {
        macosConfig.flavor = flavor;
      }
    }

    return config;
  }
}
