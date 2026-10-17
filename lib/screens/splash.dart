import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/today_bar.dart';
import 'invitation.dart';
import 'register.dart';
import 'today.dart';

// The whole splash, burst included. A tap cuts it short.
const _splashBeat = Duration(milliseconds: 1500);
// The logo sticker's drawn side, the same sticker as the app icon.
const _logoSide = 150.0;
// The lime reveal fills the first part of the beat. The dot lands there, and
// the burst runs from that moment to the end, so the last frame is still.
const _revealEnd = 0.55;
// How long the burst lasts, in seconds, for the emoji's flight.
const _burstSeconds = 0.675;
// The reactions' font size, and one square cell of their sprite.
const _emojiFont = 68.0;
const _emojiCell = _emojiFont * 1.5;

// Brand splash: the app's dark ground, the word and the logo sticker, the
// same sticker as the app icon, revealed by its own lime dot.
//
// The page below is composed from the first frame and never moves. What
// animates is the dot itself, a lime circle blown up until it overflows the
// screen, then shrinking and travelling into its place on the sticker's
// corner. The ground is never faded in, it is UNCOVERED, and the lime start
// is the launch screen's own colour, so the system hands over without a cut.
// Once the dot lands it bounces, a lime ring leaves it and the five reactions
// fly off it.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _reveal;
  late final Animation<double> _burst;

  // Fires when the dot is home, whether it played out or the player tapped
  // through it. Routing waits on this, not on a bare timer.
  final Completer<void> _done = Completer<void>();

  final GlobalKey _dotKey = GlobalKey();

  // Where the dot comes to rest, in screen coordinates, and how big it is.
  // Null until the logo has been laid out, one frame in.
  Offset? _restingDot;
  double _dotRadius = 0;

  // The five reactions rasterised once, in their flight order, so the burst
  // copies pixels instead of laying out and drawing five glyphs a frame.
  ui.Image? _emojiSprite;
  double _ratio = 1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _splashBeat)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      });
    _reveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, _revealEnd, curve: Curves.easeInOutCubic),
    );
    _burst = CurvedAnimation(
      parent: _controller,
      curve: const Interval(_revealEnd, 1),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureAndStart());
    _route();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ratio = MediaQuery.devicePixelRatioOf(context);
    if (_emojiSprite != null && ratio == _ratio) return;
    _emojiSprite?.dispose();
    _ratio = ratio;
    _emojiSprite = _drawEmojiSprite(ratio);
  }

  @override
  void dispose() {
    _controller.dispose();
    _emojiSprite?.dispose();
    super.dispose();
  }

  // The middle choice flies highest, and it is the heart eyes: the other
  // four keep their order round it. One cell each, left to right.
  static ui.Image _drawEmojiSprite(double ratio) {
    final fan = [...kReactionEmoji]..remove('😍');
    fan.insert(fan.length ~/ 2, '😍');
    final cell = _emojiCell * ratio;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (var i = 0; i < fan.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: fan[i],
          style: TextStyle(fontSize: _emojiFont * ratio),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(cell * i + (cell - tp.width) / 2, (cell - tp.height) / 2),
      );
      tp.dispose();
    }
    final picture = recorder.endRecording();
    final image =
        picture.toImageSync((cell * fan.length).ceil(), cell.ceil());
    picture.dispose();
    return image;
  }

  // The reveal aims at the dot as it was actually laid out rather than at
  // a copy of the layout maths, so changing the type or the spacing above
  // cannot land the dot somewhere else in silence.
  void _measureAndStart() {
    final box = _dotKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      // Nothing to aim at. Better a splash with no reveal than a lime
      // screen that never opens.
      debugPrint('[splash] logo not laid out, skipping the reveal');
      _finish();
      return;
    }
    setState(() {
      _restingDot = box.localToGlobal(box.size.center(Offset.zero));
      _dotRadius = box.size.width / 2;
    });
    _controller.forward();
  }

  // A tap jumps to the last frame. No fade: the painted dot is already the
  // same shape in the same place as the one on the sticker, so landing on it
  // early shows nothing.
  void _skip() {
    if (_done.isCompleted) return;
    _controller.value = 1;
    _finish();
  }

  void _finish() {
    if (!_done.isCompleted) _done.complete();
  }

  // A returning player resumes: their session lives on the device, so they land
  // on Today with their name and their spots intact. The lookup runs UNDER the
  // reveal rather than after it, so a fast network costs nothing. A slow one
  // holds the last frame, which a tap cannot shorten.
  //
  // Four cases, read off the session and the player row:
  //   no session                       the sign in landing
  //   a real account, no player row    the name step
  //   an anonymous tester, a player    the landing again in link mode, which
  //                                     offers to keep the account and can be
  //                                     skipped
  //   anything else                    Today
  //
  // autoOpenFeed hands a player who ALREADY posted today straight on to the
  // crew page: the dare has nothing left to ask them, and Today would just
  // be a screen to tap through. Today decides it, not the splash, because
  // Today already runs that query. Nothing extra happens here.
  Future<void> _route() async {
    final results = await Future.wait<Object?>([_done.future, _next()]);
    if (!mounted) return;
    final next = results[1] as Widget;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => next),
    );
  }

  // On a network failure we answer TODAY rather than the landing: sending a
  // player who has a live session back through onboarding would risk a second
  // player row and orphan every spot the first one posted. Today has its own
  // Retry.
  Future<Widget> _next() async {
    final String uid;
    final bool anonymous;
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return const InvitationScreen();
      uid = user.id;
      anonymous = user.isAnonymous;
    } catch (e) {
      // No client at all, which happens in the widget test where Supabase is
      // never initialized. Nothing to resume, so onboarding it is.
      debugPrint('[splash] no Supabase client: $e');
      return const InvitationScreen();
    }
    try {
      final player = await supabase
          .from('players')
          .select('id')
          .eq('id', uid)
          .maybeSingle();
      if (player == null) {
        return anonymous ? const InvitationScreen() : const RegisterScreen();
      }
      if (anonymous) return const InvitationScreen(linkExisting: true);
    } catch (e) {
      debugPrint('[splash] player lookup failed: $e');
    }
    return const TodayScreen(autoOpenFeed: true);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _skip,
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: SpotColors.background,
        body: Stack(
          children: [
            // The finished page, in place from the first frame.
            Center(
              child: Column(
                mainAxisAlignment: .center,
                children: [
                  Text(
                    'Spot',
                    style: GoogleFonts.anton(
                      fontSize: 72,
                      color: SpotColors.pureWhite,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 44),
                  LogoSticker(size: _logoSide, dotKey: _dotKey, hideDot: true),
                ],
              ),
            ),
            // The dot on its way home, over everything.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _DotRevealPainter(
                      progress: _reveal.value,
                      burst: _burst.value,
                      restingDot: _restingDot,
                      dotRadius: _dotRadius,
                      emojiSprite: _emojiSprite,
                      ratio: _ratio,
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

// Paints the dot between "swallows the screen" and "sits on the sticker".
//
// It is never taken away. At rest it covers the sticker's own dot exactly,
// so removing it would show nothing and cost a pop on a still frame.
class _DotRevealPainter extends CustomPainter {
  const _DotRevealPainter({
    required this.progress,
    required this.burst,
    required this.restingDot,
    required this.dotRadius,
    required this.emojiSprite,
    required this.ratio,
  });

  // 0 swallows the screen, 1 is the dot at rest on the sticker.
  final double progress;
  // 0 the dot has just landed, 1 the bounce is over and the emoji are gone.
  final double burst;
  final Offset? restingDot;
  final double dotRadius;
  // The reactions in flight order, one cell each, drawn at [ratio].
  final ui.Image? emojiSprite;
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = SpotColors.bratLime
      ..isAntiAlias = true;

    // Before the logo has been laid out there is nothing to aim at, so the
    // screen is plain lime. That IS the reveal's first frame, and the launch
    // screen's colour.
    final dot = restingDot;
    if (dot == null) {
      canvas.drawRect(Offset.zero & size, fill);
      return;
    }

    final centre = Offset(size.width / 2, size.height / 2);
    // The half diagonal: a circle of that radius from the centre swallows
    // the screen.
    final maxRadius = 1.02 * centre.distance;

    // log r, not r. A thirty fold collapse interpolated on r spends four
    // fifths of its range in the first quarter and reads as a snap. On log r
    // the lime edge keeps a steady apparent speed, which is what makes a
    // short beat enough.
    final radius =
        dotRadius *
        math.exp((1 - progress) * math.log(maxRadius / dotRadius)) *
        _bounce();
    final at = Offset.lerp(centre, dot, progress)!;

    canvas.drawCircle(at, radius, fill);
    // The sticker's own black edge, the same width at every size, so the
    // blob reads as the dot all the way down.
    canvas.drawCircle(
      at,
      radius - SpotSizes.stickerBorder / 2,
      Paint()
        ..color = SpotColors.stickerBlack
        ..style = PaintingStyle.stroke
        ..strokeWidth = SpotSizes.stickerBorder
        ..isAntiAlias = true,
    );

    if (burst > 0 && burst < 1) {
      _paintRing(canvas, dot);
      _paintEmoji(canvas, dot);
    }
  }

  // A damped spring on landing: the dot swells by half, dips and settles.
  // Exactly 1 at both ends, so the resting frame is the sticker's own.
  double _bounce() {
    if (burst <= 0 || burst >= 1) return 1;
    return 1 + 0.55 * math.exp(-3.2 * burst) * math.sin(3 * math.pi * burst);
  }

  // A lime shockwave leaving the dot, thinning as it goes.
  void _paintRing(Canvas canvas, Offset dot) {
    final eased = Curves.easeOutCubic.transform(burst);
    final radius = dotRadius * (1.2 + 14 * eased);
    final ring = Paint()
      ..color = SpotColors.bratLime.withValues(alpha: 1 - burst * burst)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 + 16 * (1 - eased)
      ..isAntiAlias = true;
    canvas.drawCircle(dot, radius, ring);
  }

  // The five reactions thrown up out of the dot in a fan, falling back under
  // gravity, spinning, fading over the last third. Each has its own speed so
  // the fan never reads as a flat arc. All five in one drawAtlas call off the
  // sprite, the fade is the paint's alpha.
  void _paintEmoji(Canvas canvas, Offset dot) {
    final sprite = emojiSprite;
    if (sprite == null) return;
    const speeds = [700.0, 800.0, 900.0, 820.0, 720.0];
    const spins = [-5.0, 3.5, -2.0, -3.5, 5.5];
    const gravity = 1300.0;
    final t = burst * _burstSeconds;
    final fade = burst < 0.6 ? 1.0 : (1 - (burst - 0.6) / 0.4);
    final pop = Curves.easeOutBack.transform((burst / 0.2).clamp(0.0, 1.0));
    final cell = _emojiCell * ratio;
    final count = kReactionEmoji.length;
    final transforms = <RSTransform>[];
    final rects = <Rect>[];
    for (var i = 0; i < count; i++) {
      // From 150 to 30 degrees above the horizontal, left to right.
      final angle = -math.pi * (8 / 9 - (14 / 18) * i / (count - 1));
      final speed = speeds[i % speeds.length];
      transforms.add(
        RSTransform.fromComponents(
          rotation: spins[i % spins.length] * t,
          scale: pop / ratio,
          anchorX: cell / 2,
          anchorY: cell / 2,
          translateX: dot.dx + math.cos(angle) * speed * t,
          translateY:
              dot.dy + math.sin(angle) * speed * t + 0.5 * gravity * t * t,
        ),
      );
      rects.add(Rect.fromLTWH(cell * i, 0, cell, cell));
    }
    canvas.drawAtlas(
      sprite,
      transforms,
      rects,
      null,
      null,
      null,
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, fade.clamp(0.0, 1.0))
        ..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_DotRevealPainter old) =>
      progress != old.progress ||
      burst != old.burst ||
      restingDot != old.restingDot ||
      dotRadius != old.dotRadius ||
      emojiSprite != old.emojiSprite;
}
