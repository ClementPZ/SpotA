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
import 'package:spota/theme.dart';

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
    // A scene rather than a flat colour, so a look at the written picture shows
    // what the blur keeps: a sky, a green field, a red house and a sun.
    Future<Uint8List> scene(int w, int h) async {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      final W = w.toDouble(), H = h.toDouble();
      c.drawRect(Rect.fromLTWH(0, 0, W, H), Paint()..color = const Color(0xFF6EC1FF));
      c.drawRect(Rect.fromLTWH(0, H * 0.6, W, H * 0.4), Paint()..color = const Color(0xFF2FA84F));
      c.drawRect(Rect.fromLTWH(W * 0.2, H * 0.35, W * 0.35, H * 0.3), Paint()..color = const Color(0xFFD64545));
      c.drawCircle(Offset(W * 0.8, H * 0.15), W * 0.1, Paint()..color = const Color(0xFFFFD60A));
      final img = await rec.endRecording().toImage(w, h);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    }

    await tester.runAsync(() async {
      final file = await renderSpotCard(
        spotBytes: await scene(300, 400),
        selfieBytes: await scene(200, 200),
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

  testWidgets('the photos on the spot card are blurred, not shown', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Black and white stripes a few points wide: sharp, a pixel in the middle
    // is pure black or pure white. Blurred, the stripes melt into grey.
    Future<Uint8List> stripes(int w, int h) async {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      for (var x = 0; x < w; x += 10) {
        c.drawRect(
          Rect.fromLTWH(x.toDouble(), 0, 5, h.toDouble()),
          Paint()..color = const Color(0xFFFFFFFF),
        );
      }
      final img = await rec.endRecording().toImage(w, h);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    }

    await tester.runAsync(() async {
      final file = await renderSpotCard(
        spotBytes: await stripes(300, 400),
        selfieBytes: await stripes(200, 200),
        name: 'Clement',
        dare: 'Spot something green',
        kicker: 'Spotted',
        foot: 'One dare a day. Spot a',
        stamps: const [],
        font: const TextStyle(),
      );
      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      final image = (await codec.getNextFrame()).image;
      final raw = (await image.toByteData())!;
      int red(int x, int y) => raw.getUint8((y * image.width + x) * 4);
      // The middle of the photo and the middle of the selfie circle.
      for (final p in [(540, 760), (240, 1190)]) {
        final r = red(p.$1, p.$2);
        expect(r, greaterThan(50), reason: 'pixel ${p.$1},${p.$2} is not black');
        expect(r, lessThan(205), reason: 'pixel ${p.$1},${p.$2} is not white');
      }
      await file.delete();
    });
  });

  // The words of the pills sit in the middle of their bubble, across and down,
  // measured on the pixels with the real Anton file. The first spot card shown
  // on a phone had every word high and some left, 19 Oct: Flutter's line box is
  // not where the capitals are, see _inkMiddle in share_card.dart.
  testWidgets('the words are centred in their pills', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = File('assets/fonts/Anton-Regular.ttf').readAsBytesSync();
    final loader = FontLoader('AntonCentre')
      ..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    await loader.load();
    const anton = TextStyle(fontFamily: 'AntonCentre');

    Future<Uint8List> scene(int w, int h) async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        Paint()..color = const Color(0xFF6EC1FF),
      );
      final img = await rec.endRecording().toImage(w, h);
      return (await img.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
    }

    // The box that the pixels of one colour fill inside a region.
    Rect inkBox(ByteData raw, int width, Rect region, Color ink) {
      var l = 1 << 30, t = 1 << 30, r = -1, b = -1;
      bool near(int a, int c) => (a - c).abs() < 40;
      for (var y = region.top.toInt(); y < region.bottom.toInt(); y++) {
        for (var x = region.left.toInt(); x < region.right.toInt(); x++) {
          final i = (y * width + x) * 4;
          if (near(raw.getUint8(i), (ink.r * 255).round()) &&
              near(raw.getUint8(i + 1), (ink.g * 255).round()) &&
              near(raw.getUint8(i + 2), (ink.b * 255).round())) {
            if (x < l) l = x;
            if (x > r) r = x;
            if (y < t) t = y;
            if (y > b) b = y;
          }
        }
      }
      expect(r, greaterThan(-1), reason: 'no ink found in $region');
      return Rect.fromLTRB(l.toDouble(), t.toDouble(), r + 1, b + 1);
    }

    await tester.runAsync(() async {
      final file = await renderSpotCard(
        spotBytes: await scene(300, 400),
        selfieBytes: await scene(200, 200),
        name: 'Clément',
        dare: 'Spot something green',
        kicker: 'Spotted',
        foot: 'One dare a day. Spot a',
        stamps: const [
          (label: '1ST SPOT', color: Color(0xFF3D8BFF)),
          (label: 'SLAY x2', color: Color(0xFF9922FF)),
        ],
        font: anton,
      );
      final image = (await (await ui.instantiateImageCodec(
                  await file.readAsBytes()))
              .getNextFrame())
          .image;
      final raw = (await image.toByteData())!;
      // The kicker pill, centred on (540, 140), and the foot pill on (540, 1790).
      final kicker = inkBox(raw, image.width,
          const Rect.fromLTWH(300, 90, 480, 100), SpotColors.pink);
      final foot = inkBox(raw, image.width,
          const Rect.fromLTWH(60, 1740, 960, 100), SpotColors.pureWhite);
      expect((kicker.center.dx - 540).abs(), lessThan(4), reason: '$kicker');
      expect((kicker.center.dy - 140).abs(), lessThan(4), reason: '$kicker');
      expect((foot.center.dx - 540).abs(), lessThan(4), reason: '$foot');
      expect((foot.center.dy - 1790).abs(), lessThan(4), reason: '$foot');
      // SPOT_CARD_CENTRE_OUT writes this card, in the real font, to look at.
      final out = Platform.environment['SPOT_CARD_CENTRE_OUT'];
      if (out != null) await file.copy(out);
      await file.delete();
    });
  });
}
