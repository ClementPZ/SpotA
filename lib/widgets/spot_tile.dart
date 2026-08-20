import 'package:flutter/material.dart';

import '../config.dart';
import '../screens/member.dart';
import '../theme.dart';

// One spot as a tile, used by the crew grid and the Favourites album: the
// target, the selfie inset (its border is the container background, so it
// never gets clipped), the display name in the member colour, the
// validation count, and a heart when favourited. A decorated spot also
// carries a gradient frame and its badge.
// No FREE badge: an off-prompt capture is already announced by its day
// section, which reads "Freestyle" instead of a prompt, and the badge only
// crowded the corner (mockups p.3).
class SpotTile extends StatelessWidget {
  const SpotTile({
    super.key,
    required this.spot,
    required this.favorite,
    required this.onTap,
  });

  final MemberSpot spot;
  final bool favorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final selfieUrl = spot.selfieUrl;
    final frame = SpotDistinctions.colorFor(spot.distinction);
    final tile = ClipRRect(
        borderRadius: BorderRadius.circular(SpotRadius.image),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              spot.spotUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: SpotColors.surfaceDark),
            ),
            if (selfieUrl != null)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  width: 44,
                  height: 56,
                  padding: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    color: SpotColors.bratLime,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8.5),
                    child: Image.network(
                      selfieUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const ColoredBox(color: SpotColors.surfaceDark),
                    ),
                  ),
                ),
              ),
            // Top-left badges: distinction, FREE (off-prompt), validations.
            Positioned(
              left: 6,
              top: 6,
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  // A spot can hold both distinctions but wears one frame,
                  // so both badges show even though the frame renders a
                  // single one.
                  if (spot.isTopSpot) ...[
                    _distinctionChip(SpotDistinction.topSpot, text),
                    const SizedBox(height: 4),
                  ],
                  if (spot.isFirstSpot) ...[
                    _distinctionChip(SpotDistinction.firstSpot, text),
                    const SizedBox(height: 4),
                  ],
                  if (spot.validationCount > 0) ...[
                    // At threshold the chip goes solid, peer-validated.
                    // Below it the chip stays dark and the count is still
                    // climbing.
                    if (spot.isValidated)
                      _chip('✓ ${spot.validationCount}', SpotColors.electricViolet,
                          text)
                    else
                      _darkChip('✓ ${spot.validationCount}', text),
                  ],
                ],
              ),
            ),
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: SpotColors.blackBrat.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  spot.displayName,
                  style: text.bodySmall?.copyWith(
                    color: SpotColors.pureWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (kFavoritesEnabled && favorite)
              const Positioned(
                right: 8,
                bottom: 8,
                child: Icon(
                  Icons.favorite,
                  size: 18,
                  color: SpotColors.bratLime,
                ),
              ),
          ],
        ),
      );

    return GestureDetector(
      onTap: onTap,
      // The frame is the container BACKGROUND, revealed by the padding.
      // Same trick as the selfie inset: the image clip can never eat it.
      child: frame == null
          ? tile
          : Container(
              padding: const EdgeInsets.all(SpotDistinctions.borderWidth),
              decoration: BoxDecoration(
                color: frame,
                borderRadius: BorderRadius.circular(
                  SpotRadius.image + SpotDistinctions.borderWidth,
                ),
              ),
              child: tile,
            ),
    );
  }

  Widget _chip(String label, Color bg, TextTheme text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: text.bodySmall?.copyWith(
          color: SpotColors.blackBrat,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // Distinction badge: label and colour both come from tokens, and it is
  // the same colour the frame wears.
  Widget _distinctionChip(SpotDistinction d, TextTheme text) => _chip(
        SpotDistinctions.labelFor(d)!,
        SpotDistinctions.colorFor(d)!,
        text,
      );

  Widget _darkChip(String label, TextTheme text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: SpotColors.blackBrat.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: text.bodySmall?.copyWith(
          color: SpotColors.electricViolet,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
