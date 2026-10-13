import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// DESIGN TOKENS for Spot a, from the Mix 3 design kit (October 2026), on top
// of the July 2026 Figma design system.
// One file to touch to retint the whole app.

// An ACCENT's subject. Declare THIS at the call site, never a raw colour.
// It tints what a decoration is about, never how loud a button is: that is
// SpotEmphasis below.
// - spot   -> Electric Violet: anything about the spot itself (prompt
//             banner, rear crosshair, spot inset frame).
// - self   -> Brat Lime: anything about you (selfie crosshair, selfie
//             inset frame).
// - system -> Pure White: chrome that belongs to neither.
enum SpotIntent { spot, self, system }

// A CTA's WEIGHT on the page. A button declares only this, because a
// button's colour says what to press, not what the screen is about.
// - primary   -> Brat Lime: the one action the page exists for. At most
//                one per screen.
// - secondary -> white outline: the alternative offered next to it.
// - tertiary  -> Electric Violet, quiet: the side offer under the secondary
//                (the free spot).
// - system    -> Pure White: CTAs outside the product (Back, Retry).
enum SpotEmphasis { primary, secondary, tertiary, system }

abstract final class SpotColors {
  // Brand palette
  static const Color bratLime = Color(0xFFCAFE00);
  static const Color electricViolet = Color(0xFF9922FF);
  static const Color blackBrat = Color(0xFF000000);
  static const Color pureWhite = Color(0xFFFFFFFF);
  // Mix 3 additions. Violet soft is for hairlines and padlocks, pink for the
  // date and TOP SPOT, sticker black for sticker borders and the text on lime
  // and pink.
  static const Color violetSoft = Color(0xFF8B5CF6);
  static const Color pink = Color(0xFFFF3EA5);
  static const Color stickerBlack = Color(0xFF0A0A0A);
  // 1ST SPOT, 10 Oct. Light enough for the sticker black text on it, about 6:1.
  static const Color bratBlue = Color(0xFF3D8BFF);
  // FREE SPOT stamp, 11 Oct. Sticker black text on it, well over 10:1.
  static const Color bratYellow = Color(0xFFFFD60A);

  // Legacy aliases, kept for existing call sites. `black` stays pure black:
  // the camera stages and the photo scrims sit on it.
  static const Color black = blackBrat;
  static const Color white = pureWhite;

  // Grounds. The violet-tinted black replaces pure black behind screens.
  static const Color background = Color(0xFF121014);
  // Calm cards and input fields.
  static const Color surfaceDark = Color(0xFF1A1720);
  // Background for disabled CTAs (they melt toward it).
  static const Color surfaceButton = Color(0xFF2E2E2E);

  // The three text greys of the kit, each at 4.5:1 or better on `background`.
  static const Color textPrimary = Color(0xFFF3EFE6);
  static const Color textSecondary = Color(0xFFA9A2B8);
  // Capital labels, 11 px.
  static const Color textLabel = Color(0xFF8E8E98);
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
        SpotEmphasis.secondary => pureWhite,
        SpotEmphasis.tertiary => electricViolet,
        SpotEmphasis.system => pureWhite,
      };
}

// Shapes and sizes, from the Figma component specs.
abstract final class SpotRadius {
  // Panels and cards that borrowed the old button radius. SpotButton itself
  // uses `cta` and `ctaQuiet` below.
  static const double button = 12;
  static const double input = 12;
  static const double image = 4;
  static const double cta = 26;
  static const double ctaQuiet = 22;
  static const double sticker = 8;
  static const double card = 20;
}

abstract final class SpotSizes {
  static const double buttonHeight = 56;
  static const double buttonHeightQuiet = 44;
  // Sticker and primary CTA border, black.
  static const double stickerBorder = 3;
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
// - firstSpot -> first in the community to spot this prompt, a lime label.
// - topSpot   -> most reacted to on this prompt, a round pink sticker.
// A spot can earn both: it then wears both badges but a single frame, with
// topSpot winning, see MemberSpot.distinction.
enum SpotDistinction { none, firstSpot, topSpot }

abstract final class SpotDistinctions {
  static const double borderWidth = 3;

