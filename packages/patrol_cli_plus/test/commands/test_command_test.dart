// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'package:patrol_cli_plus/src/commands/test.dart';
import 'package:test/test.dart';

void main() {
  group(
    'shouldWarnTraceAuthFlowCombo decides whether --web-trace + an auth flow '
    'needs the plaintext-secret warning',
    () {
      test('warns: trace + declarative --web-auth-flow', () {
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: 'on',
            authFlow: 'oidc:...',
            authFlowModule: null,
          ),
          isTrue,
        );
      });

      test('warns: trace + the --web-auth-flow-module escape hatch', () {
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: 'on',
            authFlow: null,
            authFlowModule: 'auth_flow.ts',
          ),
          isTrue,
        );
      });

      test('does not warn: no trace at all', () {
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: null,
            authFlow: 'oidc:...',
            authFlowModule: null,
          ),
          isFalse,
        );
      });

      test('does not warn: trace without any auth flow', () {
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: 'on',
            authFlow: null,
            authFlowModule: null,
          ),
          isFalse,
        );
      });

      test('does not warn: neither trace nor an auth flow', () {
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: null,
            authFlow: null,
            authFlowModule: null,
          ),
          isFalse,
        );
      });

      test('warns: trace + --web-smoke-flow-module', () {
        // PR #66 review round 2: --web-smoke-flow-module drives a real,
        // often signed-in flow against a deployed URL -- the same
        // plaintext-in-trace risk as the two auth-flow mechanisms above.
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: 'on',
            authFlow: null,
            authFlowModule: null,
            smokeFlowModule: 'smoke_flow.ts',
          ),
          isTrue,
        );
      });

      test("does not warn: trace == 'off' even with an auth flow set", () {
        // 'off' is itself one of --web-trace's allowed values and means no
        // trace file is produced at all -- there is nothing for a secret to
        // leak into, so this must not warn despite trace being non-null.
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: 'off',
            authFlow: 'oidc:...',
            authFlowModule: null,
          ),
          isFalse,
        );
      });
    },
  );

  group('mergeRedactSelectorArgs', () {
    test('is null when --web-redact-selector was not given', () {
      expect(mergeRedactSelectorArgs([]), isNull);
    });

    test('passes a single array through', () {
      expect(
        mergeRedactSelectorArgs(['["[data-sensitive]"]']),
        '["[data-sensitive]"]',
      );
    });

    // A second use used to replace the first, so only #cvv was masked.
    test('combines the arrays of every use, in order', () {
      expect(
        mergeRedactSelectorArgs(['["#iban"]', '["#cvv", "input[type=tel]"]']),
        '["#iban","#cvv","input[type=tel]"]',
      );
    });

    test('keeps selectors that contain commas whole', () {
      expect(mergeRedactSelectorArgs(['["#a, #b"]']), '["#a, #b"]');
    });

    test('rejects a value that is not JSON', () {
      expect(
        () => mergeRedactSelectorArgs(['#iban']),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('#iban'),
          ),
        ),
      );
    });

    test('rejects JSON that is not an array of strings', () {
      expect(
        () => mergeRedactSelectorArgs(['{"selector": "#iban"}']),
        throwsFormatException,
      );
      expect(() => mergeRedactSelectorArgs(['[1]']), throwsFormatException);
    });
  });

  group('shouldWarnCustomFlowFillSteps', () {
    test('warns for a custom auth flow module', () {
      expect(
        shouldWarnCustomFlowFillSteps(
          authFlowModule: 'auth.ts',
          smokeFlowModule: null,
        ),
        isTrue,
      );
    });

    test('warns for a custom smoke flow module', () {
      expect(
        shouldWarnCustomFlowFillSteps(
          authFlowModule: null,
          smokeFlowModule: 'smoke.ts',
        ),
        isTrue,
      );
    });

    test('stays quiet without a custom module', () {
      expect(
        shouldWarnCustomFlowFillSteps(
          authFlowModule: null,
          smokeFlowModule: null,
        ),
        isFalse,
      );
    });
  });

  // The web runner inherits PATROL_WEB_* variables the caller already set,
  // so a trace or flow given only through the environment still applies.
  group('warnings read the inherited environment', () {
    test('a trace from the environment with an auth flow flag warns', () {
      expect(
        shouldWarnTraceAuthFlowCombo(
          trace: null,
          authFlow: 'oidc',
          authFlowModule: null,
          environment: {'PATROL_WEB_TRACE': 'on'},
        ),
        isTrue,
      );
    });

    test(
      'a smoke flow module from the environment with a trace flag warns',
      () {
        expect(
          shouldWarnTraceAuthFlowCombo(
            trace: 'on',
            authFlow: null,
            authFlowModule: null,
            environment: {'PATROL_WEB_SMOKE_FLOW_MODULE': 'smoke.ts'},
          ),
          isTrue,
        );
        expect(
          shouldWarnCustomFlowFillSteps(
            authFlowModule: null,
            smokeFlowModule: null,
            environment: {'PATROL_WEB_SMOKE_FLOW_MODULE': 'smoke.ts'},
          ),
          isTrue,
        );
      },
    );

    test('the flag wins over the environment', () {
      expect(
        shouldWarnTraceAuthFlowCombo(
          trace: 'off',
          authFlow: 'oidc',
          authFlowModule: null,
          environment: {'PATROL_WEB_TRACE': 'on'},
        ),
        isFalse,
      );
    });

    test('an empty variable counts as unset', () {
      expect(
        shouldWarnTraceAuthFlowCombo(
          trace: 'on',
          authFlow: null,
          authFlowModule: null,
          environment: {'PATROL_WEB_AUTH_FLOW': ''},
        ),
        isFalse,
      );
    });
  });
}
