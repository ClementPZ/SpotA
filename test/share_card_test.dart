// The dare card sent with "Go wake up your crew": a 1080 by 1920 PNG. The
// font is loaded from a file on this machine when one is there, so a run on
// a developer's Mac can also write the picture out to look at
// (SHARE_CARD_OUT=/path/card.png flutter test test/share_card_test.dart).

import 'dart:io';
import 'dart:ui' as ui;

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
      // SHARE_CARD_DARE, _KICKER, _TURN and _FOOT replace the sample copy, to
      // see the card with a real dare or in another language.
      final env = Platform.environment;
      final file = await renderDareCard(
        dare: env['SHARE_CARD_DARE'] ??
            'Ask someone to show you the last photo they took',
        kicker: env['SHARE_CARD_KICKER'] ?? "Today's dare",
        turn: env['SHARE_CARD_TURN'] ?? 'I am in. Your turn.',
        foot: env['SHARE_CARD_FOOT'] ?? 'One dare a day. Spot a',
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

  testWidgets('the spot card is a 1080 by 1920 png', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Two flat pictures stand in for the photos, drawn and encoded here.
    Future<Uint8List> flat(Color c, int w, int h) async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        Paint()..color = c,
      );
      final img = await rec.endRecording().toImage(w, h);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    }

    await tester.runAsync(() async {
      final file = await renderSpotCard(
        spotBytes: await flat(const Color(0xFF3D8BFF), 300, 400),
        selfieBytes: await flat(const Color(0xFFFFD60A), 200, 200),
        name: 'Clement',
        dare: 'Spot something that is older than you',
        kicker: 'Spotted',
        foot: 'One dare a day. Spot a',
        stamps: const [
          (label: '1ST SPOT', color: Color(0xFF3D8BFF)),
          (label: 'SLAY x2', color: Color(0xFF9922FF)),
        ],
        font: const TextStyle(),
      );
      final bytes = await file.readAsBytes();
      expect(bytes.sublist(1, 4), [0x50, 0x4E, 0x47]);
      final head = ByteData.sublistView(Uint8List.fromList(bytes));
      expect(head.getUint32(16), 1080);
      expect(head.getUint32(20), 1920);
      final out = Platform.environment['SPOT_CARD_OUT'];
      if (out != null) await file.copy(out);
      await file.delete();
    });
  });
}