  // One flat brand colour each, replacing the five-stop gradients. At tile
  // size a gradient read as a smudge. Mix 3: blue for 1ST SPOT, lime until 10 Oct, pink for
  // TOP SPOT. The text on both is sticker black, white on pink measured
  // about 3.3:1, black on pink about 6:1.
  // Null means no frame. Single entry point, like SpotColors.forIntent.
  static Color? colorFor(SpotDistinction d) => switch (d) {
        SpotDistinction.none => null,
        SpotDistinction.firstSpot => SpotColors.bratBlue,
        SpotDistinction.topSpot => SpotColors.pink,
      };

  static String? labelFor(SpotDistinction d) => switch (d) {
        SpotDistinction.none => null,
        SpotDistinction.firstSpot => '1ST SPOT',
        SpotDistinction.topSpot => 'TOP SPOT',
      };
}

// Shared input decoration: surface background, radius 16, violet hairline.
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
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    // Mix 3: a soft violet hairline, a little firmer once the field is in
    // use.
    border: _fieldBorder(0.5),
    enabledBorder: _fieldBorder(0.5),
    focusedBorder: _fieldBorder(1),
  );
}

OutlineInputBorder _fieldBorder(double alpha) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: SpotColors.violetSoft.withValues(alpha: alpha),
      ),
    );

ThemeData spotTheme() {
  const scheme = ColorScheme.dark(
    primary: SpotColors.electricViolet,
    onPrimary: SpotColors.black,
    secondary: SpotColors.bratLime,
    onSecondary: SpotColors.black,
    surface: SpotColors.background,
    onSurface: SpotColors.white,
  );

  // Brand type, three families: Anton for the capital titles (it ships one
  // weight only, so no w800 here, a bold would be synthesised), Space Grotesk
  // for text and buttons, Work Sans for the small capital labels.
  final base = GoogleFonts.spaceGroteskTextTheme();

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: SpotColors.background,
    // A dialog title took the dark ink of a headline and vanished on the
    // dark card. Anton, white, like every other title.
    dialogTheme: DialogThemeData(
      titleTextStyle: GoogleFonts.anton(
        fontSize: 24,
        color: SpotColors.white,
      ),
    ),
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
      displayLarge: GoogleFonts.anton(
        fontSize: 64,
        letterSpacing: 6,
        color: SpotColors.electricViolet,
      ),
      // Screen headlines (Join Clement's community, a happy dog...). The
      // capitals are not forced here, a font cannot do it: each screen's
      // title will uppercase its own text when its brick lands.
      displayMedium: GoogleFonts.anton(
        fontSize: 56,
        height: 1.05,
        color: SpotColors.white,
      ),
      // Mid-level title (Register age gate)
      displaySmall: GoogleFonts.anton(
        fontSize: 40,
        height: 1.05,
        color: SpotColors.white,
      ),
      // Prompt over the camera overlay
      headlineMedium: GoogleFonts.anton(
        fontSize: 34,
        height: 1.15,
        color: SpotColors.white,
      ),
      // Section label (Invitation, Spot ...)
      titleLarge: GoogleFonts.anton(
        fontSize: 28,
        color: SpotColors.electricViolet,
      ),
      // Card title, one step under the section label (the crew card that
      // closes today's section on the feed).
      titleMedium: GoogleFonts.anton(
        fontSize: 20,
        color: SpotColors.electricViolet,
      ),
      bodyMedium: GoogleFonts.spaceGrotesk(
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: SpotColors.textPrimary,
      ),
      bodySmall: GoogleFonts.spaceGrotesk(
        fontSize: 13,
        color: SpotColors.textSecondary,
      ),
      // CTA text (SpotButton)
      labelLarge: GoogleFonts.spaceGrotesk(
        fontSize: 16,
        fontWeight: FontWeight.w800,
      ),
      // Small capital labels and counters ("4 of 7 have spotted").
      labelSmall: GoogleFonts.workSans(
        fontSize: 11,
        letterSpacing: 1.54,
        fontWeight: FontWeight.w500,
        color: SpotColors.textLabel,
      ),
    ),
  );
}

