import 'dart:math';

import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// A turning double helix.
class DnaAnimation extends LoopAnimation {
  /// Columns for a full turn of the helix.
  static const int _turnWidth = 22;
  static const int _rungSpacing = 3;

  @override
  String get label => 'DNA';

  @override
  int get frameCount => _turnWidth;

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    final double middle = (canvas.length - 1) / 2;
    for (int x = 0; x < canvas.first.length; x++) {
      final int position = (x + frame) % _turnWidth;
      final double offset = middle * sin(2 * pi * position / _turnWidth);
      final int first = (middle + offset).round();
      final int second = (middle - offset).round();
      LoopAnimation.light(canvas, x, first);
      LoopAnimation.light(canvas, x, second);

      // The strands cross twice per turn, so the rungs repeat every half turn.
      if (position % (_turnWidth ~/ 2) % _rungSpacing == 1) {
        for (int y = min(first, second); y < max(first, second); y++) {
          LoopAnimation.light(canvas, x, y);
        }
      }
    }
  }
}
