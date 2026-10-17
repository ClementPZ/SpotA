import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../slay_seen.dart';
import '../theme.dart';

// The slay explosion: one big wave of nail polish emoji thrown from the middle
// of the screen over everything, spinning, then fading. Played where the hidden
// sweep is made, and again on the phone of the player whose spot was slayed
// the next time they open the app. It never takes a touch and removes itself.
//
// 108 copies, all drawn by ONE painter in one call (drawAtlas) from a sprite
// rasterised once. It used to be 108 Text widgets rebuilt, laid out and
// re-rasterised at a new scale on every frame, under a full screen Opacity
// layer, which is what made the spotted moment stutter. The fade is now the
// paint's alpha, no offscreen layer.
// Somebody slayed one of my spots since I last opened the app: the same
// explosion, once, with who did it. Called by whichever screen the app lands
// on, the crew page for a player who already spotted, Today for the rest.
Future<void> playNewSlays(BuildContext context) async {
  final names = await takeNewSlayers();
  if (!context.mounted || names.isEmpty) return;
  final l10n = AppLocalizations.of(context)!;
  showSlayBurst(
    context,
    caption: names.length == 1
        ? l10n.slayedYourSpot(
            names.first.isEmpty ? l10n.commonAMate : names.first,
          )
        : l10n.slayedYourSpots(names.length),
  );
}

