import 'package:badgemagic/badge_animation/animation_abstract.dart';

class FixedAnimation extends BadgeAnimation {
  @override
  void processAnimation(int badgeHeight, int badgeWidth, int animationIndex,
      List<List<bool>> processGrid, List<List<bool>> canvas) {
    processGrid = withoutPaddingPage(processGrid, badgeWidth);
    final int width = processGrid[0].length;
    // The badge shows each page of a long text for as many steps as it has
    // columns.
    final int pages = width > badgeWidth ? (width / badgeWidth).ceil() : 1;
    final int startCol = pages > 1
        ? animationIndex ~/ badgeWidth % pages * badgeWidth
        : -centeredOffset(processGrid, badgeWidth);

    for (int i = 0; i < badgeHeight; i++) {
      for (int j = 0; j < badgeWidth; j++) {
        final int sourceCol = startCol + j;
        if (sourceCol >= 0 && sourceCol < width) {
          canvas[i][j] = processGrid[i][sourceCol];
        }
      }
    }
  }
}
