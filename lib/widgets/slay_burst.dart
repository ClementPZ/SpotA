import 'dart:math' as math;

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
// 108 copies of half the size: more than the 80 or so a phone was safe with at
// full size, but they are small and the whole thing lasts a second.
// Every copy is a plain Text moved by one clock, the fade is one Opacity for
// the whole pile rather than one per copy.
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

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final diag = math.sqrt(size.width * size.width + size.height * size.height);
    final centre = Offset(size.width / 2, size.height / 2);
    final text = Theme.of(context).textTheme;
    // Material: an Overlay entry sits outside the Scaffold, so without one
    // every emoji here wears the yellow double underline.
    return Material(
      type: MaterialType.transparency,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_clock.value);
            // Whole until 60 percent, then gone.
            final fade = _clock.value < 0.6
                ? 1.0
                : (1 - (_clock.value - 0.6) / 0.4).clamp(0.0, 1.0);
            return Opacity(
              opacity: fade,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final s in _shards)
                    Positioned(
                      left: centre.dx -
                          s.size / 2 +
                          math.cos(s.angle) * s.reach * diag * t,
                      top: centre.dy -
                          s.size / 2 +
                          math.sin(s.angle) * s.reach * diag * t,
                      child: Transform.rotate(
                        angle: s.spin * t,
                        child: Transform.scale(
                          scale: 0.3 + 0.9 * t,
                          child: s.plusOne && widget.plusOnes
                              ? _PlusOne(size: s.size)
                              : Text(
                                  widget.emoji,
                                  style: TextStyle(fontSize: s.size),
                                ),
                        ),
                      ),
                    ),
                  if (widget.caption != null)
                    Positioned(
                      left: 24,
                      right: 24,
                      top: size.height * 0.62,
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
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// A "+1" thrown with the emoji: bold white with a black outline so it reads on
// any photo.
class _PlusOne extends StatelessWidget {
  const _PlusOne({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size * 0.9,
      fontWeight: FontWeight.w900,
      height: 1,
    );
    return Stack(
      children: [
        Text(
          '+1',
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.16
              ..color = SpotColors.stickerBlack,
          ),
        ),
        Text('+1', style: style.copyWith(color: SpotColors.pureWhite)),
      ],
    );
  }
}
