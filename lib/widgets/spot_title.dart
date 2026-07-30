import 'package:flutter/material.dart';

import '../theme.dart';

// Titre "debut lime + reste blanc" des maquettes (Join your community,
// I'm older than 13 yo, le prompt du jour...). Extrait a la 3e occurrence
// du pattern, comme prevu dans HANDOFF.
class SpotTitle extends StatelessWidget {
  const SpotTitle({
    super.key,
    required this.lead,
    required this.rest,
    this.style,
  });

  // Partie Brat Lime, espace final inclus si besoin.
  final String lead;
  final String rest;
  // Style de base du titre, displayMedium par defaut.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: style ?? Theme.of(context).textTheme.displayMedium,
        children: [
          TextSpan(
            text: lead,
            style: const TextStyle(color: SpotColors.bratLime),
          ),
          TextSpan(text: rest),
        ],
      ),
    );
  }
}
