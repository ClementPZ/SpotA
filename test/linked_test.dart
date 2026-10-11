// The word that a linked account worked: the screen shows its header and body
// in the player's language, and offers the one button that goes on.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/l10n/app_localizations.dart';
import 'package:spota/screens/linked.dart';
import 'package:spota/theme.dart';

void main() {
  for (final entry in {
    'en': ['YOU\'RE', 'Your spots and your crew are back.'],
    'fr': ['TE VOILÀ', 'Tes spots et ton crew sont de retour.'],
    'es': ['YA ESTÁS', 'Tus spots y tu crew han vuelto.'],
  }.entries) {
    testWidgets('the linked screen speaks ${entry.key}',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: spotTheme(),
          locale: Locale(entry.key),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const LinkedScreen(),
        ),
      );
      await tester.pump();
      expect(find.textContaining(entry.value[0], findRichText: true),
          findsWidgets);
      expect(find.text(entry.value[1]), findsOneWidget);
      expect(find.byType(SpotButton), findsOneWidget);
    });
  }
}
