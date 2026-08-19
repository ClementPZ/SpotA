import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

// Shared header for the screens on black: lime label, logo badge, zigzag.
// The default badge is the Figma "Type=Default" component (lime square,
// black a, green pin). reverse is "Type=Reverse" (lime a, black pin, no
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
  // lime, the remainder in white.
  final String? labelRest;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleLarge;
    // The badge is pinned to the top right corner rather than sitting in a
    // Row with the title, which used to centre it on the title and drop it
    // whenever the title wrapped. Same Stack the capture screens use.
    return Stack(
      children: [
        Column(
          crossAxisAlignment: .start,
          children: [
            Padding(
              // Keeps the title clear of the badge above it.
              padding: const EdgeInsets.only(right: 48),
              child: Text.rich(
                TextSpan(
                  text: label,
                  style: titleStyle,
                  children: labelRest == null
                      ? null
                      : [
                          TextSpan(
                            text: ' $labelRest',
                            style:
                                titleStyle?.copyWith(color: SpotColors.white),
                          ),
                        ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Zigzag(),
          ],
        ),
        Positioned(
          top: 0,
          right: 0,
          child: SvgPicture.asset(
            reverse
                ? 'assets/brand/spot_a_reverse.svg'
                : 'assets/brand/spot_a_default.svg',
            width: 36,
            height: 36,
          ),
        ),
      ],
    );
  }
}
