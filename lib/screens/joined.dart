import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';
import 'today.dart';

// Interstitiel de confirmation (maquettes "Crew joined!" / "Crew created!"):
// celebration confetti (meme recette deux salves que le disclaimer du
// portfolio, aux couleurs de la marque), puis bascule automatique sur Today.
class JoinedScreen extends StatefulWidget {
  const JoinedScreen({super.key, required this.isJoin});

  final bool isJoin;

  @override
  State<JoinedScreen> createState() => _JoinedScreenState();
}

class _JoinedScreenState extends State<JoinedScreen> {
  Timer? _timer;
  // Deux salves: une dense et rapide, une plus large et plus lente.
  final _burst1 = ConfettiController(
    duration: const Duration(milliseconds: 500),
  );
  final _burst2 = ConfettiController(
    duration: const Duration(milliseconds: 500),
  );

  @override
  void initState() {
    super.initState();
    _burst1.play();
    _burst2.play();
    _timer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const TodayScreen()),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _burst1.dispose();
    _burst2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SpotSizes.screenPadH,
                vertical: SpotSizes.screenPadV,
              ),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: SvgPicture.asset(
                      'assets/brand/spot_a_reverse.svg',
                      width: 32,
                      height: 32,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    widget.isJoin ? 'Joined!' : 'Created!',
                    style: text.displayMedium
                        ?.copyWith(color: SpotColors.bratLime),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  const Zigzag(),
                  const Spacer(),
                ],
              ),
            ),
            // Confetti au centre, sur le titre.
            Align(
              child: ConfettiWidget(
                confettiController: _burst1,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                numberOfParticles: 90,
                minBlastForce: 20,
                maxBlastForce: 42,
                gravity: 0.32,
                colors: _confettiColors,
              ),
            ),
            Align(
              child: ConfettiWidget(
                confettiController: _burst2,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                numberOfParticles: 40,
                minBlastForce: 12,
                maxBlastForce: 28,
                gravity: 0.22,
                minimumSize: const Size(6, 6),
                maximumSize: const Size(10, 10),
                colors: _confettiColors,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _confettiColors = [
  SpotColors.bratLime,
  SpotColors.billiesGreen,
  SpotColors.pureWhite,
];
