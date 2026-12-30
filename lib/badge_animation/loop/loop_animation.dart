import 'package:badgemagic/badge_animation/animation_abstract.dart';

/// A full-screen animation that repeats after [frameCount] frames.
///
/// The badge firmware has no code for these animations. The app sends all
/// frames as one bitmap and lets the badge play it in its "animation" mode, so
/// a frame must depend on nothing but its number: the preview then shows the
/// frames that are sent.
abstract class LoopAnimation extends BadgeAnimation {
  /// Steps for which the open badge firmware shows each frame in its "animation" mode.
  static const int _stepsPerFrame = 5;
  static const int _slowestStepMicroseconds = 200000;
  static const int _speedLevels = 8;

  /// Name of the animation in the logs.
  String get label;

  /// Number of frames before the animation repeats.
  ///
  /// It must be even for the open badge firmware: the badge stores bitmaps in blocks of 8 columns, and an
  /// odd number of 44 column frames does not fill the last block. The badge
  /// would show the rest of that block as an extra, nearly empty frame.
  int get frameCount;

  /// Lights the pixels of [frame], from 0 to [frameCount] - 1, on the blank
  /// [canvas].
  void drawFrame(int frame, List<List<bool>> canvas);

  /// Time for which the open badge firmware shows a frame at [speedLevel], from 1 to 8.
  static Duration frameDuration(int speedLevel) {
    final int level = speedLevel.clamp(1, _speedLevels) - 1;
    const int stepReduction = _slowestStepMicroseconds ~/ _speedLevels;
    return Duration(
      microseconds:
          _stepsPerFrame * (_slowestStepMicroseconds - level * stepReduction),
    );
  }

  @override
  void processAnimation(
    int badgeHeight,
    int badgeWidth,
    int animationIndex,
    List<List<bool>> processGrid,
    List<List<bool>> canvas,
  ) {
    for (final row in canvas) {
      row.fillRange(0, row.length, false);
    }
    drawFrame(animationIndex % frameCount, canvas);
  }

  static void invert(List<List<bool>> canvas) {
    for (final row in canvas) {
      for (int x = 0; x < row.length; x++) {
        row[x] = !row[x];
      }
    }
  }

  /// Lights a pixel, unless it is outside of the [canvas].
  static void light(List<List<bool>> canvas, int x, int y) {
    if (y >= 0 && y < canvas.length && x >= 0 && x < canvas[y].length) {
      canvas[y][x] = true;
    }
  }
}
