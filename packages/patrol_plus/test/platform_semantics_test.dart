import 'package:flutter_test/flutter_test.dart';
import 'package:patrol_plus/src/binding.dart';
import 'package:patrol_plus/src/platform/patrol_app_service.dart';
import 'package:patrol_plus/src/platform/platform_automator.dart';

class _PlatformAutomator extends Fake implements PlatformAutomator {}

class _PatrolAppService extends Fake implements PatrolAppService {
  @override
  Future<String> get testExecutionRequested async => '';
}

void main() {
  PatrolBinding.ensureInitialized(_PlatformAutomator())
    ..patrolAppService = _PatrolAppService()
    ..logger = (_) {};

  testWidgets('the platform can turn semantics on during the first test', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearSemanticsEnabledTestValue);
    tester.platformDispatcher.semanticsEnabledTestValue = true;
    await tester.pump();
  });
}
