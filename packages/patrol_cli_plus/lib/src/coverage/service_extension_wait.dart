// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:async';

import 'package:vm_service/vm_service.dart';

/// How long [waitForServiceExtension] waits for a test to finish and register
/// its extension. The wait also ends when the app exits.
const defaultServiceExtensionTimeout = Duration(minutes: 30);

/// A service extension registered on an isolate.
class ServiceExtensionAdded {
  const ServiceExtensionAdded({
    required this.isolateId,
    required this.extension,
  });

  final String isolateId;
  final String extension;
}

/// The part of a VM service connection [waitForServiceExtension] needs.
///
/// Kept small so the wait logic can be tested without a VM service.
abstract interface class ServiceExtensionSource {
  /// Starts delivery of [added] events. Safe to call more than once.
  Future<void> subscribe();

  /// `ServiceExtensionAdded` events, in the order the VM sent them.
  Stream<ServiceExtensionAdded> get added;

  /// Id of an isolate that has already registered [extension], or null.
  Future<String?> findIsolateWithExtension(String extension);

  /// Completes when the connection closes (the app exited or was killed).
  Future<void> get closed;
}

/// [ServiceExtensionSource] backed by a real [VmService] connection.
class VmServiceExtensionSource implements ServiceExtensionSource {
  VmServiceExtensionSource(this._service);

  final VmService _service;

  @override
  Future<void> subscribe() => subscribeIgnoringAlreadySubscribed(
    () => _service.streamListen(EventStreams.kIsolate),
  );

  @override
  Stream<ServiceExtensionAdded> get added => _service.onIsolateEvent
      .where(
        (event) =>
            event.kind == EventKind.kServiceExtensionAdded &&
            event.isolate?.id != null &&
            event.extensionRPC != null,
      )
      .map(
        (event) => ServiceExtensionAdded(
          isolateId: event.isolate!.id!,
          extension: event.extensionRPC!,
        ),
      );

  @override
  Future<String?> findIsolateWithExtension(String extension) async {
    final vm = await _service.getVM();
    for (final isolateRef in vm.isolates ?? <IsolateRef>[]) {
      final isolate = await _service.getIsolate(isolateRef.id!);
      if (isolate.extensionRPCs?.contains(extension) ?? false) {
        return isolateRef.id;
      }
    }
    return null;
  }

  @override
  Future<void> get closed => _service.onDone;
}

/// Runs [listen] (a `streamListen` call) and treats only the VM service's
/// "stream already subscribed" error (code 103) as success.
///
/// Any other error is rethrown. Swallowing it would leave the caller waiting
/// for events that never arrive until its timeout, 30 minutes by default.
Future<void> subscribeIgnoringAlreadySubscribed(
  Future<Object?> Function() listen,
) async {
  try {
    await listen();
  } on RPCError catch (e) {
    if (e.code != RPCErrorKind.kStreamAlreadySubscribed.code) {
      rethrow;
    }
  }
}

/// Returns the id of the isolate that registers [extension], or null if the
/// connection closes or [timeout] passes first.
///
/// Throws at once if [ServiceExtensionSource.subscribe] fails.
///
/// Waits for the VM's `ServiceExtensionAdded` event instead of polling
/// `getVM`/`getIsolate`. Each `getIsolate` answer lists every library the app
/// loaded, so polling every 500 ms moves a lot of data over the adb forward
/// during the test itself, and it gave up after 15 s, long before a longer test
/// registers the extension in its tear-down. One lookup after subscribing
/// covers an extension that was registered before the subscription.
Future<String?> waitForServiceExtension(
  ServiceExtensionSource source, {
  required String extension,
  Duration timeout = defaultServiceExtensionTimeout,
  int lookupAttempts = 3,
  Duration lookupRetryDelay = const Duration(milliseconds: 500),
}) async {
  final result = Completer<String?>();

  await source.subscribe();
  final subscription = source.added
      .where((event) => event.extension == extension)
      .listen((event) {
        if (!result.isCompleted) {
          result.complete(event.isolateId);
        }
      });
  unawaited(
    source.closed.then<void>(
      (_) {
        if (!result.isCompleted) {
          result.complete(null);
        }
      },
      onError: (Object _) {
        if (!result.isCompleted) {
          result.complete(null);
        }
      },
    ),
  );

  // After subscribing, so an extension added in between is not missed. A VM
  // that is not ready yet fails the lookup; try a few times, then rely on the
  // event.
  for (
    var attempt = 0;
    attempt < lookupAttempts && !result.isCompleted;
    attempt++
  ) {
    try {
      final existing = await source.findIsolateWithExtension(extension);
      if (existing != null && !result.isCompleted) {
        result.complete(existing);
      }
      break;
    } on Object {
      await Future<void>.delayed(lookupRetryDelay);
    }
  }

  try {
    return await result.future.timeout(timeout, onTimeout: () => null);
  } finally {
    await subscription.cancel();
  }
}

/// Returns the id of the app's main isolate, which the app sends back when
/// `ext.patrol.coverageReady` is called, or null if it can't be had. A null
/// result comes with exactly one [warn] call that says why.
Future<String?> findCoverageMainIsolateId(
  ServiceExtensionSource source, {
  required Future<Map<String, dynamic>?> Function(String isolateId)
  callCoverageReady,
  required void Function(String message) warn,
}) async {
  // Wait for the app to register ext.patrol.coverageReady (it does so in the
  // test's tear-down). This listens for the VM's ServiceExtensionAdded event
  // instead of polling getVM/getIsolate: each getIsolate answer lists every
  // library of the app, and polling every 500 ms during the test moved that
  // over the adb forward, and gave up after 15 s, so a test longer than that
  // never had its coverage collected.
  final String? readyIsolateId;
  try {
    readyIsolateId = await waitForServiceExtension(
      source,
      extension: 'ext.patrol.coverageReady',
    );
  } on Exception catch (e) {
    warn('Could not wait for ext.patrol.coverageReady: $e');
    return null;
  }
  if (readyIsolateId == null) {
    warn(
      'ext.patrol.coverageReady not registered before the app exited or '
      '${defaultServiceExtensionTimeout.inMinutes} min passed',
    );
    return null;
  }
  try {
    final mainIsolateId = (await callCoverageReady(
      readyIsolateId,
    ))?['mainIsolateId'];
    if (mainIsolateId is String) {
      return mainIsolateId;
    }
    warn('ext.patrol.coverageReady answered without a mainIsolateId');
  } on Exception catch (e) {
    warn('ext.patrol.coverageReady call failed: $e');
  }
  return null;
}