// The design system's CTA variants. Mix 3 reads them as three weights:
// filled is the sticker CTA (lime, thick black border) or, at secondary
// emphasis, a white outline; outlined is always a white outline (lime at
// primary); text is the quiet hairline CTA for what is not the page's
// business (Skip, Back, Retry).
enum SpotButtonVariant { filled, outlined, text }

// Full-width CTA, per the Mix 3 kit: radius 26, height 56, black 3 border on
// the primary. Callers never pass a colour, it follows from the weight
// (SpotEmphasis), which is what keeps the colour rules coherent. Primary and
// secondary labels are uppercased here, the one place that does it.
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
    final quiet = variant == SpotButtonVariant.text;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(
        quiet ? SpotRadius.ctaQuiet : SpotRadius.cta,
      ),
    );
    // NO vertical padding, and that is the whole bug fix. The button is a
    // fixed height; padding on top of a 16 point w800 line only ever cut its
    // descenders off. Centring is the SizedBox's job, the padding only has
    // to keep text off the left and right edges.
    const padding = EdgeInsets.symmetric(horizontal: 40);
    final textStyle = quiet
        ? Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.labelLarge;

    // One line, shrunk only if it truly does not fit. Two labels could wrap
    // before this, the Spanish share CTA and the French retake, and a wrapped
    // line in a fixed height button is clipped rather than shown. scaleDown
    // never enlarges, so every button that already fitted is untouched.
    final Widget child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        quiet ? label : label.toUpperCase(),
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
      ),
    );

    const stickerBorder = BorderSide(
      color: SpotColors.stickerBlack,
      width: SpotSizes.stickerBorder,
    );

    final Widget button;
    if (variant == SpotButtonVariant.filled &&
        emphasis != SpotEmphasis.secondary) {
      // Primary (lime) and system (white): a filled sticker.
      button = FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: SpotColors.stickerBlack,
          // The disabled state: the colour melted toward the dark surface.
          disabledBackgroundColor:
              Color.lerp(color, SpotColors.surfaceButton, 0.55),
          disabledForegroundColor: SpotColors.stickerBlack,
          side: stickerBorder,
          shape: shape,
          padding: padding,
          textStyle: textStyle,
        ),
        onPressed: onPressed,
        child: child,
      );
    } else if (quiet) {
      button = TextButton(
        style: TextButton.styleFrom(
          foregroundColor: emphasis == SpotEmphasis.tertiary
              ? SpotColors.electricViolet
              : SpotColors.textPrimary,
          disabledForegroundColor: SpotColors.textLabel,
          side: BorderSide(
            color: emphasis == SpotEmphasis.tertiary
                ? SpotColors.electricViolet.withValues(alpha: 0.5)
                : SpotColors.pureWhite.withValues(alpha: 0.3),
          ),
          shape: shape,
          padding: padding,
          textStyle: textStyle,
        ),
        onPressed: onPressed,
        child: child,
      );
    } else {
      // Secondary, or any outlined CTA: a white outline, lime at primary.
      final outline = emphasis == SpotEmphasis.primary
          ? SpotColors.bratLime
          : SpotColors.pureWhite;
      button = OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: outline,
          disabledForegroundColor: SpotColors.textLabel,
          shape: shape,
          padding: padding,
          textStyle: textStyle,
        ).copyWith(
          // A disabled outline melts to a third of its colour, so it never
          // reads as a live button next to a real one.
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? outline.withValues(alpha: 0.3)
                  : outline,
              width: SpotSizes.stickerBorder,
            ),
          ),
        ),
        onPressed: onPressed,
        child: child,
      );
    }
    return SizedBox(
      width: double.infinity,
      height: quiet ? SpotSizes.buttonHeightQuiet : SpotSizes.buttonHeight,
      child: button,
    );
  }
}

