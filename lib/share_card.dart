import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'theme.dart';

// The picture sent with "Go wake up your crew": story format, the day's dare
// on a lime mission card, tilted like the stickers of the app, a pink line
// above it and a white one under it. Drawn straight onto a canvas, no widget
// tree and no screenshot package, so it renders the same wherever it runs.
//
// All copy comes in as arguments, in the sender's language, the same way the
// message beside it does.
const double _w = 1080;
const double _h = 1920;

Future<File> renderDareCard({
  required String dare,
  required String kicker,
  required String turn,
  required String foot,
  // Only a test passes this, with a font it loaded itself: google_fonts
  // would go to the network.
  TextStyle? font,
}) async {
  final anton = font ?? GoogleFonts.anton();
  if (font == null) await GoogleFonts.pendingFonts([anton]);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, _w, _h));

  // Ground and two big flat discs, so it reads as part of the app.
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, _w, _h),
    Paint()..color = SpotColors.background,
  );
  canvas.drawCircle(
    const Offset(940, 260),
    360,
    Paint()..color = SpotColors.electricViolet,
  );
  canvas.drawCircle(
    const Offset(90, 1640),
    420,
    Paint()..color = SpotColors.pink,
  );

  // The mission card. The dare shrinks until it fits five lines.
  TextPainter lay(String text, double size, double width, int lines) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: anton.copyWith(
          fontSize: size,
          height: 1.05,
          color: SpotColors.stickerBlack,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: width);
    return p;
  }

  const cardW = 880.0;
  const pad = 56.0;
  var size = 150.0;
  var dareText = lay(dare.toUpperCase(), size, cardW - 2 * pad, 5);
  while (dareText.height > 700 && size > 60) {
    size -= 8;
    dareText = lay(dare.toUpperCase(), size, cardW - 2 * pad, 5);
  }
  final cardH = dareText.height + 2 * pad;
  final centre = Offset(_w / 2, _h / 2 - 20);

  void tilted(double angle, Offset at, void Function() draw) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    draw();
    canvas.restore();
  }

  void sticker(Rect r, Color fill, double radius) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
    canvas.drawRRect(
      rr.shift(const Offset(0, 14)),
      Paint()..color = const Color(0x66000000),
    );
    canvas.drawRRect(rr, Paint()..color = fill);
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = SpotColors.stickerBlack,
    );
  }

  // The card.
  tilted(-0.05, centre, () {
    final r = Rect.fromCenter(center: Offset.zero, width: cardW, height: cardH);
    sticker(r, SpotColors.bratLime, 56);
    dareText.paint(canvas, Offset(r.left + pad, r.top + pad));
  });

  // A dark pill behind a line of small text, so it reads over the discs.
  void pill(TextPainter t, Offset centre) {
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: centre,
        width: t.width + 80,
        height: t.height + 36,
      ),
      const Radius.circular(60),
    );
    canvas.drawRRect(r, Paint()..color = SpotColors.stickerBlack);
    t.paint(canvas, Offset(centre.dx - t.width / 2, centre.dy - t.height / 2));
  }

  // The pink kicker above it.
  final k = TextPainter(
    text: TextSpan(
      text: kicker.toUpperCase(),
      style: anton.copyWith(
        fontSize: 54,
        letterSpacing: 6,
        color: SpotColors.pink,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: cardW);
  pill(k, Offset(_w / 2, centre.dy - cardH / 2 - 120));

  // The "I'm in" sticker under it, white, tilted the other way.
  final t = lay(turn.toUpperCase(), 74, 760, 2);
  tilted(0.04, Offset(_w / 2, centre.dy + cardH / 2 + 150), () {
    final r = Rect.fromCenter(
      center: Offset.zero,
      width: t.width + 96,
      height: t.height + 56,
    );
    sticker(r, SpotColors.pureWhite, 40);
    t.paint(canvas, Offset(r.left + 48, r.top + 28));
  });

  // The signature at the foot, the app's own word.
  final f = TextPainter(
    text: TextSpan(
      text: foot.toUpperCase(),
      style: anton.copyWith(
        fontSize: 46,
        letterSpacing: 5,
        color: SpotColors.pureWhite,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: _w - 120);
  pill(f, const Offset(_w / 2, _h - 170));

  final image = await recorder.endRecording().toImage(_w.toInt(), _h.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) throw StateError('share card did not encode');
  final file = File(
    '${Directory.systemTemp.path}/spot-a-dare-${math.Random().nextInt(1 << 30)}.png',
  );
  return file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
}
