import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config.dart';
import '../main.dart';
import '../pin_path.dart';
import '../theme.dart';
import 'invitation.dart';
import 'today.dart';

// The whole splash, burst included. A tap cuts it short.
const _splashBeat = Duration(milliseconds: 1500);
// The brand icon's drawn side.
const _iconSide = 240.0;
// The lime reveal fills the first part of the beat. The pin lands there, and
// the burst runs from that moment to the end, so the last frame is still.
const _revealEnd = 0.55;
// How long the burst lasts, in seconds, for the emoji's flight.
const _burstSeconds = 0.675;

// Brand splash: Electric Violet background plus the brand icon
// (assets/brand/spot_a_icon.svg), revealed by the pin.
//
// The page below is composed from the first frame and never moves. What
// animates is the pin itself, drawn Brat Lime and blown up until it
// overflows the screen, then shrinking and travelling into its place in the
// icon. The violet is never faded in, it is UNCOVERED. Once the pin lands it
// bounces, a lime ring leaves it and the five reactions fly off it.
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

  // Fires when the pin is home, whether it played out or the player tapped
  // through it. Routing waits on this, not on a bare timer.
  final Completer<void> _done = Completer<void>();

  final GlobalKey _iconKey = GlobalKey();

  // Where the pin's head comes to rest, in screen coordinates. Null until
  // the icon has been laid out, one frame in.
  Offset? _restingHead;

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
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // The reveal aims at the icon as it was actually laid out rather than at
  // a copy of the layout maths, so changing the type or the spacing above
  // cannot land the pin somewhere else in silence.
  void _measureAndStart() {
    final box = _iconKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      // Nothing to aim at. Better a splash with no reveal than a lime
      // screen that never opens.
      debugPrint('[splash] icon not laid out, skipping the reveal');
      _finish();
      return;
    }
    final topLeft = box.localToGlobal(Offset.zero);
    setState(() {
      _restingHead = topLeft +
          Offset(
            PinPath.headCentreX * box.size.width,
            PinPath.headCentreY * box.size.height,
          );
    });
    _controller.forward();
  }

  // A tap jumps to the last frame. No fade: the painted pin is already the
  // same shape in the same place as the one in the icon, so landing on it
  // early shows nothing.
  void _skip() {
    if (_done.isCompleted) return;
    _controller.value = 1;
    _finish();
  }

  void _finish() {
    if (!_done.isCompleted) _done.complete();
  }

  // A returning player resumes: their anonymous session lives on the device,
  // so they land on Today with their name and their spots intact. Only a
  // device with no session, or one whose player never joined a crew, gets
  // the invite screen. The lookup runs UNDER the reveal rather than after
  // it, so a fast network costs nothing. A slow one holds the last frame,
  // which a tap cannot shorten.
  //
  // autoOpenFeed hands a player who ALREADY posted today straight on to the
  // crew page: the dare has nothing left to ask them, and Today would just
  // be a screen to tap through. Today decides it, not the splash, because
  // Today already runs that query. Nothing extra happens here.
  Future<void> _route() async {
    final results = await Future.wait<Object?>([_done.future, _hasCrew()]);
    if (!mounted) return;
    final resume = results[1] == true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => resume
            ? const TodayScreen(autoOpenFeed: true)
            : const InvitationScreen(),
      ),
    );
  }

  // Does this device already hold a session attached to a crew? On a network
  // failure we answer YES rather than no: sending a player who has a live
  // session back through onboarding would mint a second anonymous player and
  // orphan every spot the first one posted. Today has its own Retry.
  Future<bool> _hasCrew() async {
    final String uid;
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return false;
      uid = user.id;
    } catch (e) {
      // No client at all, which happens in the widget test where Supabase is
      // never initialized. Nothing to resume, so onboarding it is.
      debugPrint('[splash] no Supabase client: $e');
      return false;
    }
    try {
      final player = await supabase
          .from('players')
          .select('group_id')
          .eq('id', uid)
          .maybeSingle();
      return player?['group_id'] != null;
    } catch (e) {
      debugPrint('[splash] crew lookup failed: $e');
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _skip,
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: SpotColors.electricViolet,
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
                      color: SpotColors.black,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 32),
                  // The brand icon as is. Its violet square melts into the
                  // background, leaving the "a" and its lime pin.
                  SvgPicture.asset(
                    'assets/brand/spot_a_icon.svg',
                    key: _iconKey,
                    width: _iconSide,
                    height: _iconSide,
                  ),
                ],
              ),
            ),
            // The pin on its way home, over everything.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _PinRevealPainter(
                      progress: _reveal.value,
                      burst: _burst.value,
                      restingHead: _restingHead,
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

