import 'package:flutter/material.dart';

import '../theme.dart';

// The round translucent action button, shared by the capture screens and the
// spot page so "the same icon as on the spot screen" is literally the same
// widget. It was a rounded SQUARE on the member rail until 23 Aug and a
// full-width CTA in capture; the mockups of that day made both a circle.
//
// Translucent rather than solid: these sit on top of a photo, and the point
// of an overlay on an image is that the image stays readable behind it.
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    this.icon,
    this.emoji,
    required this.onTap,
    required this.semanticLabel,
    this.label,
    this.activeColor,
    this.fillWhenActive = false,
    this.iconTurns = 0,
    this.scrim = 0.45,
    this.size = SpotSizes.iconButton,
  }) : assert(icon != null || emoji != null, 'needs an icon or an emoji');

  final IconData? icon;
  // A reaction glyph instead of a font icon. Emoji are already coloured and
  // cannot be tinted, so on this button activeColor fills the background
  // disc instead of the glyph, see build().
  final String? emoji;
  // Null disables the button, which fades rather than removing it: an action
  // you are not allowed (voting on your own spot) has to stay legible as an
  // action that exists.
  final VoidCallback? onTap;
  // Never optional. These buttons carry no label of their own in the resting
  // state, so without this a screen reader reads an unnamed button.
  final String semanticLabel;
  // The helper text the spot page reveals behind its More button. Null keeps
  // the button a circle; set, it stretches into a pill with the text on the
  // left and the icon still on the right, so the icon does not move as the
  // label arrives.
  final String? label;
  // MY vote, in the colour of the screen. Null leaves the icon white.
  final Color? activeColor;
  // Fills the disc with activeColor and keeps the glyph readable on it,
  // the way an emoji button already behaves. A tinted icon on the dark disc
  // vanishes when the tint is the violet, see the spot page's reaction and
  // comment buttons.
  final bool fillWhenActive;
  // Turns to rotate the icon to, animated. The spot page's More button uses
  // -0.25 so its three dots tip from vertical to horizontal as the labels
  // come out, which is the one bit of feedback saying the rail opened rather
  // than that something appeared next to it.
  final double iconTurns;
  // How dark the disc is. The member page has sat at 0.45 since it shipped
  // and nothing was measured on it, DESIGN.md; the capture stages pass 0.55,
  // the value their panel, flash toggle and location chip already share. A
  // scrim that drifts between surfaces on ONE screen reads as a rendering
  // bug, so the caller matches its own screen rather than taking a default.
  final double scrim;
  final double size;

  @override
  Widget build(BuildContext context) {
    final filled =
        (emoji != null || fillWhenActive) &&
        onTap != null &&
        activeColor != null;
    final bg = filled
        ? activeColor!
        : SpotColors.blackBrat.withValues(alpha: scrim);
    // On a filled disc the glyph takes whichever of white or black reads on
    // that fill: white on the violet, black on the lime.
    final onFill = ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
        ? SpotColors.pureWhite
        : SpotColors.blackBrat;
    final fg = onTap == null
        ? SpotColors.textFaint
        : (filled
              ? onFill
              : (emoji == null
                    ? (activeColor ?? SpotColors.pureWhite)
                    : SpotColors.pureWhite));
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticLabel,
      child: SizedBox(
        // A stadium of equal width and height IS a circle, so the labelled
        // and unlabelled forms are one shape growing sideways rather than two
        // shapes swapped. Null width lets the pill hug its text.
        width: label == null ? size : null,
        height: size,
        child: Material(
          color: bg,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 18),
              child: Row(
                mainAxisSize: .min,
                mainAxisAlignment: .center,
                children: [
                  if (label != null) ...[
                    Text(
                      label!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  AnimatedRotation(
                    turns: iconTurns,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: emoji != null
                        ? Text(emoji!, style: const TextStyle(fontSize: 20))
                        : Icon(icon, color: fg),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
