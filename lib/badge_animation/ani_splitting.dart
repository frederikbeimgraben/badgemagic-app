import 'package:badgemagic/badge_animation/animation_abstract.dart';

/// Shows a text page by page in the "animation" mode of the badge, so each
/// index is a whole frame and not a step.
class SplittingAnimation extends BadgeAnimation {
  @override
  void processAnimation(int badgeHeight, int badgeWidth, int animationIndex,
      List<List<bool>> processGrid, List<List<bool>> canvas) {
    final int height = processGrid.length;
    final int width = processGrid[0].length;
    final int frameStride =
        (width > badgeWidth && width % 48 == 0) ? 48 : badgeWidth;
    final int framesCount = width == 0 ? 1 : (width / frameStride).ceil();
    final int startCol = animationIndex % framesCount * frameStride;

    for (int i = 0; i < badgeHeight; i++) {
      for (int j = 0; j < badgeWidth; j++) {
        canvas[i][j] =
            i < height && startCol + j < width && processGrid[i][startCol + j];
      }
    }
  }
}
