import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

// Header commun des ecrans sur fond noir: label lime + badge logo + zigzag.
// Badge par defaut = composant Figma "Type=Default" (carre lime, a noir,
// pin vert). reverse = "Type=Reverse" (a lime, pin noir, sans carre),
// utilise par les ecrans de jeu (Today, feed) comme sur les maquettes.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.label,
    this.labelRest,
    this.reverse = false,
  });

  final String label;
  // Suite du label, en blanc (maquettes "Join the crew": Join lime, reste blanc).
  final String? labelRest;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleLarge;
    return Column(
      crossAxisAlignment: .start,
      children: [
        Row(
          children: [
            Text.rich(
              TextSpan(
                text: label,
                style: titleStyle,
                children: labelRest == null
                    ? null
                    : [
                        TextSpan(
                          text: ' $labelRest',
                          style: titleStyle?.copyWith(color: SpotColors.white),
                        ),
                      ],
              ),
            ),
            const Spacer(),
            SvgPicture.asset(
              reverse
                  ? 'assets/brand/spot_a_reverse.svg'
                  : 'assets/brand/spot_a_default.svg',
              width: 32,
              height: 32,
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Zigzag(),
      ],
    );
  }
}
