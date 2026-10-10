import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

// The SLAY stamps of a spot, one per player who made the hidden sweep. Each
// new one lands on the one before and covers all but a crescent of it, about
// a sixth, so the pile reads as a stack. The offsets turn round a small
// circle, so the pile never drifts far however tall it grows. Big on the spot
// page, small on the crew page card.
class SlayPile extends StatelessWidget {
  const SlayPile({super.key, required this.count, this.size = 124});

  final int count;
  final double size;

  // Radius of the circle the stamps' centres turn on: two neighbours are about
  // two radii of it apart, a sixth of a stamp left showing.
  double get _drift => size * 0.073;

  // The height the pile takes, for what has to be laid out round it.
  static double height(int count, {double size = 124}) =>
      size + 2 * size * 0.073;

  @override
  Widget build(BuildContext context) {
    final box = size + 2 * _drift;
    return SizedBox(
      width: box,
      height: box,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: _drift + math.cos(i * 2.4) * _drift,
              top: _drift + math.sin(i * 2.4) * _drift,
              child: SpotSticker(
                label: '💅🏼\nSLAY',
                color: SpotColors.electricViolet,
                // Each one tilted a little differently, oldest first.
                angle: -0.19 + ((i % 3) - 1) * 0.1,
                circle: true,
                size: size,
                fontSize: size * 0.21,
              ),
            ),
        ],
      ),
    );
  }
}
