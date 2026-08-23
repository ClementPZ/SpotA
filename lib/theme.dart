import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// DESIGN TOKENS for Spot a, from the July 2026 Figma design system.
// One file to touch to retint the whole app.

// An ACCENT's subject. Declare THIS at the call site, never a raw colour.
// It tints what a decoration is about, never how loud a button is: that is
// SpotEmphasis below.
// - spot   -> Electric Violet: anything about the spot itself (prompt
//             banner, rear crosshair, spot inset frame, 1ST SPOT).
// - self   -> Brat Lime: anything about you (selfie crosshair, selfie
//             inset frame, TOP SPOT).
// - system -> Pure White: chrome that belongs to neither.
enum SpotIntent { spot, self, system }

// A CTA's WEIGHT on the page. A button declares only this, because a
// button's colour says what to press, not what the screen is about.
// - primary   -> Brat Lime: the one action the page exists for. At most
//                one per screen.
// - secondary -> Electric Violet: the alternative offered next to it.
// - system    -> Pure White: CTAs outside the product (Back, Retry).
enum SpotEmphasis { primary, secondary, system }

abstract final class SpotColors {
  // Brand palette
  static const Color bratLime = Color(0xFFCAFE00);
  static const Color electricViolet = Color(0xFF9922FF);
  static const Color blackBrat = Color(0xFF000000);
  static const Color pureWhite = Color(0xFFFFFFFF);

  // Legacy aliases, kept for existing call sites.
  static const Color black = blackBrat;
  static const Color white = pureWhite;

  // Surfaces
  // Input field background on black screens
  static const Color surfaceDark = Color(0xFF1A1A1A);
  // Background for outlined and text CTAs (design system)
  static const Color surfaceButton = Color(0xFF2E2E2E);
  // Secondary text on black, equivalent to Colors.white70
  static const Color textMuted = Color(0xB3FFFFFF);
  // Input field hints, equivalent to Colors.white38
  static const Color textFaint = Color(0x61FFFFFF);

  // Colour for a semantic role, the single entry point for the rules above.
  static Color forIntent(SpotIntent intent) => switch (intent) {
        SpotIntent.spot => electricViolet,
        SpotIntent.self => bratLime,
        SpotIntent.system => pureWhite,
      };

  // Colour for a CTA's weight. Second entry point, same shape as forIntent.
  static Color forEmphasis(SpotEmphasis emphasis) => switch (emphasis) {
        SpotEmphasis.primary => bratLime,
        SpotEmphasis.secondary => electricViolet,
        SpotEmphasis.system => pureWhite,
      };
}

// Shapes and sizes, from the Figma component specs.
abstract final class SpotRadius {
  static const double button = 12;
  static const double input = 12;
  static const double image = 4;
}

abstract final class SpotSizes {
  static const double buttonHeight = 46;
  // Square icon buttons with a background, member page rail.
  static const double iconButton = 56;
  static const double screenPadH = 24;
  static const double screenPadV = 16;
  // Spot tiles are portrait, matching what a phone camera actually shoots.
  static const double tileAspect = 3 / 4;
}

// A spot's distinction, drawn as a gradient frame in the spirit of a
// collectible card. It rewards a FACT ABOUT PLAY at community scale, never a
// private preference. That is what the favourite heart is for.
// - firstSpot -> first in the community to spot this prompt.
// - topSpot   -> most upvoted in the community on this prompt.
// A spot can earn both: it then wears both badges but a single frame, with
// topSpot winning, see MemberSpot.distinction.
enum SpotDistinction { none, firstSpot, topSpot }

abstract final class SpotDistinctions {
  static const double borderWidth = 3;

  // One flat brand colour each, replacing the five-stop gradients. At tile
  // size a gradient read as a smudge, and the mockups call for a plain
  // lime border on the top spot.
  // Null means no frame. Single entry point, like SpotColors.forIntent.
  static Color? colorFor(SpotDistinction d) => switch (d) {
        SpotDistinction.none => null,
        SpotDistinction.firstSpot => SpotColors.electricViolet,
        SpotDistinction.topSpot => SpotColors.bratLime,
      };

