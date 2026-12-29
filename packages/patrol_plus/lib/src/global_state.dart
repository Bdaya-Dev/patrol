// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
// This file wraps the Invoker API, which is internal to package:test.

import 'dart:async';
import 'dart:convert';

import 'package:patrol_plus/src/common.dart';

/// We need [Group] to check test hierarchy.
// ignore: implementation_imports
import 'package:test_api/src/backend/group.dart';

/// We need [GroupEntry] to check test hierarchy.
// ignore: implementation_imports
import 'package:test_api/src/backend/group_entry.dart';

/// We need [Invoker] to get the current test.
// ignore: implementation_imports
import 'package:test_api/src/backend/invoker.dart';

/// We need [LiveTest] to check test hierarchy.
// ignore: implementation_imports
import 'package:test_api/src/backend/live_test.dart';

/// We need [MessageType] to read the reason a test gives for skipping itself.
// ignore: implementation_imports
import 'package:test_api/src/backend/message.dart' show MessageType;

/// We need [Result] to tell a skipped test from a passing one.
// ignore: implementation_imports
import 'package:test_api/src/backend/state.dart' show Result;

/// Maximum test case length for ATO, after transformations, in bytes of UTF-8.
///
/// The Android Test Orchestrator names a file after the test, and Android
/// limits a file name to 255 bytes.
///
/// See https://github.com/leancodepl/patrol/issues/1725
const maxTestLength = 190;

/// The bytes [shortenTestName] ends a shortened name with: `-` and a hash.
const testNameHashLength = 9;

/// [name], or if it is longer than [maxBytes] bytes of UTF-8, its start and a
/// hash of all of it.
///
/// Tests are requested and reported by name, so names that differ only past the
/// cut must stay apart.
String shortenTestName(String name, [int maxBytes = maxTestLength]) {
  final bytes = utf8.encode(name);
  if (bytes.length <= maxBytes) {
    return name;
  }
  // The same on the VM and the web: no step leaves the exact range of a double.
  var hash = 0;
  for (final byte in bytes) {
    hash = (hash * 31 + byte) % 4294967291;
  }
  // Back to the start of the character the limit falls in.
  var end = maxBytes - testNameHashLength;
  while (bytes[end] & 0xC0 == 0x80) {
    end--;
  }
  return '${utf8.decode(bytes.sublist(0, end))}-'
      '${hash.toRadixString(16).padLeft(8, '0')}';
}

/// The name of the special internal test used to explore the test hierarchy.
/// This is a hack around https://github.com/dart-lang/test/issues/1998.
const _patrolTestExplorerName = 'patrol_test_explorer';

/// Returns true if the given test/entry name is the internal patrol test explorer.
bool isInternalTestExplorer(String name) {
  return name == _patrolTestExplorerName;
}

/// Returns true if the given entry is the internal patrol test explorer.
bool isInternalTestExplorerEntry(GroupEntry entry) {
  return isInternalTestExplorer(entry.name);
}

/// This file wraps the [Invoker] API, which is internal to package:test. We
/// want to minimize the usage of internal APIs to a minimum.

/// Returns the full name of the current test (names of all ancestor groups +
/// name of the current test).
String get currentTestFullName {
  final invoker = Invoker.current!;

  final parentGroupName = invoker.liveTest.groups.last.name;
  final testName = invoker.liveTest.individualName;

  return shortenTestName('$parentGroupName $testName');
}

/// Returns the individual name of the current test. Omits all ancestor groups.
String get currentTestIndividualName {
  return Invoker.current!.liveTest.individualName;
}

/// Returns whether the current test is passing.
///
/// True for a skipped test too: package:test counts a skip as passing. Check
/// [isCurrentTestSkipped] first.
bool get isCurrentTestPassing {
  return Invoker.current!.liveTest.state.result.isPassing;
}

/// Returns whether the current test was skipped while it ran, by
/// `markTestSkipped()`.
bool get isCurrentTestSkipped {
  return Invoker.current!.liveTest.state.result == Result.skipped;
}

