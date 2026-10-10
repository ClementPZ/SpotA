// The dare card sent with "Go wake up your crew": a 1080 by 1920 PNG. The
// font is loaded from a file on this machine when one is there, so a run on
// a developer's Mac can also write the picture out to look at
// (SHARE_CARD_OUT=/path/card.png flutter test test/share_card_test.dart).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spota/share_card.dart';

void main() {
  testWidgets('the dare card is a 1080 by 1920 png', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fontPath = Platform.environment['ANTON_TTF'];
    // Without the font file the test still checks size and encoding, on the
    // fallback font.
    TextStyle style = const TextStyle();
    if (fontPath != null && File(fontPath).existsSync()) {
      final bytes = File(fontPath).readAsBytesSync();
      final loader = FontLoader('AntonTest')
        ..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
      await loader.load();
      style = const TextStyle(fontFamily: 'AntonTest');
    }
    await tester.runAsync(() async {
      final file = await renderDareCard(
        dare: 'Ask someone to show you the last photo they took',
        kicker: "Today's dare",
        turn: 'I am in. Your turn.',
        foot: 'One dare a day. Spot a',
        font: style,
      );
      final bytes = await file.readAsBytes();
      // PNG signature, then width and height in the IHDR chunk.
      expect(bytes.sublist(1, 4), [0x50, 0x4E, 0x47]);
      final head = ByteData.sublistView(Uint8List.fromList(bytes));
      expect(head.getUint32(16), 1080);
      expect(head.getUint32(20), 1920);
      final out = Platform.environment['SHARE_CARD_OUT'];
      if (out != null) await file.copy(out);
      await file.delete();
    });
  });
}
