import 'package:flutter/material.dart';

import '../screens/member.dart';
import '../theme.dart';

// Vignette d'un spot (grille crew et album Favorites): la cible, le selfie
// incruste (bord = fond du conteneur, jamais rogne), le pseudo a la couleur
// membre, badge FREE pour une capture libre, compteur de validations, coeur
// si favori. Un spot distingue (premier a spotter le prompt) porte en plus un
// cadre degrade et son badge.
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
    final frame = SpotDistinctions.colorsFor(spot.distinction);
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
                    color: SpotColors.billiesGreen,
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
            // Badges haut-gauche: distinction, FREE (capture libre), validations.
            Positioned(
              left: 6,
              top: 6,
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  // Les deux distinctions sont cumulables, le cadre non: on
                  // affiche donc les deux badges meme si le cadre n'en rend
                  // qu'un seul.
                  if (spot.isTopSpot) ...[
                    _distinctionChip(SpotDistinction.topSpot, text),
                    const SizedBox(height: 4),
                  ],
                  if (spot.isFirstSpot) ...[
                    _distinctionChip(SpotDistinction.firstSpot, text),
                    const SizedBox(height: 4),
                  ],
                  if (spot.isFree) _chip('FREE', SpotColors.bratLime, text),
                  if (spot.validationCount > 0) ...[
                    if (spot.isFree) const SizedBox(height: 4),
                    // Seuil atteint: chip plein (valide par les pairs). En
                    // dessous: chip sombre, le compte progresse encore.
                    if (spot.isValidated)
                      _chip('✓ ${spot.validationCount}', SpotColors.bratLime,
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
            if (favorite)
              const Positioned(
                right: 8,
                bottom: 8,
                child: Icon(
                  Icons.favorite,
                  size: 18,
                  color: SpotColors.billiesGreen,
                ),
              ),
          ],
        ),
      );

    return GestureDetector(
      onTap: onTap,
      // Le cadre est le FOND du conteneur (revele par le padding), meme
      // technique que l'incrustation selfie: il n'est jamais rogne par le clip
      // de l'image.
      child: frame == null
          ? tile
          : Container(
              padding: const EdgeInsets.all(SpotDistinctions.borderWidth),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: frame,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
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

  // Badge d'une distinction: libelle et degrade viennent tous deux des tokens.
  Widget _distinctionChip(SpotDistinction d, TextTheme text) {
    return _gradientChip(
      SpotDistinctions.labelFor(d)!,
      SpotDistinctions.colorsFor(d)!,
      text,
    );
  }

  // Badge de distinction: meme degrade que le cadre, texte noir.
  Widget _gradientChip(String label, List<Color> colors, TextTheme text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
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
          color: SpotColors.bratLime,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
