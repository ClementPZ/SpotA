// The comment thread. At rest the add bubble ends the thread,
// a tap opens the typing bar, the close beside it cancels, a tap on one of my
// own bubbles rewrites it, a long press on it asks to delete it. A tap on
// somebody else's bubble opens the spot's wheel above it. The reactions under
// a bubble react with a tap.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/l10n/app_localizations.dart';
import 'package:spota/member_spot.dart';
import 'package:spota/theme.dart';
import 'package:spota/widgets/comment_overlay.dart';

void main() {
  testWidgets('add button, typing bar, edit, long press delete',
      (WidgetTester tester) async {
    var edited = 0;
    var deleted = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: spotTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CommentOverlay(
            comments: const [
              MemberComment(
                id: 'c1',
                authorId: 'me',
                displayName: 'Clem',
                text: 'first',
              ),
            ],
            myId: 'me',
            ownerId: 'me',
            busy: false,
            insets: EdgeInsets.zero,
            onComposing: (_) {},
            onPost: (_) async {},
            onEdit: (_, _) async => edited++,
            onDelete: (_) async => deleted++,
            reactions: const {},
            onReact: (_, _) async {},
            labelFor: (e) => 'react $e',
          ),
        ),
      ),
    );

    // At rest the add bubble, no typing bar.
    expect(find.text('Add a comment...'), findsOneWidget);
    expect(find.bySemanticsLabel('Post comment'), findsNothing);

    // It opens the typing bar, and the close beside it cancels the comment.
    await tester.tap(find.text('Add a comment...'));
    await tester.pump();
    expect(find.bySemanticsLabel('Post comment'), findsOneWidget);
    expect(find.bySemanticsLabel('Cancel comment'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel comment'));
    await tester.pump();
    expect(find.text('Add a comment...'), findsOneWidget);

    // A tap on my own bubble starts the edit and the close becomes cancel edit.
    await tester.tap(find.text('first'));
    await tester.pump();
    expect(find.bySemanticsLabel('Cancel edit'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel edit'));
    await tester.pump();
    expect(find.text('Add a comment...'), findsOneWidget);
    expect(edited, 0);

    // No wheel on my own bubble.
    expect(find.bySemanticsLabel(RegExp('^react 🔥')), findsNothing);

    // A long press on my own bubble asks, then deletes.
    await tester.longPress(find.text('first'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this comment?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(deleted, 0);
    await tester.longPress(find.text('first'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('a reaction under a bubble reacts the same, mine comes off',
      (WidgetTester tester) async {
    final picks = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: spotTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CommentOverlay(
            comments: const [
              MemberComment(
                id: 'c1',
                authorId: 'sam',
                displayName: 'Sam',
                text: 'nice',
              ),
            ],
            myId: 'me',
            ownerId: 'sam',
            busy: false,
            insets: EdgeInsets.zero,
            onComposing: (_) {},
            onPost: (_) async {},
            onEdit: (_, _) async {},
            onDelete: (_) async {},
            reactions: const {
              'c1': {'lea': '🔥', 'tom': '🔥', 'me': '😂'},
            },
            onReact: (_, emoji) async => picks.add(emoji),
            labelFor: (e) => 'react $e',
          ),
        ),
      ),
    );
    expect(find.text('🔥 2', findRichText: true), findsOneWidget);
    await tester.tap(find.text('😂', findRichText: true));
    await tester.tap(find.text('🔥 2', findRichText: true));
    expect(picks, [null, '🔥']);
  });

  testWidgets('a tap on somebody else\'s bubble opens the wheel above it',
      (WidgetTester tester) async {
    final picks = <String?>[];
    var deleted = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: spotTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CommentOverlay(
            comments: const [
              MemberComment(
                id: 'c1',
                authorId: 'sam',
                displayName: 'Sam',
                text: 'nice',
              ),
            ],
            myId: 'me',
            ownerId: 'sam',
            busy: false,
            insets: EdgeInsets.zero,
            onComposing: (_) {},
            onPost: (_) async {},
            onEdit: (_, _) async {},
            onDelete: (_) async => deleted++,
            reactions: const {
              'c1': {'me': '😂'},
            },
            onReact: (_, emoji) async => picks.add(emoji),
            labelFor: (e) => 'react $e',
          ),
        ),
      ),
    );

    // A long press on somebody else's bubble never offers a delete, held
    // or not it is the same tap that opens the wheel.
    await tester.longPress(find.text('nice', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('Delete this comment?'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^react 🔥')), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('^react 🔥')), findsNothing);

    // A tap opens the five, a flat arc above the bubble, ends lowest.
    await tester.tap(find.text('nice', findRichText: true).first);
    await tester.pumpAndSettle();
    final discs = [
      for (final e in ['💅🏼', '😍', '🔥', '😂', '🫰🏼'])
        tester.getCenter(find.bySemanticsLabel(RegExp('^react $e'))),
    ];
    final bubbleTop = tester
        .getTopLeft(find.text('nice', findRichText: true).first)
        .dy;
    for (var i = 0; i < discs.length; i++) {
      expect(discs[i].dy, lessThan(bubbleTop));
      if (i > 0) expect(discs[i].dx, greaterThan(discs[i - 1].dx));
    }
    expect(discs[2].dy, lessThan(discs[0].dy));
    expect(discs[0].dy, closeTo(discs[4].dy, 0.5));

    // A tap on the dim closes it, nothing picked.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('^react 🔥')), findsNothing);
    expect(picks, isEmpty);

    // A new emoji sets mine, the one I gave takes it off.
    await tester.tap(find.text('nice', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^react 🔥')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('^react 🔥')), findsNothing);
    await tester.tap(find.text('nice', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^react 😂')));
    await tester.pumpAndSettle();
    expect(picks, ['🔥', null]);
    expect(deleted, 0);
  });
}
