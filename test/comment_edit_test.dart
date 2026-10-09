// The typing bar of the comment thread: a close button appears beside send
// only while one of my own comments is being rewritten, and it leaves the
// comment untouched.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/l10n/app_localizations.dart';
import 'package:spota/screens/member.dart';
import 'package:spota/theme.dart';
import 'package:spota/widgets/comment_overlay.dart';

void main() {
  testWidgets('a close button sits beside send while a comment is edited',
      (WidgetTester tester) async {
    var edited = 0;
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
            onPost: (_) async {},
            onEdit: (_, _) async => edited++,
            onDelete: (_) async {},
          ),
        ),
      ),
    );

    // At rest there is only send.
    expect(find.bySemanticsLabel('Cancel edit'), findsNothing);
    expect(find.bySemanticsLabel('Post comment'), findsOneWidget);

    // A tap on my own bubble starts the edit and the close button appears.
    await tester.tap(find.text('first'));
    await tester.pump();
    expect(find.bySemanticsLabel('Cancel edit'), findsOneWidget);

    // Close leaves the edit without saving, and the button goes away.
    await tester.tap(find.bySemanticsLabel('Cancel edit'));
    await tester.pump();
    expect(find.bySemanticsLabel('Cancel edit'), findsNothing);
    expect(edited, 0);
  });
}