  static String? labelFor(SpotDistinction d) => switch (d) {
        SpotDistinction.none => null,
        SpotDistinction.firstSpot => '1ST SPOT',
        SpotDistinction.topSpot => 'TOP SPOT',
      };
}

// Shared input decoration: dark background, radius 12, no border.
InputDecoration spotInputDecoration(
  BuildContext context, {
  required String hint,
  String? prefixText,
}) {
  final body = Theme.of(context).textTheme.bodyMedium;
  return InputDecoration(
    hintText: hint,
    hintStyle: body?.copyWith(color: SpotColors.textFaint),
    prefixText: prefixText,
    prefixStyle: body?.copyWith(color: SpotColors.electricViolet),
    filled: true,
    fillColor: SpotColors.surfaceDark,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );
}

ThemeData spotTheme() {
  const scheme = ColorScheme.dark(
    primary: SpotColors.electricViolet,
    onPrimary: SpotColors.black,
    secondary: SpotColors.bratLime,
    onSecondary: SpotColors.black,
    surface: SpotColors.black,
    onSurface: SpotColors.white,
  );

  // Brand type: TikTok Sans throughout.
  final base = GoogleFonts.tikTokSansTextTheme();

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: SpotColors.black,
    // The age gate switch on Register, and any switch added later.
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(SpotColors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? SpotColors.electricViolet
            : null,
      ),
    ),
    textTheme: base.copyWith(
      // Oversized invite code (Your community)
      displayLarge: GoogleFonts.tikTokSans(
        fontSize: 64,
        fontWeight: FontWeight.w800,
        letterSpacing: 6,
        color: SpotColors.electricViolet,
      ),
      // Screen headlines (Join Clement's community, a happy dog...)
      displayMedium: GoogleFonts.tikTokSans(
        fontSize: 56,
        fontWeight: FontWeight.w800,
        height: 1.05,
        letterSpacing: -1.5,
        color: SpotColors.white,
      ),
      // Mid-level title (Register age gate)
      displaySmall: GoogleFonts.tikTokSans(
        fontSize: 40,
        fontWeight: FontWeight.w800,
        height: 1.05,
        letterSpacing: -1.5,
        color: SpotColors.white,
      ),
      // Prompt over the camera overlay
      headlineMedium: GoogleFonts.tikTokSans(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.5,
        color: SpotColors.white,
      ),
      // Section label (Invitation, Spot ...)
      titleLarge: GoogleFonts.tikTokSans(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: SpotColors.electricViolet,
      ),
      // Card title, one step under the section label (the crew card that
      // closes today's section on the feed).
      titleMedium: GoogleFonts.tikTokSans(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: SpotColors.electricViolet,
      ),
      bodyMedium: GoogleFonts.tikTokSans(fontSize: 16, color: SpotColors.white),
      bodySmall:
          GoogleFonts.tikTokSans(fontSize: 13, color: SpotColors.textMuted),
      // CTA text (SpotButton)
      labelLarge:
          GoogleFonts.tikTokSans(fontSize: 20, fontWeight: FontWeight.w800),
    ),
  );
}

// The design system's CTA variants: filled, outlined (dark background with
// a coloured border), and text (dark background, coloured label, e.g. Skip).
enum SpotButtonVariant { filled, outlined, text }

