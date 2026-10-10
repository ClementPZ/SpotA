// The foot of the comment thread. At rest one wide "Add a comment" button,
// a tap opens the typing bar, the close beside it cancels, a tap on one of my
// own bubbles rewrites it, a long press deletes it after a question.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/l10n/app_localizations.dart';
import 'package:spota/screens/member.dart';
import 'package:spota/theme.dart';
import 'package:spota/widgets/comment_overlay.dart';

void main() {
  testWidgets('add button, typing bar, edit, long press delete',
      (WidgetTester tester) async {
    var edited = 0;
    var closed = 0;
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
            onClose: () => closed++,
            onPost: (_) async {},
            onEdit: (_, _) async => edited++,
            onDelete: (_) async => deleted++,
          ),
        ),
      ),
    );

    // At rest one wide button, no typing bar.
    expect(find.text('Add a comment'), findsOneWidget);
    expect(find.bySemanticsLabel('Post comment'), findsNothing);

    // It opens the typing bar, and the close beside it cancels the comment.
    await tester.tap(find.text('Add a comment'));
    await tester.pump();
    expect(find.bySemanticsLabel('Post comment'), findsOneWidget);
    expect(find.bySemanticsLabel('Cancel comment'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel comment'));
    await tester.pump();
    expect(find.text('Add a comment'), findsOneWidget);

    // A tap on my own bubble starts the edit and the close becomes cancel edit.
    await tester.tap(find.text('first'));
    await tester.pump();
    expect(find.bySemanticsLabel('Cancel edit'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel edit'));
    await tester.pump();
    expect(find.text('Add a comment'), findsOneWidget);
    expect(edited, 0);
    expect(closed, 0);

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
}
