import 'package:flutter/material.dart';

import '../config.dart';
import '../member_spot.dart';
import '../theme.dart';
import 'slay_pile.dart';
import 'spot_image.dart';

// One spot as a card, Mix 3: the target in a black sticker frame, the selfie
// as a tilted thumbnail hanging off the top left corner, the distinction
// stickers off the top right, the name on a black chip. Under the card, on
// the crew page, what the crew did with it: the reactions it took and how
// many comments.
// Used by the crew page as a card of a fixed height, two to a row, and by the
// Favourites album as a grid cell, which passes no height and no footer.
// No FREE badge: an off-prompt capture is already announced by its day
// section, which reads "Freestyle" instead of a prompt.
class SpotTile extends StatelessWidget {
  const SpotTile({
    super.key,
    required this.spot,
    required this.favorite,
    required this.onTap,
    this.photoHeight,
    this.showFooter = false,
  });

  final MemberSpot spot;
  final bool favorite;
  final VoidCallback onTap;
  // Null lets the card fill whatever its parent hands it, a grid cell.
  final double? photoHeight;
  final bool showFooter;

  static const double _radius = 22;

  // A small stable tilt per spot, so a column of cards does not read as a
  // row of identical stamps and a card does not change angle on a reload.
  double get _thumbAngle {
    const angles = [-0.14, 0.105, -0.087]; // -8, 6, -5 degrees
    return angles[spot.id.hashCode.abs() % angles.length];
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final selfieUrl = spot.selfieUrl;
    final card = Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        // The frame is the container BACKGROUND, revealed by the padding, so
        // the image clip can never eat it.
        Container(
          padding: const EdgeInsets.all(SpotSizes.stickerBorder),
          decoration: BoxDecoration(
            color: SpotColors.stickerBlack,
            borderRadius: BorderRadius.circular(_radius),
          ),
          child: ClipRRect(
            borderRadius:
                BorderRadius.circular(_radius - SpotSizes.stickerBorder),
            // Decoded at the card's size, not the upload's 1440 pixels: forty
            // full size decodes were what a scroll of the crew page paid. The
            // longest side, so a portrait photo still covers any card shape.
            child: LayoutBuilder(
              builder: (context, box) {
                final side = box.biggest.longestSide;
                // The small copy when the spot has one, kept on the phone
                // either way (spot_image.dart).
                final thumb = spot.spotThumbUrl;
                return SpotImage(
                  url: thumb ?? spot.spotUrl,
                  path: thumb == null
                      ? spot.spotPath
                      : thumbPathOf(spot.spotPath),
                  cacheWidth: side.isFinite
                      ? (side * MediaQuery.devicePixelRatioOf(context)).round()
                      : null,
                );
              },
            ),
          ),
        ),
        if (selfieUrl != null)
          Positioned(
            left: -8,
            top: -8,
            child: Transform.rotate(
              angle: _thumbAngle,
              child: Container(
                width: 58,
                height: 58,
                padding: const EdgeInsets.all(SpotSizes.stickerBorder),
                decoration: BoxDecoration(
                  color: SpotColors.stickerBlack,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: SpotImage(
                    url: spot.selfieThumbUrl ?? selfieUrl,
                    path: spot.selfieThumbUrl == null
                        ? (spot.selfiePath ?? selfieUrl)
                        : thumbPathOf(spot.selfiePath!),
                    cacheWidth:
                        (58 * MediaQuery.devicePixelRatioOf(context)).round(),
                  ),
                ),
              ),
            ),
          ),
        // A spot can hold both distinctions, and then wears both stickers.
        Positioned(
          right: -8,
          top: -10,
          child: Column(
            crossAxisAlignment: .end,
            children: [
              if (spot.isTopSpot) _distinctionBadge(SpotDistinction.topSpot),
              if (spot.isTopSpot && spot.isFirstSpot)
                const SizedBox(height: 4),
              if (spot.isFirstSpot)
                _distinctionBadge(SpotDistinction.firstSpot),
              // The hidden sweep's stamps, piled, under the others.
              if (spot.slayCount > 0) ...[
                const SizedBox(height: 4),
                SlayPile(count: spot.slayCount, size: 62),
              ],
            ],
          ),
        ),
        Positioned(
          left: 12,
          bottom: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: SpotColors.stickerBlack,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              spot.displayName,
              style: text.bodySmall?.copyWith(
                fontSize: 12,
                color: SpotColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (kFavoritesEnabled && favorite)
          const Positioned(
            right: 12,
            bottom: 12,
            child: Icon(
              Icons.favorite,
              size: 18,
              color: SpotColors.bratLime,
            ),
          ),
      ],
    );

    final footer = showFooter ? _footer(text) : null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: photoHeight == null
          ? card
          : Column(
              crossAxisAlignment: .stretch,
              mainAxisSize: .min,
              children: [
                SizedBox(height: photoHeight, child: card),
                ?footer,
              ],
            ),
    );
  }

  // What the crew did with the spot: one chip with every emoji it took and
  // the number of reactions, then the comment count. Null when there is
  // nothing to say, so a quiet spot keeps no empty line under it.
  Widget? _footer(TextTheme text) {
    final emojis = [
      for (final e in kReactionEmoji)
        if ((spot.reactionCounts[e] ?? 0) > 0) e,
    ];
    final reactions =
        emojis.fold<int>(0, (sum, e) => sum + spot.reactionCounts[e]!);
    final comments = spot.comments.length;
    if (reactions == 0 && comments == 0) return null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
      child: Row(
        children: [
          if (reactions > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: SpotColors.surfaceDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: SpotColors.pureWhite.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                mainAxisSize: .min,
                children: [
                  Text(
                    emojis.join(),
                    style: const TextStyle(fontSize: 14, letterSpacing: 1),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$reactions',
                    style: text.labelLarge?.copyWith(
                      fontSize: 12,
                      color: SpotColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
          if (comments > 0) ...[
            const Icon(
              Icons.chat_bubble_outline,
              size: 15,
              color: SpotColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              '$comments',
              style: text.labelLarge?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: SpotColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Distinction sticker: label and colour both come from tokens. TOP SPOT is
  // the round pink pastille, two lines, tilted 12 degrees; 1ST SPOT is the
  // lime label, tilted 9.
  Widget _distinctionBadge(SpotDistinction d) {
    final label = SpotDistinctions.labelFor(d)!;
    final color = SpotDistinctions.colorFor(d)!;
    if (d == SpotDistinction.topSpot) {
      return SpotSticker(
        label: label.replaceFirst(' ', '\n'),
        color: color,
        angle: 0.21,
        circle: true,
        size: 62,
      );
    }
    return SpotSticker(label: label, color: color);
  }
}
