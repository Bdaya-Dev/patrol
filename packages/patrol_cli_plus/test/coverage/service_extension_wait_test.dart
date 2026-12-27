import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:patrol_cli_plus/src/coverage/service_extension_wait.dart';
import 'package:test/test.dart';
import 'package:vm_service/vm_service.dart';

class _FakeSource implements ServiceExtensionSource {
  final events = StreamController<ServiceExtensionAdded>.broadcast();
  final closedCompleter = Completer<void>();
  String? existing;
  int lookupFailuresLeft = 0;
  int subscribeCalls = 0;
  int lookups = 0;

  Exception? subscribeError;

  @override
  Future<void> subscribe() async {
    subscribeCalls++;
    if (subscribeError != null) {
      throw subscribeError!;
    }
  }

  @override
  Stream<ServiceExtensionAdded> get added => events.stream;

  @override
  Future<String?> findIsolateWithExtension(String extension) async {
    lookups++;
    if (lookupFailuresLeft > 0) {
      lookupFailuresLeft--;
      throw StateError('VM not ready');
    }
    return existing;
  }

  @override
  Future<void> get closed => closedCompleter.future;
}

const _ready = 'ext.patrol.coverageReady';

void main() {
  group('waitForServiceExtension', () {
    test(
      'resolves from the event, with a single lookup and no polling',
      () async {
        final source = _FakeSource();
        final wait = waitForServiceExtension(source, extension: _ready);

        await Future<void>.delayed(const Duration(milliseconds: 20));
        source.events.add(
          const ServiceExtensionAdded(
            isolateId: 'isolates/1',
            extension: _ready,
          ),
        );

        expect(await wait, 'isolates/1');
        expect(source.subscribeCalls, 1);
        expect(source.lookups, 1, reason: 'one lookup, then only events');
      },
    );

    test('returns an extension registered before the subscription', () async {
      final source = _FakeSource()..existing = 'isolates/7';

      expect(
        await waitForServiceExtension(source, extension: _ready),
        'isolates/7',
      );
    });

    test('ignores other extensions', () async {
      final source = _FakeSource();
      final wait = waitForServiceExtension(source, extension: _ready);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      source.events
        ..add(
          const ServiceExtensionAdded(
            isolateId: 'isolates/1',
            extension: 'ext.flutter.other',
          ),
        )
        ..add(
          const ServiceExtensionAdded(
            isolateId: 'isolates/2',
            extension: _ready,
          ),
        );

      expect(await wait, 'isolates/2');
    });

    test('waits longer than the old 15 s polling window', () async {
      // The extension is registered in the test's tear-down, so for a long
      // test it appears well after the old deadline. Nothing may give up early.
      final source = _FakeSource();
      var done = false;
      late Future<String?> wait;

      fakeAsync((async) {
        wait = waitForServiceExtension(
          source,
          extension: _ready,
        ).whenComplete(() => done = true);

        async.elapse(const Duration(minutes: 20));
        expect(done, isFalse);
        source.events.add(
          const ServiceExtensionAdded(
            isolateId: 'isolates/3',
            extension: _ready,
          ),
        );
        async.flushMicrotasks();
      });

      expect(await wait, 'isolates/3');
    });

    test('returns null when the connection closes first', () async {
      final source = _FakeSource();
      final wait = waitForServiceExtension(source, extension: _ready);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      source.closedCompleter.complete();

      expect(await wait, isNull);
    });

    test('returns null on timeout', () async {
      final source = _FakeSource();

      expect(
        await waitForServiceExtension(
          source,
          extension: _ready,
          timeout: const Duration(milliseconds: 50),
        ),
        isNull,
      );
    });

    // On a fake clock: with real delays, a loaded machine could deliver the
    // event before the third lookup, which ends the retries early.
    test(
      'retries a failing lookup, then still resolves from the event',
      () async {
        final source = _FakeSource()..lookupFailuresLeft = 5;
        late Future<String?> wait;

        fakeAsync((async) {
          wait = waitForServiceExtension(source, extension: _ready);
          async.flushMicrotasks();
          expect(source.lookups, 1);
          async.elapse(const Duration(milliseconds: 499));
          expect(source.lookups, 1, reason: 'waits the 500 ms retry delay');
          async.elapse(const Duration(milliseconds: 1));
          expect(source.lookups, 2);
          async.elapse(const Duration(milliseconds: 500));
          expect(source.lookups, 3);
          async.elapse(const Duration(minutes: 1));
          expect(source.lookups, 3, reason: 'bounded retries, no polling loop');

          source.events.add(
            const ServiceExtensionAdded(
              isolateId: 'isolates/4',
              extension: _ready,
            ),
          );
          async.flushMicrotasks();
        });

        // Cancelling the subscription finishes on a real microtask.
        expect(await wait, 'isolates/4');
      },
    );

    test('an event that arrives during the lookup is not lost', () async {
      final source = _FakeSource();
      final lookupGate = Completer<void>();
      final slow = _SlowLookupSource(source, lookupGate.future);
      final wait = waitForServiceExtension(slow, extension: _ready);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      source.events.add(
        const ServiceExtensionAdded(isolateId: 'isolates/5', extension: _ready),
      );
      lookupGate.complete();

      expect(await wait, 'isolates/5');
    });
    test('stops listening to the event stream once it returns', () async {
      final source = _FakeSource();
      final wait = waitForServiceExtension(source, extension: _ready);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(source.events.hasListener, isTrue);
      source.events.add(
        const ServiceExtensionAdded(isolateId: 'isolates/1', extension: _ready),
      );
      await wait;

      expect(source.events.hasListener, isFalse);
    });

    test('stops listening after a timeout too', () async {
      final source = _FakeSource();

      await waitForServiceExtension(
        source,
        extension: _ready,
        timeout: const Duration(milliseconds: 30),
      );

      expect(source.events.hasListener, isFalse);
    });

    test('a failed subscription fails at once instead of waiting', () async {
      final source = _FakeSource()
        ..subscribeError = RPCError('streamListen', -32000, 'boom');

      await expectLater(
        waitForServiceExtension(
          source,
          extension: _ready,
        ).timeout(const Duration(seconds: 2)),
        throwsA(isA<RPCError>()),
      );
      expect(source.lookups, 0);
    });
  });

  group('subscribeIgnoringAlreadySubscribed', () {
    test('accepts a stream that is already subscribed (code 103)', () async {
      await subscribeIgnoringAlreadySubscribed(
        () async => throw RPCError(
          'streamListen',
          RPCErrorKind.kStreamAlreadySubscribed.code,
        ),
      );
    });

    test('rethrows any other RPC error', () async {
      await expectLater(
        subscribeIgnoringAlreadySubscribed(
          () async => throw RPCError(
            'streamListen',
            RPCErrorKind.kFeatureDisabled.code,
          ),
        ),
        throwsA(
          isA<RPCError>().having(
            (e) => e.code,
            'code',
            RPCErrorKind.kFeatureDisabled.code,
          ),
        ),
      );
    });

    test('rethrows every code other than 103', () async {
      for (final kind in RPCErrorKind.values.where(
        (k) => k != RPCErrorKind.kStreamAlreadySubscribed,
      )) {
        await expectLater(
          subscribeIgnoringAlreadySubscribed(
            () async => throw RPCError('streamListen', kind.code),
          ),
          throwsA(isA<RPCError>()),
          reason: kind.name,
        );
      }
    });

    test('rethrows errors that are not RPC errors', () async {
      await expectLater(
        subscribeIgnoringAlreadySubscribed(
          () async => throw StateError('socket closed'),
        ),
        throwsStateError,
      );
    });

    test('completes when the subscription succeeds', () async {
      var calls = 0;
      await subscribeIgnoringAlreadySubscribed(() async => calls++);
      expect(calls, 1);
    });
  });

  group('findCoverageMainIsolateId', () {
    late List<String> warnings;
    late _FakeSource source;

    setUp(() {
      warnings = [];
      source = _FakeSource()..existing = 'isolates/1';
    });

    Future<String?> find(Map<String, dynamic>? Function() answer) =>
        findCoverageMainIsolateId(
          source,
          callCoverageReady: (_) async => answer(),
          warn: warnings.add,
        );

    test('returns the main isolate id without a warning', () async {
      expect(
        await find(() => {'mainIsolateId': 'isolates/main'}),
        'isolates/main',
      );
      expect(warnings, isEmpty);
    });

    test('a failed wait logs only that it failed', () async {
      source.subscribeError = Exception('no stream');

      expect(await find(() => fail('must not be called')), isNull);
      expect(warnings, [
        'Could not wait for ext.patrol.coverageReady: Exception: no stream',
      ]);
    });

    test('a failed call logs only that it failed', () async {
      expect(await find(() => throw Exception('gone')), isNull);
      expect(warnings, [
        'ext.patrol.coverageReady call failed: Exception: gone',
      ]);
    });

    for (final (label, answer) in <(String, Map<String, dynamic>?)>[
      ('no body', null),
      ('no mainIsolateId', <String, dynamic>{}),
      ('a mainIsolateId that is not a string', {'mainIsolateId': 1}),
    ]) {
      test('an answer with $label logs only that', () async {
        expect(await find(() => answer), isNull);
        expect(warnings, [
          'ext.patrol.coverageReady answered without a mainIsolateId',
        ]);
      });
    }

    test('an extension that is never registered logs only that', () async {
      source
        ..existing = null
        ..closedCompleter.complete();

      expect(await find(() => fail('must not be called')), isNull);
      const expected =
          'ext.patrol.coverageReady not registered before the app exited or '
          '30 min passed';
      expect(warnings, [expected]);
    });

    test('calls the extension on the isolate that registered it', () async {
      final calledOn = <String>[];
      expect(
        await findCoverageMainIsolateId(
          source,
          callCoverageReady: (isolateId) async {
            calledOn.add(isolateId);
            return {'mainIsolateId': 'isolates/main'};
          },
          warn: warnings.add,
        ),
        'isolates/main',
      );
      expect(calledOn, ['isolates/1']);
    });
  });
}

class _SlowLookupSource implements ServiceExtensionSource {
  _SlowLookupSource(this._inner, this._gate);

  final _FakeSource _inner;
  final Future<void> _gate;

  @override
  Future<void> subscribe() => _inner.subscribe();

  @override
  Stream<ServiceExtensionAdded> get added => _inner.added;

  @override
  Future<String?> findIsolateWithExtension(String extension) async {
    await _gate;
    return await _inner.findIsolateWithExtension(extension);
  }

  @override
  Future<void> get closed => _inner.closed;
}