final _skipReasons = Expando<String>('skip reason');

/// Starts keeping the reason the current test gives `markTestSkipped()`, for
/// [currentTestSkipReason]. package:test only emits it as a message, so it has
/// to be caught as the test runs.
void recordSkipReason() {
  final liveTest = Invoker.current!.liveTest;
  liveTest.onMessage
      .where((message) => message.type == MessageType.skip)
      .listen((message) => _skipReasons[liveTest] = message.text);
}

/// The reason the current test gave `markTestSkipped()`, if it skipped itself
/// after [recordSkipReason] was called.
String? get currentTestSkipReason => _skipReasons[Invoker.current!.liveTest];

LiveTest? _failureReportedFor;

/// Records that the develop log already has a failure entry for the current
/// test.
void markCurrentTestFailureReported() {
  _failureReportedFor = Invoker.current!.liveTest;
  markDevelopRunOutcomeReported();
}

var _developRunOutcomeReported = false;

/// Records that the develop log has the end of the run or a failure entry,
/// either of which ends the wait of `patrol mcp`.
void markDevelopRunOutcomeReported() => _developRunOutcomeReported = true;

/// Whether the develop log has the end of the run or a failure entry.
bool get isDevelopRunOutcomeReported => _developRunOutcomeReported;

var _developTestRan = false;

/// Records that a test of this develop run reached its tearDown, which a test
/// skipped by a failed `setUpAll` never does.
void markDevelopTestRan() => _developTestRan = true;

/// Whether any test of this develop run reached its tearDown.
bool get didDevelopTestRun => _developTestRan;

/// Whether the current test failed without a failure entry in the develop log,
/// which happens when a `setUp` throws and the test body never runs.
bool get isCurrentTestFailureUnreported =>
    !isCurrentTestPassing &&
    !identical(_failureReportedFor, Invoker.current!.liveTest);

/// The errors the current test has failed with so far.
List<Object> get currentTestErrors => [
  for (final error in Invoker.current!.liveTest.errors) error.error,
];

/// The failure details Patrol reports to the native runner and the CLI for the
/// test that is finishing, read in its `tearDown`.
///
/// [gathered] is what `PatrolBinding`'s `FlutterError.onError` override
/// collected while the test ran. The test's own recorded errors
/// (`LiveTest.errors`) are read here rather than passed in, so the binding
/// cannot forget them. See [failureDetails].
String? currentTestFailureDetails({
  required bool passed,
  required String? gathered,
}) => failureDetails(
  passed: passed,
  gathered: gathered,
  recorded: Invoker.current!.liveTest.errors,
);

/// `error.toString()`, or a placeholder when it throws. The details are read in
/// `tearDown` right before the test is reported to the native side, so an
/// exception here would skip that report and leave the runner waiting.
String _describe(Object error) {
  try {
    return error.toString();
  } catch (e) {
    return '${error.runtimeType} (its toString() threw ${e.runtimeType})';
  }
}

/// The most failure details Patrol sends for one test: 64 KiB, the same limit
/// androidx.test applies to a failure's stack trace (`StackTrimmer`'s
/// `MAX_TRACE_SIZE`). iOS, web and the CLI print the details unbounded.
const maxFailureDetailsLength = 64 * 1024;

/// The failure details Patrol reports to the native runner and the CLI for a
/// test that has finished.
///
/// Some failures never reach the `FlutterError.onError` override that fills
/// [gathered]: a test that times out, an error in `setUp`, an error reported
/// after the test body completed. package:test still records those in the
/// test's own errors, so [recorded] fills in when [gathered] is empty. Without
/// it the native side gets no details at all, and Android reports only
/// `AssertionError: Dart test failed: <name>` followed by `null`
/// (https://github.com/Bdaya-Dev/patrol/issues/77). The result is cut to
/// [maxFailureDetailsLength].
String? failureDetails({
  required bool passed,
  required String? gathered,
  required List<AsyncError> recorded,
}) {
  if (passed) {
    return null;
  }
  final String details;
  if (gathered != null && gathered.isNotEmpty) {
    details = gathered;
  } else if (recorded.isNotEmpty) {
    details = recorded
        .map(
          (error) =>
              '${_describe(error.error)}\n${error.stackTrace}'.trimRight(),
        )
        .join('\n\n');
  } else {
    return null;
  }
  return truncateFailureDetails(details);
}

