// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the app opens on the home page', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('Sign In with Google'), findsOneWidget);
    expect(find.text('Go to the quiz'), findsOneWidget);
    expect(find.text('Send notification'), findsOneWidget);
  });
}
