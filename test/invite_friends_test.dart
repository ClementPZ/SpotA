// The invite friends step: its title and body in the player's language, the
// share button waiting for the player's code (none is loaded here, there is no
// base), and "Not now" always there to go on.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/l10n/app_localizations.dart';
import 'package:spota/screens/invite_friends.dart';
import 'package:spota/theme.dart';

void main() {
  for (final entry in {
    'en': [
      'INVITE',
      'The game starts when your friends are in. Send them your link, it brings them straight to you.',
      'Invite friends',
      'Not now',
    ],
    'fr': [
      'INVITE',
      'Le jeu commence quand tes amis sont là. Envoie-leur ton lien, il les amène directement à toi.',
      'Inviter des amis',
      'Plus tard',
    ],
    'es': [
      'INVITA',
      'El juego empieza cuando tus amigos están dentro. Envíales tu enlace, los lleva directo a ti.',
      'Invitar amigos',
      'Más tarde',
    ],
  }.entries) {
    testWidgets('the invite friends step speaks ${entry.key}',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: spotTheme(),
          locale: Locale(entry.key),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const InviteFriendsScreen(),
        ),
      );
      await tester.pump();
      expect(find.textContaining(entry.value[0], findRichText: true),
          findsWidgets);
      expect(find.text(entry.value[1]), findsOneWidget);
      expect(find.text(entry.value[2].toUpperCase()), findsOneWidget);
      expect(find.text(entry.value[3]), findsOneWidget);

      // Without a code the share button is there but does nothing.
      final share = tester.widget<SpotButton>(find.byType(SpotButton).first);
      expect(share.onPressed, isNull);
    });
  }
}