// Paints the pin between "swallows the screen" and "sits in the icon".
//
// It is never taken away. At rest it covers the icon's own pin exactly, so
// removing it would only make the pin's little counter appear, an eight
// pixel detail popping in on a still frame. Leaving it costs that counter
// for as long as the splash lives, and costs nothing visible.
class _PinRevealPainter extends CustomPainter {
  const _PinRevealPainter({
    required this.progress,
    required this.burst,
    required this.restingHead,
  });

  // 0 swallows the screen, 1 is the pin at rest in the icon.
  final double progress;
  // 0 the pin has just landed, 1 the bounce is over and the emoji are gone.
  final double burst;
  final Offset? restingHead;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = SpotColors.bratLime
      ..isAntiAlias = true;

    // Before the icon has been laid out there is nothing to aim at, so the
    // screen is plain lime. That IS the reveal's first frame.
    final head = restingHead;
    if (head == null) {
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }

    final centre = Offset(size.width / 2, size.height / 2);
    // Offset.distance from the origin to the centre is the half diagonal:
    // the head alone, at this scale, swallows the screen from the centre.
    // The droplet is wider than its head, so this errs on the safe side.
    final maxScale = 1.02 * centre.distance / (PinPath.headRadius * _iconSide);

    // log k, not k. A thirty fold collapse interpolated on k spends four
    // fifths of its range in the first quarter of the beat and reads as a
    // snap. On log k the lime edge keeps a steady apparent speed, which
    // is what makes one second enough.
    final scale = math.exp((1 - progress) * math.log(maxScale)) * _bounce();
    final at = Offset.lerp(centre, head, progress)!;

    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    canvas.translate(
      -PinPath.headCentreX * _iconSide,
      -PinPath.headCentreY * _iconSide,
    );
    canvas.drawPath(PinPath.outline(_iconSide), paint);
    canvas.restore();

    if (burst > 0 && burst < 1) {
      _paintRing(canvas, head);
      _paintEmoji(canvas, head);
    }
  }

  // A damped spring on landing: the pin swells by about a fifth, dips and
  // settles. Exactly 1 at both ends, so the resting frame is the icon's own.
  double _bounce() {
    if (burst <= 0 || burst >= 1) return 1;
    return 1 + 0.55 * math.exp(-3.2 * burst) * math.sin(3 * math.pi * burst);
  }

  // A lime shockwave leaving the pin, thinning as it goes.
  void _paintRing(Canvas canvas, Offset head) {
    final eased = Curves.easeOutCubic.transform(burst);
    final radius = PinPath.headRadius * _iconSide * (1.2 + 9 * eased);
    final ring = Paint()
      ..color = SpotColors.bratLime.withValues(alpha: 1 - burst * burst)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 + 16 * (1 - eased)
      ..isAntiAlias = true;
    canvas.drawCircle(head, radius, ring);
  }

  // The five reactions thrown up out of the pin in a fan, falling back under
  // gravity, spinning, fading over the last third. Each has its own speed so
  // the fan never reads as a flat arc.
  void _paintEmoji(Canvas canvas, Offset head) {
    const speeds = [700.0, 800.0, 900.0, 820.0, 720.0];
    const spins = [-5.0, 3.5, -2.0, -3.5, 5.5];
    const gravity = 1300.0;
    final t = burst * _burstSeconds;
    final fade = burst < 0.6 ? 1.0 : (1 - (burst - 0.6) / 0.4);
    final pop = Curves.easeOutBack.transform((burst / 0.2).clamp(0.0, 1.0));
    final count = kReactionEmoji.length;
    for (var i = 0; i < count; i++) {
      // From 150 to 30 degrees above the horizontal, left to right.
      final angle = -math.pi * (8 / 9 - (14 / 18) * i / (count - 1));
      final at = head +
          Offset(
            math.cos(angle) * speeds[i % speeds.length] * t,
            math.sin(angle) * speeds[i % speeds.length] * t +
                0.5 * gravity * t * t,
          );
      final tp = TextPainter(
        text: TextSpan(
          text: kReactionEmoji[i],
          style: TextStyle(
            fontSize: 68,
            color: Colors.white.withValues(alpha: fade),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(spins[i % spins.length] * t);
      canvas.scale(pop);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_PinRevealPainter old) =>
      progress != old.progress ||
      burst != old.burst ||
      restingHead != old.restingHead;
}
