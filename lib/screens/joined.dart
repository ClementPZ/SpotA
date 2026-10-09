import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../notifications.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/today_bar.dart';
import 'rules.dart';

// Confirmation interstitial ("Crew joined!" / "Crew created!" mockups): a
// confetti celebration, same two-burst recipe as the portfolio disclaimer
// but in brand colours, then it moves on to the rules by itself.
class JoinedScreen extends StatefulWidget {
  const JoinedScreen({super.key, required this.isJoin});

  final bool isJoin;

  @override
  State<JoinedScreen> createState() => _JoinedScreenState();
}

class _JoinedScreenState extends State<JoinedScreen> {
  Timer? _timer;
  // Two bursts: one dense and fast, one wider and slower.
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
    // Stage 1 of the notification ask. The crew is joined, so the daily
    // reminder finally means something. iOS only ever shows this dialog once,
    // hence asking here rather than at cold launch. Not awaited: the system
    // dialog sits on top while the confetti runs and Today loads behind it.
    unawaited(requestAndScheduleReminder());
    // The rules come between here and Today. A player only ever crosses
    // this screen once, so it is the one place the game can be explained
    // without nagging anybody twice.
    _timer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const RulesScreen()),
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
    final l10n = AppLocalizations.of(context)!;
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
                  const Spacer(flex: 3),
                  const Center(child: LogoSticker(size: 92)),
                  const SizedBox(height: 44),
                  // The word on a big lime sticker, slightly tilted.
                  Center(
                    child: Transform.rotate(
                      angle: -0.035, // -2 degrees
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: SpotColors.bratLime,
                          borderRadius: BorderRadius.circular(18),
                          border: const Border.fromBorderSide(BorderSide(
                            color: SpotColors.stickerBlack,
                            width: SpotSizes.stickerBorder,
                          )),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            (widget.isJoin
                                    ? l10n.joinedTitleJoin
                                    : l10n.joinedTitleCreate)
                                .toUpperCase(),
                            style: GoogleFonts.anton(
                              fontSize: 56,
                              height: 1.1,
                              color: SpotColors.stickerBlack,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(flex: 4),
                ],
              ),
            ),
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
  SpotColors.electricViolet,
  SpotColors.bratLime,
  SpotColors.pink,
];