// Full-width CTA, per the Figma component: radius 12, height 46, padding
// 10x40. Callers never pass a colour, it follows from the weight
// (SpotEmphasis), which is what keeps the colour rules coherent.
class SpotButton extends StatelessWidget {
  const SpotButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.emphasis = SpotEmphasis.primary,
    this.variant = SpotButtonVariant.filled,
  });

  final String label;
  final VoidCallback? onPressed;
  final SpotEmphasis emphasis;
  final SpotButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final color = SpotColors.forEmphasis(emphasis);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(SpotRadius.button),
    );
    // NO vertical padding, and that is the whole bug fix. The button is a
    // fixed 46 tall; 10 top and bottom left a 26 point box for a 20 point
    // w800 line whose real height is nearer 28, so every label was laid out
    // in a box too short for it and lost its descenders off the bottom.
    // Centring is the SizedBox's job, the padding only ever has to keep text
    // off the left and right edges.
    const padding = EdgeInsets.symmetric(horizontal: 40);
    final textStyle = Theme.of(context).textTheme.labelLarge;

    // One line, shrunk only if it truly does not fit. Two labels could wrap
    // before this, the Spanish share CTA and the French retake, and a wrapped
    // line in a 46 point button is clipped rather than shown. scaleDown never
    // enlarges, so every button that already fitted is untouched.
    final Widget child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
      ),
    );

    final Widget button = switch (variant) {
      SpotButtonVariant.filled => FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: SpotColors.blackBrat,
            // The design system's disabled state: the colour melted toward
            // the dark surface (violet to dark violet, lime to olive, white
            // to grey).
            disabledBackgroundColor:
                Color.lerp(color, SpotColors.surfaceButton, 0.55),
            disabledForegroundColor: SpotColors.blackBrat,
            shape: shape,
            padding: padding,
            textStyle: textStyle,
          ),
          onPressed: onPressed,
          child: child,
        ),
      SpotButtonVariant.outlined => OutlinedButton(
          style: OutlinedButton.styleFrom(
            backgroundColor: SpotColors.surfaceButton,
            foregroundColor: color,
            side: BorderSide(color: color, width: 1.5),
            shape: shape,
            padding: padding,
            textStyle: textStyle,
          ),
          onPressed: onPressed,
          child: child,
        ),
      SpotButtonVariant.text => TextButton(
          style: TextButton.styleFrom(
            backgroundColor: SpotColors.surfaceButton,
            foregroundColor: color,
            shape: shape,
            padding: padding,
            textStyle: textStyle,
          ),
          onPressed: onPressed,
          child: child,
        ),
    };
    return SizedBox(
      width: double.infinity,
      height: SpotSizes.buttonHeight,
      child: button,
    );
  }
}

// The signature zigzag rule that sits under titles. It traces the EXACT
// path of the brand asset (assets/brand/zigzag.svg, viewBox 315x15, stroke
// 4): deliberately uneven peaks, normalised so it stretches to any width and
// takes any tint.
class Zigzag extends StatelessWidget {
  const Zigzag({
    super.key,
    this.color = SpotColors.electricViolet,
    this.height = 15,
  });

  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _ZigzagPainter(color: color)),
    );
  }
}

class _ZigzagPainter extends CustomPainter {
  const _ZigzagPainter({required this.color});

  final Color color;

  // Path points from zigzag.svg, normalised as x/315 and y/15.
  static const List<Offset> _points = [
    Offset(0.0022, 0.8124),
    Offset(0.0898, 0.1458),
    Offset(0.1720, 0.8124),
    Offset(0.2508, 0.1458),
    Offset(0.3211, 0.8124),
    Offset(0.4189, 0.1458),
    Offset(0.4765, 0.8124),
    Offset(0.5680, 0.1458),
    Offset(0.6240, 0.8124),
    Offset(0.7186, 0.1458),
    Offset(0.7795, 0.8124),
    Offset(0.8615, 0.1458),
    Offset(0.9298, 0.8124),
    Offset(0.9958, 0.1458),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      // Stroke 4 against a height of 15 in the SVG, kept proportional here.
      ..strokeWidth = size.height * 4 / 15
      ..strokeJoin = StrokeJoin.miter;

    final path = Path()
      ..moveTo(_points.first.dx * size.width, _points.first.dy * size.height);
    for (final p in _points.skip(1)) {
      path.lineTo(p.dx * size.width, p.dy * size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ZigzagPainter oldDelegate) => color != oldDelegate.color;
}
