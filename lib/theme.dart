import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// DESIGN TOKENS Spot a (source: design system Figma, juillet 2026).
// Un seul endroit a toucher pour reteinter l'app.

// Role semantique d'un element, c'est LUI qu'on declare a l'usage, pas une
// couleur en dur. Regles du design system:
// - spot   -> Brat Lime: tout ce qui touche au spot et au parcours
//             d'inscription via invitation (Join crew, Spot it, Retake spot,
//             Share with community).
// - self   -> Billie's Green: tout ce qui touche a soi, aux selfies, a la
//             creation de crew et a l'invitation d'un ami (Add selfy,
//             Create crew, Invite a friend, Share invite).
// - system -> Pure White: CTA systeme, hors produit (Restart demo).
enum SpotIntent { spot, self, system }

abstract final class SpotColors {
  // Palette de marque
  static const Color billiesGreen = Color(0xFF00F500);
  static const Color bratLime = Color(0xFFCAFE00);
  static const Color blackBrat = Color(0xFF000000);
  static const Color pureWhite = Color(0xFFFFFFFF);

  // Alias historiques, conserves pour les appels existants.
  static const Color black = blackBrat;
  static const Color white = pureWhite;

  // Surfaces
  // Fond des champs de saisie sur ecrans noirs
  static const Color surfaceDark = Color(0xFF1A1A1A);
  // Fond des CTA contour / texte (design system)
  static const Color surfaceButton = Color(0xFF2E2E2E);
  // Texte secondaire sur fond noir (equivalent Colors.white70)
  static const Color textMuted = Color(0xB3FFFFFF);
  // Hints des champs de saisie (equivalent Colors.white38)
  static const Color textFaint = Color(0x61FFFFFF);

  // Couleur d'un role semantique: le point d'entree unique des regles ci-dessus.
  static Color forIntent(SpotIntent intent) => switch (intent) {
        SpotIntent.spot => bratLime,
        SpotIntent.self => billiesGreen,
        SpotIntent.system => pureWhite,
      };
}

// Formes et tailles (specs composant Figma).
abstract final class SpotRadius {
  static const double button = 12;
  static const double input = 12;
  static const double image = 4;
}

abstract final class SpotSizes {
  static const double buttonHeight = 46;
  static const double screenPadH = 24;
  static const double screenPadV = 16;
}

// Distinction d'un spot, rendue par un cadre degrade facon carte a
// collectionner. Elle recompense un FAIT DE JEU a l'echelle de la communaute,
// jamais une preference perso (ca, c'est le coeur du favori).
// - firstSpot -> premier de la communaute a avoir spotte ce prompt.
// - topSpot   -> le plus upvote de la communaute sur ce prompt.
// Un spot peut cumuler les deux: il porte alors les deux badges, mais un seul
// cadre (topSpot l'emporte, cf. MemberSpot.distinction).
enum SpotDistinction { none, firstSpot, topSpot }

abstract final class SpotDistinctions {
  static const double borderWidth = 3;

  // Degrades tires de la seule palette de marque. firstSpot tire vers le vert
  // (vitesse), topSpot vers le blanc (le trophee), pour rester distinguables
  // d'un coup d'oeil dans la grille.
  static const List<Color> _firstSpot = [
    SpotColors.bratLime,
    SpotColors.billiesGreen,
    SpotColors.pureWhite,
    SpotColors.billiesGreen,
    SpotColors.bratLime,
  ];

  static const List<Color> _topSpot = [
    SpotColors.pureWhite,
    SpotColors.bratLime,
    SpotColors.pureWhite,
    SpotColors.bratLime,
    SpotColors.pureWhite,
  ];

  // Null = pas de cadre. Point d'entree unique, comme SpotColors.forIntent.
  static List<Color>? colorsFor(SpotDistinction d) => switch (d) {
        SpotDistinction.none => null,
        SpotDistinction.firstSpot => _firstSpot,
        SpotDistinction.topSpot => _topSpot,
      };

  static String? labelFor(SpotDistinction d) => switch (d) {
        SpotDistinction.none => null,
        SpotDistinction.firstSpot => '1ST SPOT',
        SpotDistinction.topSpot => 'TOP SPOT',
      };
}

