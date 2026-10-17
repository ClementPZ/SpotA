import 'package:flutter/material.dart';

import '../theme.dart';

// Splits a marked string into coloured spans. What sits between asterisks
// takes the accent, everything else takes the neutral colour.
//
// This is what carries the "violet opener, white remainder" titles across
// three languages. English puts the accented word last ("Sammy's *spot*"),
// French puts it first ("Le *spot* de Sammy"), and both are one ARB key: the
// translator moves the marker, no code and no second key. Two keys with a
// fixed render order cannot express that, which is the whole reason this
// exists.
//
// A literal asterisk in the text would be read as a marker. None of the copy
// carries one, and the dares from the database never go through here: they
// keep the lead/rest constructor below.
List<TextSpan> spotSpans(
  String marked, {
  required TextStyle? base,
  required TextStyle? accent,
}) {
  final parts = marked.split('*');
  return [
    for (var i = 0; i < parts.length; i++)
      if (parts[i].isNotEmpty)
        // Odd indices are what fell between two asterisks. A full style
        // rather than a colour: Today's crew counter is violet AND bold,
        // and the capture panels change accent with the camera.
        TextSpan(text: parts[i], style: i.isOdd ? accent : base),
  ];
}

// The "violet opener, white remainder" title from the mockups (Join your
// community, I'm older than 13 yo, today's prompt...). Pulled out on the
// third time the pattern showed up.
class SpotTitle extends StatelessWidget {
  // Explicit two-part split. Kept for the one caller that cannot use a
  // marker: Today colours the first word of the dare, and the dare comes
  // from the database, so no translator ever sees it.
  const SpotTitle({
    super.key,
    required this.lead,
    required this.rest,
    this.style,
  }) : marked = null;

  // Translated title, accent between asterisks. This is the one every ARB
  // key uses.
  const SpotTitle.marked(this.marked, {super.key, this.style})
      : lead = null,
        rest = null;

  // The Electric Violet part, trailing space included when needed.
  final String? lead;
  final String? rest;
  final String? marked;
  // Base title style, displayMedium unless overridden.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.displayMedium;
    return Text.rich(
      TextSpan(
        style: base,
        children: marked != null
            ? spotSpans(
                marked!,
                base: base?.copyWith(color: SpotColors.pureWhite),
                accent: base?.copyWith(color: SpotColors.electricViolet),
              )
            : [
                TextSpan(
                  text: lead,
                  style: const TextStyle(color: SpotColors.electricViolet),
                ),
                TextSpan(text: rest),
              ],
      ),
    );
  }
}
