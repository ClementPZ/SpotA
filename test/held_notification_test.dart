// The line under the dare when the gate holds a notification back: it names
// what posting will show, who did what on whose spot, never a generic word.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/l10n/app_localizations.dart';
import 'package:spota/notification_routes.dart';

HeldNotification _held(
  String kind, {
  String? actor = 'Léa',
  String? emoji,
  bool mine = false,
  String route = 'spot',
}) =>
    HeldNotification(
      tap: NotificationTap(
        route: route,
        spotId: 's1',
        kind: kind,
        actor: actor,
        emoji: emoji,
      ),
      ownerName: 'Sam',
      mine: mine,
    );

void main() {
  late AppLocalizations fr;

  setUpAll(() async {
    fr = await AppLocalizations.delegate.load(const Locale('fr'));
  });

  test('a post names the poster', () {
    expect(_held('post', actor: 'Sam').line(fr),
        'Poste ton spot pour voir le spot de Sam');
  });

  test('a comment names who and on whose spot', () {
    expect(_held('comment', route: 'comments', mine: true).line(fr),
        'Poste ton spot pour voir le commentaire de Léa sur ton spot');
    expect(_held('comment', route: 'comments').line(fr),
        'Poste ton spot pour voir le commentaire de Léa sur le spot de Sam');
  });

  test('a reaction carries its emoji', () {
    expect(_held('reaction', emoji: '🔥', mine: true).line(fr),
        'Poste ton spot pour voir la réaction 🔥 de Léa sur ton spot');
  });

  test('a slay names the slayer', () {
    expect(_held('slay', mine: true).line(fr),
        'Poste ton spot pour voir le slay de Léa sur ton spot');
  });

  test('a push from the older server falls back without a name', () {
    final old = HeldNotification(
      tap: const NotificationTap(route: 'comments', spotId: 's1'),
      ownerName: 'Sam',
      mine: true,
    );
    expect(old.line(fr),
        "Poste ton spot pour voir ce qu'il y a de nouveau sur ton spot");
  });
}
