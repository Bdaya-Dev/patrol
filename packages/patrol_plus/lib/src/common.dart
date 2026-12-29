// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:convert';
import 'dart:developer';

import 'package:boolean_selector/boolean_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meta/meta.dart';
import 'package:patrol_finders_plus/patrol_finders.dart' as finders;
import 'package:patrol_log_plus/patrol_log.dart';
import 'package:patrol_plus/src/binding.dart';
import 'package:patrol_plus/src/constants.dart' as constants;
import 'package:patrol_plus/src/custom_finders/patrol_integration_tester.dart';
import 'package:patrol_plus/src/global_state.dart' as global_state;
import 'package:patrol_plus/src/native/native_automator_config.dart';
import 'package:patrol_plus/src/platform/contracts/contracts.dart';
import 'package:patrol_plus/src/platform/platform_automator.dart';
// Need Group to recreate test hierarchy.
// ignore: implementation_imports
import 'package:test_api/src/backend/group.dart';
// Need Test to recreate test hierarchy.
// ignore: implementation_imports
import 'package:test_api/src/backend/test.dart';

/// Signature for callback to [patrolTest].
typedef PatrolTesterCallback = Future<void> Function(PatrolIntegrationTester $);

/// A modification of [setUp] that works with Patrol's native automation.
void patrolSetUp(dynamic Function() body) {
  if (constants.testDiscoveryEnabled) {
    // In discovery mode bodies never run, so the setUp would only reach for
    // PatrolBinding.instance and crash. Skip registering it entirely.
    return;
  }
  setUp(() async {
    if (constants.hotRestartEnabled) {
      await body();
      return;
    }

    final currentTest = global_state.currentTestFullName;

    final requestedToExecute = await PatrolBinding.instance.patrolAppService
        .waitForExecutionRequest(currentTest);

    if (requestedToExecute) {
      await body();
    }
  });
}

/// A modification of [tearDown] that works with Patrol's native automation.
void patrolTearDown(dynamic Function() body) {
  if (constants.testDiscoveryEnabled) {
    return;
  }
  tearDown(() async {
    if (constants.hotRestartEnabled) {
      await body();
      return;
    }

    final currentTest = global_state.currentTestFullName;

    final requestedToExecute = await PatrolBinding.instance.patrolAppService
        .waitForExecutionRequest(currentTest);

    if (requestedToExecute) {
      await body();
    }
  });
}

