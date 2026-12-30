import 'dart:math';

import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// Flames that flicker along the bottom of the badge.
class FireAnimation extends LoopAnimation {
  static const int _sparkCount = 7;

  @override
  String get label => 'Fire';

  @override
  int get frameCount => 16;

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    final int height = canvas.length;
    final int width = canvas.first.length;
    // Whole numbers of turns per loop keep the last frame next to the first.
    final double turn = 2 * pi * frame / frameCount;

    for (int x = 0; x < width; x++) {
      final double flame = 4.2 +
          2.2 * sin(x * 0.75 + turn) * cos(x * 0.31 - 2 * turn) +
          1.6 * sin(x * 1.45 - 3 * turn) +
          0.9 * sin(x * 2.3 + 5 * turn);
      for (int up = 0; up < flame.round().clamp(1, height); up++) {
        LoopAnimation.light(canvas, x, height - 1 - up);
      }
    }

    for (int spark = 0; spark < _sparkCount; spark++) {
      final int rise = (frame + spark * 5) % frameCount;
      if (rise >= height - 5) continue;
      final int sway = (frame + spark).isEven ? 0 : 1;
      LoopAnimation.light(canvas, 3 + spark * 6 + sway, height - 6 - rise);
    }
  }
}
