import 'package:badgemagic/badge_animation/animation_abstract.dart';

/// Two lines move from the center to the edges and reveal each page, and at
/// the end clear the last one.
class PictureAnimation extends BadgeAnimation {
  @override
  void processAnimation(int badgeHeight, int badgeWidth, int animationIndex,
      List<List<bool>> processGrid, List<List<bool>> canvas) {
    final grid = withoutPaddingPage(processGrid, badgeWidth);
    final int width = grid[0].length;
    final int pages = width > badgeWidth ? (width / badgeWidth).ceil() : 1;
    final int offset = pages > 1 ? 0 : centeredOffset(grid, badgeWidth);
    final int half = badgeWidth ~/ 2;

    // Each page takes half of its steps to appear and stays for the others.
    final int step = animationIndex % (pages * badgeWidth + half);
    final int page = step ~/ badgeWidth;
    final int distance = step % badgeWidth;
    final int leftLine = half - 1 - distance;
    final int rightLine = half + distance;

    bool isLit(int page, int row, int col) {
      final int sourceCol = page * badgeWidth + col - offset;
      return page >= 0 &&
          page < pages &&
          row < grid.length &&
          sourceCol >= 0 &&
          sourceCol < width &&
          grid[row][sourceCol];
    }

    for (int i = 0; i < badgeHeight; i++) {
      for (int j = 0; j < badgeWidth; j++) {
        final bool isInside = j > leftLine && j < rightLine;
        canvas[i][j] = j == leftLine ||
            j == rightLine ||
            isLit(isInside ? page : page - 1, i, j);
      }
    }
  }
}
