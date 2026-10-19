import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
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

// The blur of a photo on the spot card is its short side over this: 1060 / 24,
// about 44 points on the photo and 14 on the selfie. Enough to hide a face and
// a text, not enough to lose the colours.
const double _kBlurPerSide = 24;

// Anton's capital height over its em, read off the font file (OS/2 sCapHeight,
// 1760 of 2048). Every word on these cards is capitals.
const double _kAntonCap = 1760 / 2048;

// Where the middle of the capitals sits, measured from the top of the painter.
// The box of a line is not where its ink is: with `height: 1.05` the capitals
// rise above the top of the box, so centring the BOX leaves the words high in
// their bubble, which is what the first spot card showed on a phone, 19 Oct.
double _inkMiddle(TextPainter t) {
  final size = t.text!.style!.fontSize!;
  final lines = t.computeLineMetrics();
  final top = lines.first.baseline - _kAntonCap * size;
  return (top + lines.last.baseline) / 2;
}

// Where to paint `t` so its ink is centred on `centre`, across and down. Flutter
// puts a letter space after the LAST glyph as well, so the line is a half step
// wider on the right than it looks, and the half step is taken back.
Offset _centredAt(TextPainter t, Offset centre) {
  final spacing = t.text!.style!.letterSpacing ?? 0;
  return Offset(
    centre.dx - t.width / 2 + spacing / 2,
    centre.dy - _inkMiddle(t),
  );
}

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
  // `fill` makes the painter exactly `width` wide with its lines centred in it,
  // for the dare in its card. Without it the painter hugs its text.
  TextPainter lay(String text, double size, double width, int lines,
      {bool fill = false}) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: anton.copyWith(
          fontSize: size,
          height: 1.05,
          color: SpotColors.stickerBlack,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(minWidth: fill ? width : 0, maxWidth: width);
    return p;
  }

  const cardW = 880.0;
  const pad = 56.0;
  var size = 150.0;
  var dareText = lay(dare.toUpperCase(), size, cardW - 2 * pad, 5, fill: true);
  while (dareText.height > 700 && size > 60) {
    size -= 8;
    dareText = lay(dare.toUpperCase(), size, cardW - 2 * pad, 5, fill: true);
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
    dareText.paint(canvas, _centredAt(dareText, Offset.zero));
  });

  // A dark pill behind a line of small text, so it reads over the discs.
  void pill(TextPainter t, Offset centre) {
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: centre,
        width: t.width - (t.text!.style!.letterSpacing ?? 0) + 80,
        height: t.height + 36,
      ),
      const Radius.circular(60),
    );
    canvas.drawRRect(r, Paint()..color = SpotColors.stickerBlack);
    t.paint(canvas, _centredAt(t, centre));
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
    t.paint(canvas, _centredAt(t, Offset.zero));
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

// One stamp on the spot card: its words and its colour, the same pair the
// spot page draws as a sticker.
typedef ShareStamp = ({String label, Color color});

