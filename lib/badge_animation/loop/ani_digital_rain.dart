import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// Streams of code that run down the badge.
class DigitalRainAnimation extends LoopAnimation {
  static const int _columnSpacing = 2;

  @override
  String get label => 'Digital Rain';

  /// Also the number of rows after which a stream starts again, so that every
  /// stream is back at its start when the animation repeats.
  @override
  int get frameCount => 16;

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    for (int x = 0; x < canvas.first.length; x += _columnSpacing) {
      final int stream = x ~/ _columnSpacing;
      final int speed = stream % 3 == 0 ? 2 : 1;
      final int start = stream * 7 % frameCount;
      final int length = 4 + stream * 5 % 4;
      final int head = (start + frame * speed) % frameCount;

      for (int i = 0; i < length; i++) {
        final int y = (head - i) % frameCount;
        // The characters behind the head flicker.
        final bool isGap = i > 1 && (y * 3 + stream + frame ~/ 2) % 3 == 0;
        if (!isGap) LoopAnimation.light(canvas, x, y);
      }
    }
  }
}
