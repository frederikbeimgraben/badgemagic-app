import 'dart:math';

import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// Stars that fly past the viewer, out of the middle of the badge.
class StarfieldAnimation extends LoopAnimation {
  static const int _starCount = 26;

  /// Steps of a sequence that spreads the directions and the starting times
  /// evenly, but independently: related steps would line the stars up.
  static const double _directionStep = 0.7548777;
  static const double _startStep = 0.5698403;

  @override
  String get label => 'Starfield';

  @override
  int get frameCount => 16;

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    for (int star = 0; star < _starCount; star++) {
      final double progress = (frame / frameCount + star * _startStep) % 1.0;
      final double angle = 2 * pi * star * _directionStep;
      _drawStar(canvas, angle, progress);
      // Close stars are fast enough to leave a trail.
      if (progress > 0.6) {
        _drawStar(canvas, angle, progress - 0.03);
      }
    }
  }

  void _drawStar(List<List<bool>> canvas, double angle, double progress) {
    final double centerX = (canvas.first.length - 1) / 2;
    final double centerY = (canvas.length - 1) / 2;
    final double distance = 0.05 + progress * progress;
    LoopAnimation.light(
      canvas,
      (centerX + cos(angle) * distance * canvas.first.length * 0.6).round(),
      (centerY + sin(angle) * distance * canvas.length).round(),
    );
  }
}