// The picture sent with "share" on one of my own spots: the spot page, drawn
// for a story. The spot photo as a tilted sticker, my name on a lime sticker
// over its corner, the stamps it earned on the other corner, the selfie in a
// circle on the foot of the photo, the dare on its lime mission card under it
// and the app's line at the bottom. Same hand as renderDareCard, so a card
// from either reads as the same app.
//
// The photos come in as bytes, already downloaded: this draws, it never goes
// to the network. `dare` is empty for a free spot, which has none.
//
// BOTH PHOTOS ARE BLURRED, Clement's call 19 Oct 2026: the card is a teaser. It
// shows that somebody spotted something, the colours and the shape of it, and
// leaves the rest to whoever opens the app, which is the whole game: nobody
// sees a spot before posting their own. The strength follows the size of the
// photo (`_kBlurPerSide`), so the big photo and the small selfie hide the same
// amount.
Future<File> renderSpotCard({
  required Uint8List spotBytes,
  Uint8List? selfieBytes,
  required String name,
  required String dare,
  required String kicker,
  required String foot,
  List<ShareStamp> stamps = const [],
  // Only a test passes this, see renderDareCard.
  TextStyle? font,
}) async {
  final anton = font ?? GoogleFonts.anton();
  if (font == null) await GoogleFonts.pendingFonts([anton]);

  Future<ui.Image> decode(Uint8List b) async {
    final codec = await ui.instantiateImageCodec(b);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  final spot = await decode(spotBytes);
  final selfie = selfieBytes == null ? null : await decode(selfieBytes);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, _w, _h));

  canvas.drawRect(
    const Rect.fromLTWH(0, 0, _w, _h),
    Paint()..color = SpotColors.background,
  );
  canvas.drawCircle(
    const Offset(980, 300),
    380,
    Paint()..color = SpotColors.electricViolet,
  );
  canvas.drawCircle(
    const Offset(60, 1500),
    440,
    Paint()..color = SpotColors.pink,
  );

  // `fill` makes the painter exactly `width` wide with its lines centred in it,
  // for the dare in its card. Without it the painter hugs its text.
  TextPainter lay(String text, double size, double width, int lines,
      {Color color = SpotColors.stickerBlack,
      double spacing = 0,
      bool fill = false}) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: anton.copyWith(
          fontSize: size,
          height: 1.05,
          letterSpacing: spacing,
          color: color,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(minWidth: fill ? width : 0, maxWidth: width);
  }

  void tilted(double angle, Offset at, void Function() draw) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    draw();
    canvas.restore();
  }

  void shadowed(RRect rr) {
    canvas.drawRRect(
      rr.shift(const Offset(0, 14)),
      Paint()..color = const Color(0x66000000),
    );
  }

  void outline(RRect rr) {
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = SpotColors.stickerBlack,
    );
  }

  // The picture drawn through a blur sized to the rectangle it fills. Clamped at
  // the edges, so the border of the photo does not fade into the ground.
  void blurredImage(ui.Image img, Rect from, Rect dst) {
    final sigma = math.min(dst.width, dst.height) / _kBlurPerSide;
    canvas.saveLayer(
      dst,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
    );
    canvas.drawImageRect(img, from, dst, Paint()..filterQuality = FilterQuality.high);
    canvas.restore();
  }

  void sticker(Rect r, Color fill, double radius) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
    shadowed(rr);
    canvas.drawRRect(rr, Paint()..color = fill);
    outline(rr);
  }

  // A photo, cropped to fill the rectangle, the way the app shows it, blurred.
  void photo(ui.Image img, RRect rr) {
    final src = Size(img.width.toDouble(), img.height.toDouble());
    final dst = rr.outerRect;
    final scale = math.max(dst.width / src.width, dst.height / src.height);
    final w = dst.width / scale;
    final h = dst.height / scale;
    final from = Rect.fromLTWH((src.width - w) / 2, (src.height - h) / 2, w, h);
    shadowed(rr);
    canvas.save();
    canvas.clipRRect(rr);
    blurredImage(img, from, dst);
    canvas.restore();
    outline(rr);
  }

  void pill(TextPainter t, Offset centre, Color fill) {
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: centre,
        width: t.width - (t.text!.style!.letterSpacing ?? 0) + 80,
        height: t.height + 36,
      ),
      const Radius.circular(60),
    );
    canvas.drawRRect(r, Paint()..color = fill);
    t.paint(canvas, _centredAt(t, centre));
  }

  // The kicker, pink on a black pill, as on the dare card.
  pill(
    lay(kicker.toUpperCase(), 54, 800, 1,
        color: SpotColors.pink, spacing: 6),
    const Offset(_w / 2, 140),
    SpotColors.stickerBlack,
  );

  // The spot.
  const photoW = 880.0;
  const photoH = 1060.0;
  const photoCentre = Offset(_w / 2, 760);
  tilted(-0.03, photoCentre, () {
    photo(
      spot,
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: photoW, height: photoH),
        const Radius.circular(48),
      ),
    );
  });

  // The name, lime, over the top left corner of the photo.
  final n = lay(name.toUpperCase(), 78, 640, 1);
  tilted(-0.07, const Offset(330, 250), () {
    sticker(
      Rect.fromCenter(
        center: Offset.zero,
        width: n.width + 80,
        height: n.height + 44,
      ),
      SpotColors.bratLime,
      30,
    );
    n.paint(canvas, _centredAt(n, Offset.zero));
  });

  // The stamps, down the top right corner, each a little over the last.
  var sy = 330.0;
  var angle = 0.12;
  for (final s in stamps.take(4)) {
    final t = lay(s.label.toUpperCase(), 56, 400, 1);
    // Right edge pinned near the photo's, whatever the label's width.
    tilted(angle, Offset(990 - (t.width + 64) / 2, sy), () {
      sticker(
        Rect.fromCenter(
          center: Offset.zero,
          width: t.width + 64,
          height: t.height + 36,
        ),
        s.color,
        24,
      );
      t.paint(canvas, _centredAt(t, Offset.zero));
    });
    sy += 120;
    angle = -angle * 0.8;
  }

  // The selfie, a circle on the foot of the photo, left.
  if (selfie != null) {
    const d = 330.0;
    const c = Offset(240, 1190);
    shadowed(RRect.fromRectAndRadius(
      Rect.fromCircle(center: c, radius: d / 2),
      const Radius.circular(d / 2),
    ));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: d / 2)));
    final scale = math.max(d / selfie.width, d / selfie.height);
    final w = d / scale;
    final h = d / scale;
    blurredImage(
      selfie,
      Rect.fromLTWH((selfie.width - w) / 2, (selfie.height - h) / 2, w, h),
      Rect.fromCircle(center: c, radius: d / 2),
    );
    canvas.restore();
    canvas.drawCircle(
      c,
      d / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..color = SpotColors.bratLime,
    );
    canvas.drawCircle(
      c,
      d / 2 + 6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = SpotColors.stickerBlack,
    );
  }

  // The dare, on its lime mission card, shrunk until it fits three lines.
  if (dare.isNotEmpty) {
    const cardW = 860.0;
    const pad = 44.0;
    var size = 76.0;
    var d = lay(dare.toUpperCase(), size, cardW - 2 * pad, 3, fill: true);
    while (d.height > 260 && size > 40) {
      size -= 4;
      d = lay(dare.toUpperCase(), size, cardW - 2 * pad, 3, fill: true);
    }
    tilted(0.03, const Offset(_w / 2, 1560), () {
      final r = Rect.fromCenter(
        center: Offset.zero,
        width: cardW,
        height: d.height + 2 * pad,
      );
      sticker(r, SpotColors.bratLime, 48);
      d.paint(canvas, _centredAt(d, Offset.zero));
    });
  }

  pill(
    lay(foot.toUpperCase(), 46, _w - 120, 1,
        color: SpotColors.pureWhite, spacing: 5),
    const Offset(_w / 2, _h - 130),
    SpotColors.stickerBlack,
  );

  spot.dispose();
  selfie?.dispose();
  final image = await recorder.endRecording().toImage(_w.toInt(), _h.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) throw StateError('share card did not encode');
  final file = File(
    '${Directory.systemTemp.path}/spot-a-spot-${math.Random().nextInt(1 << 30)}.png',
  );
  return file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
}