/// Cuts [details] to [maxLength] UTF-16 code units, saying how much was left
/// out.
///
/// Never ends on the first half of a surrogate pair: a lone high surrogate
/// (half an emoji, say) is not valid Unicode, and Swift's JSONDecoder then
/// rejects the whole response, so iOS and macOS would lose the details.
String truncateFailureDetails(
  String details, {
  int maxLength = maxFailureDetailsLength,
}) {
  if (details.length <= maxLength) {
    return details;
  }
  var end = maxLength;
  final last = details.codeUnitAt(end - 1);
  if (last >= 0xD800 && last <= 0xDBFF) {
    end--;
  }
  final omitted = details.length - end;
  return '${details.substring(0, end)}\n'
      '... ($omitted more characters left out; the full error is in the '
      'device log)';
}

/// Whether [entry] runs: a test that is not skipped, or a group with such a
/// test. The test explorer does not count.
///
/// The end of a develop run is reported by the last entry that runs, because a
/// skipped test's body never runs.
bool isRunnable(GroupEntry entry) =>
    !isInternalTestExplorerEntry(entry) &&
    !entry.metadata.skip &&
    (entry is! Group || entry.entries.any(isRunnable));

/// Whether any test of the current suite runs.
bool get anyTestRuns {
  final groups = Invoker.current!.liveTest.groups;
  return groups.isNotEmpty && isRunnable(groups.first);
}

/// Resets the timeout of the current test, setUpAll or tearDownAll.
void heartbeat() => Invoker.current!.heartbeat();

/// Returns whether the current test is the last test in its immediate group.
bool get isCurrentTestLastInGroup {
  final currentTest = Invoker.current!.liveTest;

  // If no groups, this test is not considered "last" for our purposes
  if (currentTest.groups.isEmpty) {
    return false;
  }

  // Check if current test is last in the entire hierarchy
  return _isLastInHierarchy(currentTest);
}

/// Recursively checks if the current test is the last entry in the hierarchy
bool _isLastInHierarchy(LiveTest currentTest) {
  // Start from the most immediate group (last in the groups list)
  for (
    var groupIndex = currentTest.groups.length - 1;
    groupIndex >= 0;
    groupIndex--
  ) {
    final currentGroup = currentTest.groups[groupIndex];

    if (groupIndex == currentTest.groups.length - 1) {
      // This is the immediate parent group - check if current test is last test
      if (!_isLastTestInGroup(currentTest, currentGroup)) {
        return false;
      }
    } else {
      // This is a higher-level group - check if the child group is last entry
      final childGroup = currentTest.groups[groupIndex + 1];
      if (!_isLastEntryInGroup(childGroup, currentGroup)) {
        return false;
      }
    }
  }

  // If we get here, the test is last at every level of the hierarchy
  return true;
}

/// Checks if the current test is the last test in the given group
bool _isLastTestInGroup(LiveTest currentTest, Group group) {
  final lastEntryName = lastRunnableEntryName(group);
  // The current test is last only if it's the very last entry (not just last test)
  return lastEntryName != null && currentTest.individualName == lastEntryName;
}

/// Checks if the given entry (group or test) is the last entry in the parent group
bool _isLastEntryInGroup(Group entry, Group parentGroup) {
  final lastEntryName = lastRunnableEntryName(parentGroup);
  return lastEntryName != null &&
      deduplicateGroupEntryName(parentGroup.name, entry.name) == lastEntryName;
}

/// The name of the last entry of [group] that runs, relative to [group], or
/// null when none of them runs.
String? lastRunnableEntryName(Group group) {
  for (final entry in group.entries.reversed) {
    if (isRunnable(entry)) {
      return deduplicateGroupEntryName(group.name, entry.name);
    }
  }
  return null;
}
