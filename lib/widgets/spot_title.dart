import 'package:flutter/material.dart';

import '../theme.dart';

// The "violet opener, white remainder" title from the mockups (Join your
// community, I'm older than 13 yo, today's prompt...). Pulled out on the
// third time the pattern showed up.
class SpotTitle extends StatelessWidget {
  const SpotTitle({
    super.key,
    required this.lead,
    required this.rest,
    this.style,
  });

  // The Electric Violet part, trailing space included when needed.
  final String lead;
  final String rest;
  // Base title style, displayMedium unless overridden.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: style ?? Theme.of(context).textTheme.displayMedium,
        children: [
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