/// Like [testWidgets], but with support for Patrol custom finders.
///
/// To customize the Patrol-specific configuration, set [config].
///
/// ### Using the default [WidgetTester]
///
/// If you need to do something using Flutter's [WidgetTester], you can access
/// it like this:
///
/// ```dart
/// patrolTest(
///    'increase counter text',
///    ($) async {
///      await $.tester.tap(find.byIcon(Icons.add));
///    },
/// );
/// ```
@isTest
void patrolTest(
  String description,
  PatrolTesterCallback callback, {
  bool? skip,
  Timeout? timeout,
  bool semanticsEnabled = true,
  TestVariant<Object?> variant = const DefaultTestVariant(),
  dynamic tags,
  finders.PatrolTesterConfig config = const finders.PatrolTesterConfig(
    printLogs: true,
  ),
  @Deprecated(
    'nativeAutomatorConfig is deprecated and will be removed in a future release. '
    'Please use platformAutomatorConfig instead.',
  )
  NativeAutomatorConfig? nativeAutomatorConfig,
  PlatformAutomatorConfig? platformAutomatorConfig,
  LiveTestWidgetsFlutterBindingFramePolicy framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive,
}) {
  if (constants.testDiscoveryEnabled) {
    // Build-time discovery (host `flutter test`): only register the test so it
    // shows up in the group tree. Do NOT initialize PatrolBinding (Live binding,
    // incompatible with the host automated binding) and do NOT run the body
    // (it would block on waitForExecutionRequest()).
    testWidgets(
      description,
      skip: skip,
      timeout: timeout,
      semanticsEnabled: semanticsEnabled,
      variant: variant,
      tags: tags,
      (_) async {},
    );
    return;
  }

  final patrolLog = PatrolLogWriter(config: {'printLogs': config.printLogs});
  if (nativeAutomatorConfig != null && platformAutomatorConfig != null) {
    throw StateError(
      'Cannot use both nativeAutomatorConfig and platformAutomatorConfig',
    );
  }
  final platformAutomator = PlatformAutomator(
    config:
        nativeAutomatorConfig?.toPlatformAutomatorConfig() ??
        platformAutomatorConfig ??
        PlatformAutomatorConfig.defaultConfig(),
  );
  final patrolBinding = PatrolBinding.ensureInitialized(platformAutomator)
    ..framePolicy = framePolicy;

  if (skip ?? false) {
    patrolLog.log(TestEntry(name: description, status: TestEntryStatus.skip));
  }
  testWidgets(
    description,
    skip: skip,
    timeout: timeout,
    semanticsEnabled: semanticsEnabled,
    variant: variant,
    tags: tags,
    (widgetTester) async {
      if (!constants.hotRestartEnabled) {
        // If Patrol's native automation feature is enabled, then this test will
        // be executed only if the native side requested it to be executed.
        // Otherwise, it returns early.

        final requestedToExecute = await patrolBinding.patrolAppService
            .waitForExecutionRequest(global_state.currentTestFullName);

        if (!requestedToExecute) {
          return;
        }
      }

      await platformAutomator.action.maybe(
        android: platformAutomator.android.configure,
        ios: platformAutomator.ios.configure,
        macos: platformAutomator.macos.configure,
        web: platformAutomator.web.configure,
      );

      patrolLog.log(
        TestEntry(
          name: global_state.currentTestFullName,
          status: TestEntryStatus.start,
        ),
      );
      final patrolTester = PatrolIntegrationTester(
        tester: widgetTester,
        config: config,
        platformAutomator: platformAutomator,
      );
      try {
        await callback(patrolTester);
      } catch (_) {
        // Capture the failing screen before teardown pumps the next frame.
        if (constants.screenshotOnFailureEnabled) {
          await patrolTester.takeNativeScreenshot('failure');
        }
        if (constants.hotRestartEnabled) {
          patrolLog.log(
            TestEntry(
              name: global_state.currentTestFullName,
              status: TestEntryStatus.failure,
            ),
          );
          global_state.markCurrentTestFailureReported();
        }
        rethrow;
      } finally {
        // A screen recording the test started and never stopped -- because it
        // threw before reaching stopScreenRecording(), or simply forgot -- would
        // keep `screenrecord` running on the device after the test, and the
        // native automator outlives every test. Stop it here so the next test
        // starts clean. stopAbandonedScreenRecording() swallows every error --
        // including a dropped connection when the app itself crashed -- so it
        // cannot mask the test's own failure.
        await platformAutomator.action.maybe(
          android: platformAutomator.android.stopAbandonedScreenRecording,
        );
      }

      // In develop mode the exception gatherer is off, so exceptions the
      // framework catches (e.g. from `onPressed`) are never reported. The full
      // stack is dumped to the console by `PatrolBinding.reportExceptionNoticed`
      // (forwarded by `patrol develop`); log a short failure entry here for the
      // structured status, without ending the Hot Restart session.
      void reportDevelopException() {
        final caughtException = patrolBinding.takeException();
        if (caughtException == null) {
          return;
        }
        patrolLog.log(
          TestEntry(
            name: global_state.currentTestFullName,
            status: TestEntryStatus.failure,
            error: caughtException.toString(),
          ),
        );
        global_state.markCurrentTestFailureReported();
      }

      if (constants.hotRestartEnabled) {
        // Pump once so exceptions from in-flight gesture callbacks are recorded
        // by the framework before we read them.
        await widgetTester.pump();
        reportDevelopException();
      }

      if (debugDefaultTargetPlatformOverride !=
          patrolBinding.workaroundDebugDefaultTargetPlatformOverride) {
        debugDefaultTargetPlatformOverride =
            patrolBinding.workaroundDebugDefaultTargetPlatformOverride;
      }

      if (constants.hotRestartEnabled &&
          global_state.isCurrentTestLastInGroup) {
        // A failing test does not get here.
        logDevelopRunEnd(patrolLog);
        // Wait indefinitely in develop mode after the last test. The app stays
        // interactive here, so keep reporting exceptions (e.g. from manual taps
        // while iterating) as they happen instead of losing them.
        while (true) {
          await widgetTester.pump();
          reportDevelopException();
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }
    },
  );
}

/// Logs that every test of a develop run has run, which `patrol develop` and
/// `patrol mcp` wait for.
@internal
void logDevelopRunEnd(PatrolLogWriter patrolLog) {
  patrolLog
    ..log(
      LogEntry(
        message:
            'All tests were executed. Press "r" to start again or "q" to quit',
      ),
    )
    ..log(ConfigEntry(config: const {ConfigEntry.developCompletedKey: true}));
  global_state.markDevelopRunOutcomeReported();
}

/// Creates a DartGroupEntry by visiting the subgroups of [parentGroup].
///
/// The initial [parentGroup] is the implicit, unnamed top-level [Group] present
/// in every test case.
///
/// The native side names a test by joining the names of its entries with a
/// space, which must give [global_state.shortenTestName] of the test's full
/// name. A group too long to start such a name gets no entry of its own: its
/// tests and groups are listed in the entry above it.
@internal
DartGroupEntry createDartTestGroup(
  Group parentGroup, {
  String name = '',
  int level = 0,
  int maxTestCaseLength = global_state.maxTestLength,
  String? tags,
  String? excludeTags,
}) {
  final groupDTO = DartGroupEntry(
    name: name,
    type: GroupEntryType.group,
    entries: [],
    skip: parentGroup.metadata.skip,
    tags: parentGroup.metadata.tags.toList(),
  );
  _addEntries(
    groupDTO,
    parentGroup,
    prefix: parentGroup.name,
    level: level,
    maxTestCaseLength: maxTestCaseLength,
    tags: tags,
    excludeTags: excludeTags,
  );
  return groupDTO;
}

/// Adds the entries of [parentGroup] to [groupDTO], whose full name is
/// [prefix].
void _addEntries(
  DartGroupEntry groupDTO,
  Group parentGroup, {
  required String prefix,
  required int level,
  required int maxTestCaseLength,
  required String? tags,
  required String? excludeTags,
}) {
  String relative(String fullName) =>
      prefix.isEmpty ? fullName : deduplicateGroupEntryName(prefix, fullName);

  for (final entry in parentGroup.entries) {
    switch (entry) {
      case Test _:
        if (entry.name == 'patrol_test_explorer') {
          // Ignore the bogus test that is used to discover the test structure.
          continue;
        }

        if (level < 1) {
          throw StateError('Test is not allowed to be defined at level $level');
        }

        if (tags != null) {
          final includeTagsSelector = BooleanSelector.parse(tags);

          // If the user provided tags, skip tests that don't match all of them.
          if (!includeTagsSelector.evaluate(entry.metadata.tags.contains)) {
            continue;
          }
        }

        if (excludeTags != null) {
          final excludeTagsSelector = BooleanSelector.parse(excludeTags);

          // Skip tests that do match any tags the user wants to exclude.
          if (excludeTagsSelector.evaluate(entry.metadata.tags.contains)) {
            continue;
          }
        }

        groupDTO.entries.add(
          DartGroupEntry(
            name: relative(
              global_state.shortenTestName(entry.name, maxTestCaseLength),
            ),
            type: GroupEntryType.test,
            entries: [],
            skip: entry.metadata.skip,
            tags: entry.metadata.tags.toList(),
          ),
        );

      case Group _:
        // A shortened name below this group starts with the group's name and a
        // space only if both fit before the hash.
        final fits =
            utf8.encode(entry.name).length <
            maxTestCaseLength - global_state.testNameHashLength;
        if (fits) {
          groupDTO.entries.add(
            createDartTestGroup(
              entry,
              name: relative(entry.name),
              level: level + 1,
              maxTestCaseLength: maxTestCaseLength,
              tags: tags,
              excludeTags: excludeTags,
            ),
          );
        } else if (level > 0) {
          _addEntries(
            groupDTO,
            entry,
            prefix: prefix,
            level: level + 1,
            maxTestCaseLength: maxTestCaseLength,
            tags: tags,
            excludeTags: excludeTags,
          );
        } else {
          // A test needs a named entry above it, and this one is the file.
          throw StateError(
            'The path of this test file is too long: ${entry.name}',
          );
        }
    }
  }
}

/// Not allowed in a test name, which becomes a file name on the device.
const _pathSeparator = '/';

/// Returns full names of tests in [group] that contain [_pathSeparator].
@internal
List<String> namesWithPathSeparator(DartGroupEntry group) =>
    _namesWithPathSeparator(group, '');

/// Joins names with a space, like the native side does.
List<String> _namesWithPathSeparator(DartGroupEntry group, String parentName) {
  final invalidNames = <String>[];

  for (final entry in group.entries) {
    final fullName = parentName.isEmpty
        ? entry.name
        : '$parentName ${entry.name}';

    switch (entry.type) {
      case GroupEntryType.test:
        if (fullName.contains(_pathSeparator)) {
          invalidNames.add(fullName);
        }
      case GroupEntryType.group:
        invalidNames.addAll(_namesWithPathSeparator(entry, fullName));
    }
  }

  return invalidNames;
}

/// Builds the error message for [invalidNames].
@internal
String pathSeparatorNameError(List<String> invalidNames) =>
    "Test names must not contain '$_pathSeparator', but these do:\n"
    '${invalidNames.map((e) => '  \u2022 $e').join('\n')}'
    "\n\nRemove '$_pathSeparator' from the patrolTest() description or from the "
    'group() name it sits in.';

/// Allows for retrieving the name of a GroupEntry by stripping the names of all ancestor groups.
///
/// Example:
/// parentName = 'example_test myGroup'
/// currentName = 'example_test myGroup myTest'
/// should return 'myTest'
@internal
String deduplicateGroupEntryName(String parentName, String currentName) {
  return currentName.substring(parentName.length + 1, currentName.length);
}

/// Recursively prints the structure of the test suite and reports test count
/// of the top-most group
@internal
int reportGroupStructure(DartGroupEntry group, {int indentation = 0}) {
  var testCount = group.type == GroupEntryType.test ? 1 : 0;

  final indent = ' ' * indentation;
  final tag = group.type == GroupEntryType.group ? 'group' : 'test';
  debugPrint("$indent-- $tag: '${group.name}'");

  for (final entry in group.entries) {
    if (entry.type == GroupEntryType.test) {
      ++testCount;
      debugPrint("$indent     -- test: '${entry.name}'");
    } else {
      for (final subgroup in entry.entries) {
        testCount += reportGroupStructure(
          subgroup,
          indentation: indentation + 5,
        );
      }
    }
  }

  if (indentation == 0) {
    postEvent('testCount', {'testCount': testCount});
  }

  return testCount;
}
