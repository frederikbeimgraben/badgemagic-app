abstract class BadgeEffect {
  /// Time after which the tick of [processEffect] goes up by one.
  static const Duration tickDuration = Duration(milliseconds: 100);

  /// Changes [canvas]. The badge plays effects at the same speed whatever the
  /// speed of the animation, so [tick] counts the time.
  void processEffect(
      int tick, List<List<bool>> canvas, int badgeHeight, int badgeWidth);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other.runtimeType == runtimeType && other.hashCode == hashCode;
  }

  @override
  int get hashCode => runtimeType.hashCode;
}
