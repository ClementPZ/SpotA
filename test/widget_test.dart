// Smoke test: the app builds, the splash shows, then it routes to onboarding
// (Supabase is not initialized in test, so the fallback is Invitation).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/main.dart';
import 'package:spota/screens/invitation.dart';
import 'package:spota/screens/splash.dart';
import 'package:spota/theme.dart';

void main() {
  testWidgets('SpotAApp builds and routes to onboarding',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SpotAApp());
    expect(find.byType(SplashScreen), findsOneWidget);

    // Let the splash play its second, then the navigation finish.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(InvitationScreen), findsOneWidget);
  });

  testWidgets('a tap cuts the splash short', (WidgetTester tester) async {
    await tester.pumpWidget(const SpotAApp());

    // Untouched, the splash is still there a fifth of the way in.
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(SplashScreen), findsOneWidget);

    // Tapped, it routes without waiting out the rest of the beat. Pumped by
    // hand rather than settled: pumpAndSettle would run the splash's own
    // controller to its end and pass whether the tap worked or not. 200 plus
    // 400 ms never reaches the 1000 ms beat.
    await tester.tap(find.byType(SplashScreen));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(InvitationScreen), findsOneWidget);
  });

  testWidgets('a dialog title is white, not the dark ink of a headline',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: spotTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(title: Text('Delete?')),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    final style = tester
        .widget<DefaultTextStyle>(
          find
              .ancestor(
                of: find.text('Delete?'),
                matching: find.byType(DefaultTextStyle),
              )
              .first,
        )
        .style;
    expect(style.color, SpotColors.pureWhite);
  });
}
