import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../daily_emoji.dart';
import '../theme.dart';
import '../widgets/slay_burst.dart';
import 'feed.dart';

// The moment right after a spot is posted, before the crew page: the word
// SPOTTED on a lime sticker over the share card's violet and pink, and a
// hundred of the day's emoji thrown across the screen. The word stays English
// in every language, Clement's call 11 Oct, the verb does not translate.
//
// It replaces itself with the crew page after a beat, or on a tap. The crew
// page loads on its own the moment it is built, so nothing waits here.
class SpottedScreen extends StatefulWidget {
  const SpottedScreen({super.key, required this.prompt});

  final Map<String, dynamic> prompt;

  @override
  State<SpottedScreen> createState() => _SpottedScreenState();
}

class _SpottedScreenState extends State<SpottedScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  Timer? _timer;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _pop.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showSlayBurst(context, emoji: emojiOfDay(), plusOnes: false);
    });
    _timer = Timer(const Duration(milliseconds: 2400), _leave);
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CommunityFeedScreen(prompt: widget.prompt),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: SpotColors.background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              right: -size.width * 0.35,
              top: -size.width * 0.2,
              child: _disc(size.width * 0.9, SpotColors.electricViolet),
            ),
            Positioned(
              left: -size.width * 0.4,
              bottom: -size.width * 0.3,
              child: _disc(size.width * 1.0, SpotColors.pink),
            ),
            Center(
              child: ScaleTransition(
                scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
                child: Transform.rotate(
                  angle: -0.06,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: SpotColors.bratLime,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: SpotColors.stickerBlack,
                        width: SpotSizes.stickerBorder,
                      ),
                    ),
                    child: FittedBox(
                      child: Text(
                        'SPOTTED!',
                        style: GoogleFonts.anton(
                          fontSize: 76,
                          height: 1.05,
                          color: SpotColors.stickerBlack,
                        ),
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

  Widget _disc(double d, Color c) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );
}
