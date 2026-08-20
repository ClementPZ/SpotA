import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

// Shared header for the screens on black: violet label, logo badge, zigzag.
// The default badge is the Figma "Type=Default" component (violet square,
// black a, lime pin). reverse is "Type=Reverse" (violet a, black pin, no
// square), which the gameplay screens (Today, feed) use per the mockups.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.label,
    this.labelRest,
    this.reverse = false,
  });

  final String label;
  // Rest of the label, in white. Per the "Join the crew" mockups: Join in
  // violet, the remainder in white.
  final String? labelRest;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleLarge;
    // The badge sits on its OWN line above the title, right aligned, as in the
    // mockups. It used to be Positioned inside a Stack wrapping the title,
    // which pinned it to the top right of the TITLE and not of the screen, so
    // it read as part of the same block and rode up and down with the title.
    // On its own line the title also runs the full width, no reserved margin.
    return Column(
      crossAxisAlignment: .start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: SvgPicture.asset(
            reverse
                ? 'assets/brand/spot_a_reverse.svg'
                : 'assets/brand/spot_a_default.svg',
            width: 36,
            height: 36,
          ),
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 12),
        const Zigzag(),
      ],
    );
  }
}
