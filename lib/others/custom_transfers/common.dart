const int animationBadgeHeight = 11;
const int animationBadgeWidth = 44;

List<List<int>> boolToIntBitmap(List<List<bool>> bitmap) {
  return bitmap.map((row) => row.map((b) => b ? 1 : 0).toList()).toList();
}

List<List<bool>> blankFrame([
  int height = animationBadgeHeight,
  int width = animationBadgeWidth,
]) {
  return List.generate(height, (_) => List.filled(width, false));
}
