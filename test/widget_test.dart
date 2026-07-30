// Smoke test: l'app se construit, le splash s'affiche puis route vers
// l'onboarding (Supabase non initialise en test, le fallback est Invitation).

import 'package:flutter_test/flutter_test.dart';

import 'package:spota/main.dart';
import 'package:spota/screens/invitation.dart';
import 'package:spota/screens/splash.dart';

void main() {
  testWidgets('SpotAApp builds and routes to onboarding',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SpotAApp());
    expect(find.byType(SplashScreen), findsOneWidget);

    // Declenche le timer du splash (1,8 s) puis laisse la navigation finir.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(InvitationScreen), findsOneWidget);
  });
}