// Decoration commune des champs de saisie (fond sombre, radius 12, sans bord).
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
    prefixStyle: body?.copyWith(color: SpotColors.bratLime),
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
    primary: SpotColors.bratLime,
    onPrimary: SpotColors.black,
    secondary: SpotColors.billiesGreen,
    onSecondary: SpotColors.black,
    surface: SpotColors.black,
    onSurface: SpotColors.white,
  );

  // Typo brand: TikTok Sans partout.
  final base = GoogleFonts.tikTokSansTextTheme();

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: SpotColors.black,
    // Le switch de l'age gate (Register) et tout futur switch.
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(SpotColors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? SpotColors.billiesGreen
            : null,
      ),
    ),
    textTheme: base.copyWith(
      // Code d'invitation geant (Your community)
      displayLarge: GoogleFonts.tikTokSans(
        fontSize: 64,
        fontWeight: FontWeight.w800,
        letterSpacing: 6,
        color: SpotColors.bratLime,
      ),
      // Gros titres des ecrans (Join Clement's community, a happy dog...)
      displayMedium: GoogleFonts.tikTokSans(
        fontSize: 56,
        fontWeight: FontWeight.w800,
        height: 1.05,
        letterSpacing: -1.5,
        color: SpotColors.white,
      ),
      // Titre intermediaire (age gate Register)
      displaySmall: GoogleFonts.tikTokSans(
        fontSize: 40,
        fontWeight: FontWeight.w800,
        height: 1.05,
        letterSpacing: -1.5,
        color: SpotColors.white,
      ),
      // Prompt sur overlay camera
      headlineMedium: GoogleFonts.tikTokSans(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.5,
        color: SpotColors.white,
      ),
      // Label de section (Invitation, Spot ...)
      titleLarge: GoogleFonts.tikTokSans(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: SpotColors.bratLime,
      ),
      bodyMedium: GoogleFonts.tikTokSans(fontSize: 16, color: SpotColors.white),
      bodySmall:
          GoogleFonts.tikTokSans(fontSize: 13, color: SpotColors.textMuted),
      // Texte des CTA (SpotButton)
      labelLarge:
          GoogleFonts.tikTokSans(fontSize: 20, fontWeight: FontWeight.w800),
    ),
  );
}

// Variantes de CTA du design system: rempli, contour (fond sombre + bord
// colore), texte (fond sombre, texte colore, ex Skip).
enum SpotButtonVariant { filled, outlined, text }

// CTA plein largeur (specs composant Figma: radius 12, hauteur 46,
// padding 10x40). La couleur n'est jamais passee par l'appelant: elle decoule
// du role (SpotIntent), pour garder la coherence des regles couleur.
class SpotButton extends StatelessWidget {
  const SpotButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.intent = SpotIntent.spot,
    this.variant = SpotButtonVariant.filled,
  });

  final String label;
  final VoidCallback? onPressed;
  final SpotIntent intent;
  final SpotButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final color = SpotColors.forIntent(intent);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(SpotRadius.button),
    );
    const padding = EdgeInsets.symmetric(horizontal: 40, vertical: 10);
    final textStyle = Theme.of(context).textTheme.labelLarge;

    final Widget button = switch (variant) {
      SpotButtonVariant.filled => FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: SpotColors.blackBrat,
            // Etat desactive du design system: la couleur fondue vers la
            // surface sombre (lime -> olive, vert -> vert sombre, blanc -> gris).
            disabledBackgroundColor:
                Color.lerp(color, SpotColors.surfaceButton, 0.55),
            disabledForegroundColor: SpotColors.blackBrat,
            shape: shape,
            padding: padding,
            textStyle: textStyle,
          ),
          onPressed: onPressed,
          child: Text(label),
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
          child: Text(label),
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
          child: Text(label),
        ),
    };
    return SizedBox(
      width: double.infinity,
      height: SpotSizes.buttonHeight,
      child: button,
    );
  }
}

// Trait zigzag signature, sous les titres. Trace le motif EXACT de l'asset
// de marque (assets/brand/zigzag.svg, viewBox 315x15, trait 4): sommets
// irreguliers, normalises pour s'etirer sur n'importe quelle largeur et se
// teinter.
class Zigzag extends StatelessWidget {
  const Zigzag({
    super.key,
    this.color = SpotColors.bratLime,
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

  // Points du path de zigzag.svg, normalises (x/315, y/15).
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
      // Trait 4 pour 15 de haut dans le SVG, proportionnel ici.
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
