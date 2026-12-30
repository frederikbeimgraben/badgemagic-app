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

/// Returns [grid] without its last page if that only holds the padding.
///
/// Texts that do not fit on the badge appear in pages of [badgeWidth] columns.
/// Messages are filled up to a multiple of eight columns, so a text that fits
/// can still be a little wider than the badge. The padding is lit in an
/// inverted text.
List<List<bool>> withoutPaddingPage(List<List<bool>> grid, int badgeWidth) {
  final width = grid.first.length;
  final lastPage = width - width % badgeWidth;
  if (lastPage == 0 || lastPage == width) return grid;
  final padding = grid.first.last;
  final isPadding =
      grid.every((row) => !row.getRange(lastPage, width).contains(!padding));
  return isPadding ? [for (final row in grid) row.sublist(0, lastPage)] : grid;
}
