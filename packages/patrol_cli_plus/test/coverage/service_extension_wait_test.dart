import 'dart:async';

import 'package:patrol_cli_plus/src/coverage/service_extension_wait.dart';
import 'package:test/test.dart';

class _FakeSource implements ServiceExtensionSource {
  final events = StreamController<ServiceExtensionAdded>.broadcast();
  final closedCompleter = Completer<void>();
  String? existing;
  int lookupFailuresLeft = 0;
  int subscribeCalls = 0;
  int lookups = 0;

  @override
  Future<void> subscribe() async => subscribeCalls++;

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
      final wait = waitForServiceExtension(
        source,
        extension: _ready,
      ).whenComplete(() => done = true);

      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(done, isFalse);
      source.events.add(
        const ServiceExtensionAdded(isolateId: 'isolates/3', extension: _ready),
      );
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

    test(
      'retries a failing lookup, then still resolves from the event',
      () async {
        final source = _FakeSource()..lookupFailuresLeft = 5;
        final wait = waitForServiceExtension(
          source,
          extension: _ready,
          lookupRetryDelay: const Duration(milliseconds: 5),
        );

        await Future<void>.delayed(const Duration(milliseconds: 100));
        source.events.add(
          const ServiceExtensionAdded(
            isolateId: 'isolates/4',
            extension: _ready,
          ),
        );

        expect(await wait, 'isolates/4');
        expect(source.lookups, 3, reason: 'bounded retries, no polling loop');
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
