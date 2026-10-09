// The close button of the comment thread, sitting above send. At rest it
// leaves the thread, while one of my own comments is being rewritten it
// leaves the edit instead and saves nothing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/l10n/app_localizations.dart';
import 'package:spota/screens/member.dart';
import 'package:spota/theme.dart';
import 'package:spota/widgets/comment_overlay.dart';

void main() {
  testWidgets('close leaves the thread, or the edit while a comment is rewritten',
      (WidgetTester tester) async {
    var edited = 0;
    var closed = 0;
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
            onDelete: (_) async {},
          ),
        ),
      ),
    );

    // At rest the button is the way out of the thread.
    expect(find.bySemanticsLabel('Cancel edit'), findsNothing);
    expect(find.bySemanticsLabel('Back to the spot'), findsOneWidget);
    expect(find.bySemanticsLabel('Post comment'), findsOneWidget);

    // A tap on my own bubble starts the edit and the button becomes cancel.
    await tester.tap(find.text('first'));
    await tester.pump();
    expect(find.bySemanticsLabel('Cancel edit'), findsOneWidget);
    expect(find.bySemanticsLabel('Back to the spot'), findsNothing);

    // It leaves the edit without saving and without leaving the thread.
    await tester.tap(find.bySemanticsLabel('Cancel edit'));
    await tester.pump();
    expect(find.bySemanticsLabel('Cancel edit'), findsNothing);
    expect(edited, 0);
    expect(closed, 0);

    // Back at rest it leaves the thread.
    await tester.tap(find.bySemanticsLabel('Back to the spot'));
    await tester.pump();
    expect(closed, 1);
  });
}