void showSlayBurst(
  BuildContext context, {
  String emoji = '💅🏼',
  String? caption,
  // The "+1" every fifth copy is, which belongs to a slay. The spotted
  // moment throws the emoji alone.
  bool plusOnes = true,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _SlayBurst(
      emoji: emoji,
      caption: caption,
      plusOnes: plusOnes,
      onDone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
  // A strong buzz that rides the throw: three hard hits.
  HapticFeedback.heavyImpact();
  Future.delayed(const Duration(milliseconds: 110), HapticFeedback.heavyImpact);
  Future.delayed(const Duration(milliseconds: 240), HapticFeedback.heavyImpact);
}

class _Shard {
  const _Shard(this.angle, this.reach, this.spin, this.size, this.plusOne);

  final double angle;
  // As a fraction of the screen's diagonal, so it covers any screen.
  final double reach;
  final double spin;
  final double size;
  // One in five is a "+1" instead of the emoji.
  final bool plusOne;
}

// The font size the sprite is drawn at, in logical pixels. The largest copy
// is 55 and grows to 1.2 times that, so this keeps the scale near or under 1
// for most of the flight and the sprite stays sharp.
const double _spriteFont = 64;
// One cell of the sprite, square, room for a glyph wider than its font size.
const double _cellSide = _spriteFont * 1.5;

class _SlayBurst extends StatefulWidget {
  const _SlayBurst({
    required this.emoji,
    required this.caption,
    required this.plusOnes,
    required this.onDone,
  });

  final bool plusOnes;
  final String emoji;
  final String? caption;
  final VoidCallback onDone;

  @override
  State<_SlayBurst> createState() => _SlayBurstState();
}

class _SlayBurstState extends State<_SlayBurst>
    with SingleTickerProviderStateMixin {
  static const int _count = 108;

  // Fixed seed: every burst flies the same way.
  static final List<_Shard> _shards = () {
    final r = math.Random(11);
    return List.generate(
      _count,
      (i) => _Shard(
        2 * math.pi * i / _count + (r.nextDouble() - 0.5) * 0.3,
        0.12 + r.nextDouble() * 0.5,
        (r.nextDouble() - 0.5) * 8,
        15 + r.nextDouble() * 40,
        i % 5 == 0,
      ),
    );
  }();

  // One sprite per emoji and pixel ratio, kept for the life of the app: a
  // sweep fires the same burst again and again, and a sprite is a few hundred
  // kilobytes.
  static final Map<String, ui.Image> _sprites = {};

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward().whenComplete(widget.onDone);

  // Whole until 60 percent, then gone.
  late final Animation<double> _fade = ReverseAnimation(
    CurvedAnimation(parent: _clock, curve: const Interval(0.6, 1)),
  );

  ui.Image? _sprite;
  double _ratio = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ratio = MediaQuery.devicePixelRatioOf(context);
    _sprite = _sprites.putIfAbsent(
      '${widget.emoji}|$_ratio',
      () => _drawSprite(widget.emoji, _ratio),
    );
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  // Two cells side by side, the emoji then the "+1", drawn once at the
  // screen's pixel ratio so the painter only ever copies pixels.
  static ui.Image _drawSprite(String emoji, double ratio) {
    final cell = _cellSide * ratio;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    void centred(TextPainter tp, double cellIndex) {
      tp.layout();
      tp.paint(
        canvas,
        Offset(
          cell * cellIndex + (cell - tp.width) / 2,
          (cell - tp.height) / 2,
        ),
      );
      tp.dispose();
    }

    centred(
      TextPainter(
        text: TextSpan(
          text: emoji,
          style: TextStyle(fontSize: _spriteFont * ratio),
        ),
        textDirection: TextDirection.ltr,
      ),
      0,
    );
    // The "+1": bold white with a black outline so it reads on any photo.
    final plus = TextStyle(
      fontSize: _spriteFont * 0.9 * ratio,
      fontWeight: FontWeight.w900,
      height: 1,
    );
    for (final style in [
      plus.copyWith(
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _spriteFont * 0.16 * ratio
          ..color = SpotColors.stickerBlack,
      ),
      plus.copyWith(color: SpotColors.pureWhite),
    ]) {
      centred(
        TextPainter(
          text: TextSpan(text: '+1', style: style),
          textDirection: TextDirection.ltr,
        ),
        1,
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync((cell * 2).ceil(), cell.ceil());
    picture.dispose();
    return image;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final text = Theme.of(context).textTheme;
    // Material: an Overlay entry sits outside the Scaffold, so without one
    // the caption wears the yellow double underline.
    return Material(
      type: MaterialType.transparency,
      child: IgnorePointer(
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  willChange: true,
                  painter: _BurstPainter(
                    clock: _clock,
                    fade: _fade,
                    shards: _shards,
                    sprite: _sprite!,
                    ratio: _ratio,
                    plusOnes: widget.plusOnes,
                  ),
                ),
              ),
            ),
            if (widget.caption != null)
              Positioned(
                left: 24,
                right: 24,
                top: size.height * 0.62,
                child: FadeTransition(
                  opacity: _fade,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: SpotColors.stickerBlack,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: SpotColors.pureWhite,
                          width: SpotSizes.stickerBorder,
                        ),
                      ),
                      child: Text(
                        widget.caption!,
                        textAlign: TextAlign.center,
                        style: text.bodyLarge?.copyWith(
                          color: SpotColors.pureWhite,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Every copy in one drawAtlas call. Repaints off the clock directly, so no
// widget is rebuilt while the burst flies.
class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.clock,
    required this.fade,
    required this.shards,
    required this.sprite,
    required this.ratio,
    required this.plusOnes,
  }) : super(repaint: clock);

  final Animation<double> clock;
  final Animation<double> fade;
  final List<_Shard> shards;
  final ui.Image sprite;
  final double ratio;
  final bool plusOnes;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = fade.value;
    if (opacity <= 0) return;
    final t = Curves.easeOutCubic.transform(clock.value);
    final diag = size.longestSide == 0
        ? 0.0
        : math.sqrt(size.width * size.width + size.height * size.height);
    final centre = size.center(Offset.zero);
    final cell = _cellSide * ratio;
    final grow = 0.3 + 0.9 * t;
    final transforms = <RSTransform>[];
    final rects = <Rect>[];
    for (final s in shards) {
      final plus = s.plusOne && plusOnes;
      transforms.add(
        RSTransform.fromComponents(
          rotation: s.spin * t,
          // The sprite is drawn at _spriteFont times the pixel ratio, the
          // copy wants s.size logical pixels.
          scale: s.size / (_spriteFont * ratio) * grow,
          anchorX: cell / 2,
          anchorY: cell / 2,
          translateX: centre.dx + math.cos(s.angle) * s.reach * diag * t,
          translateY: centre.dy + math.sin(s.angle) * s.reach * diag * t,
        ),
      );
      rects.add(Rect.fromLTWH(plus ? cell : 0, 0, cell, cell));
    }
    canvas.drawAtlas(
      sprite,
      transforms,
      rects,
      null,
      null,
      null,
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, opacity)
        ..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_BurstPainter old) =>
      old.sprite != sprite || old.plusOnes != plusOnes || old.ratio != ratio;
}
