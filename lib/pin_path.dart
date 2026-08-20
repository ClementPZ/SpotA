import 'dart:ui';

// The pin of the brand mark, as a Path.
//
// Lifted from assets/brand/spot_a_icon.svg, which draws the pin as one
// <path> holding two subpaths: a small counter inside the head, then the
// droplet outline. Only the droplet is here. The counter is a HOLE, and a
// hole blown up to cover a phone screen shows the page through it, which is
// the opposite of a reveal. The counter stays the asset's business, drawn
// underneath at its resting size.
abstract final class PinPath {
  // Every coordinate is a fraction of the icon's box, so the path lands on
  // the asset exactly, whatever size the icon is drawn at.
  //
  // The head is a true circle in the asset: the outline reaches x 113.526
  // and x 154.755 at y 164.248, in the icon's 280 unit box. That circle is
  // what the reveal scales around, and what decides how far it has to open
  // to swallow a screen.
  static const double headCentreX = 0.479073;
  static const double headCentreY = 0.586600;
  static const double headRadius = 0.073623;

  // The droplet outline, drawn for an icon of the given side. Starts at the
  // tip and runs up around the head, as in the asset.
  static Path outline(double s) => Path()
    ..moveTo(0.479075 * s, 0.697168 * s)
    ..cubicTo(0.454379 * s, 0.675771 * s, 0.435936 * s, 0.655900 * s,
        0.423743 * s, 0.637550 * s)
    ..cubicTo(0.411546 * s, 0.619200 * s, 0.405450 * s, 0.602218 * s,
        0.405450 * s, 0.586600 * s)
    ..cubicTo(0.405450 * s, 0.563175 * s, 0.412854 * s, 0.544514 * s,
        0.427654 * s, 0.530614 * s)
    ..cubicTo(0.442454 * s, 0.516714 * s, 0.459593 * s, 0.509764 * s,
        0.479075 * s, 0.509764 * s)
    ..cubicTo(0.498554 * s, 0.509764 * s, 0.515693 * s, 0.516714 * s,
        0.530493 * s, 0.530614 * s)
    ..cubicTo(0.545296 * s, 0.544514 * s, 0.552696 * s, 0.563175 * s,
        0.552696 * s, 0.586600 * s)
    ..cubicTo(0.552696 * s, 0.602218 * s, 0.546600 * s, 0.619200 * s,
        0.534407 * s, 0.637550 * s)
    ..cubicTo(0.522211 * s, 0.655900 * s, 0.503768 * s, 0.675771 * s,
        0.479075 * s, 0.697168 * s)
    ..close();
}
