import 'dart:math';

abstract class BadgeAnimation {
  void processAnimation(int badgeHeight, int badgeWidth, int animationIndex,
      List<List<bool>> processGrid, List<List<bool>> canvas);

  @override
  bool operator ==(Object other) => runtimeType == other.runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// The column where [grid] starts so that its content is in the center.
///
/// The width of a message is a multiple of eight. Like the badge, this only
/// counts the columns up to the last lit one, not the empty ones after it.
int centeredOffset(List<List<bool>> grid, int badgeWidth) {
  int contentWidth = 0;
  for (final row in grid) {
    contentWidth = max(contentWidth, row.lastIndexOf(true) + 1);
  }
  return (badgeWidth - contentWidth) ~/ 2;
}
