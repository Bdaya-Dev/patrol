// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol_plus/src/platform/target_platform.dart';

void main() {
  group('parsePatrolTargetPlatform()', () {
    test('maps the names patrol_cli_plus passes', () {
      expect(
        parsePatrolTargetPlatform('android'),
        PatrolTargetPlatform.android,
      );
      expect(parsePatrolTargetPlatform('ios'), PatrolTargetPlatform.iOS);
      expect(parsePatrolTargetPlatform('macos'), PatrolTargetPlatform.macOS);
      expect(parsePatrolTargetPlatform('web'), PatrolTargetPlatform.web);
    });

    test('explains an old patrol_cli_plus that reports no platform', () {
      expect(
        () => parsePatrolTargetPlatform(''),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Update patrol_cli_plus'),
          ),
        ),
      );
    });
  });
}
