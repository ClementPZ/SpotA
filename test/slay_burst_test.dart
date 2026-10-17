// The slay explosion covers the screen with emoji, never takes a touch and
// removes itself when it is done.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/widgets/slay_burst.dart';

void main() {
  testWidgets('the burst plays, shows its caption and leaves', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold(body: Text('page'));
          },
        ),
      ),
    );
    showSlayBurst(ctx, caption: 'Clem slayed your spot');
    await tester.pump(const Duration(milliseconds: 300));
    // The copies are painted, not widgets: one painter carries all of them.
    expect(find.text('💅🏼'), findsNothing);
    final burst = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          w.painter.runtimeType.toString() == '_BurstPainter',
    );
    expect(burst, findsOneWidget);
    expect(find.text('Clem slayed your spot'), findsOneWidget);
    // A tap goes through to the page underneath.
    await tester.tap(find.text('page'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Clem slayed your spot'), findsNothing);
    expect(burst, findsNothing);
  });
}