// A sticker: a flat, tilted tag with a thick black border, for what the
// player DOES or earns (badges, the TOP SPOT pastille). Anton 12, sticker
// black text. `circle` makes it a round pastille of `size`.
class SpotSticker extends StatelessWidget {
  const SpotSticker({
    super.key,
    required this.label,
    this.color = SpotColors.bratLime,
    this.angle = 0.157, // 9 degrees, clockwise
    this.circle = false,
    this.size = 64,
    this.fontSize = 12,
  });

  final String label;
  final Color color;
  final double angle;
  final bool circle;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.anton(
      fontSize: fontSize,
      height: 1.1,
      color: SpotColors.stickerBlack,
    );
    const border = Border.fromBorderSide(BorderSide(
      color: SpotColors.stickerBlack,
      width: SpotSizes.stickerBorder,
    ));
    final text = Text(label, style: style, textAlign: TextAlign.center);
    return Transform.rotate(
      angle: angle,
      child: circle
          ? Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: border,
              ),
              child: text,
            )
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(SpotRadius.sticker),
                border: border,
              ),
              child: text,
            ),
    );
  }
}

// The mission card: violet, black 3 border, tilted -2.5 degrees behind the
// text, the first word highlighted lime. The text stays straight. Anton,
// uppercased here since the dare is stored in sentence case.
//
// It is also the title of the screens outside the game, the rules, the
// profile, the way in. Those pass `marked`, and the lime highlight then
// covers what sits between asterisks in the translated string, so a
// translator moves the highlight rather than being stuck with the first
// word. A dare never passes it: it comes from the database and an asterisk
// in it would be read as a marker.
class MissionCard extends StatelessWidget {
  const MissionCard({
    super.key,
    required this.text,
    this.fontSize = 30,
    this.marked = false,
  });

  final String text;
  final double fontSize;
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final upper = text.toUpperCase();
    final parts = upper.split('*');
    final String first;
    final String rest;
    if (marked && parts.length >= 3 && parts[0].trim().isEmpty) {
      // "*How it* works", or "*Type *your code" with the space inside the
      // markers: the highlight never keeps a trailing space, the rest
      // always opens on one.
      first = parts[1].trim();
      final tail = parts.sublist(2).join().trimLeft();
      rest = tail.isEmpty ? '' : ' $tail';
    } else {
      final plain = upper.replaceAll('*', '');
      final cut = plain.indexOf(' ');
      first = cut < 0 ? plain : plain.substring(0, cut);
      rest = cut < 0 ? '' : plain.substring(cut);
    }
    final style = GoogleFonts.anton(
      fontSize: fontSize,
      height: 1.02,
      color: SpotColors.white,
    );
    return Padding(
      // Room for the tilted card to poke out of the text box.
      padding: const EdgeInsets.fromLTRB(10, 14, 0, 18),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -10,
            left: -10,
            right: 10,
            bottom: -6,
            child: Transform.rotate(
              angle: -0.0436, // -2.5 degrees
              child: Container(
                decoration: BoxDecoration(
                  color: SpotColors.electricViolet,
                  borderRadius: BorderRadius.circular(SpotRadius.card),
                  border: const Border.fromBorderSide(BorderSide(
                    color: SpotColors.stickerBlack,
                    width: SpotSizes.stickerBorder,
                  )),
                ),
              ),
            ),
          ),
          Padding(
            // Right margin wider than the left: the tilted card is inset 10
            // on that side, so a full width line would touch its edge.
            padding: const EdgeInsets.fromLTRB(4, 20, 18, 6),
            child: Text.rich(
              TextSpan(
                style: style,
                children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: SpotColors.bratLime,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        first,
                        style: style.copyWith(color: SpotColors.stickerBlack),
                      ),
                    ),
                  ),
                  TextSpan(text: rest),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// The round 44 button of the screens on the dark ground, close and back: a
// white hairline and nothing behind it.
class SpotRoundButton extends StatelessWidget {
  const SpotRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  // Never optional: the button carries no text of its own.
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Material(
          color: Colors.transparent,
          shape: CircleBorder(
            side: BorderSide(
              color: SpotColors.pureWhite.withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Icon(icon, size: 20, color: SpotColors.pureWhite),
          ),
        ),
      ),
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
