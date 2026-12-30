/// Height of the text on the badge, which has 11 rows of LEDs.
enum BadgeTextSize {
  small(capHeight: 7, frameWidthScale: 0.75),
  medium(capHeight: 9, frameWidthScale: 1),
  large(capHeight: 11, frameWidthScale: 1.25);

  const BadgeTextSize({
    required this.capHeight,
    required this.frameWidthScale,
  });

  /// Rows of LEDs that a capital letter of the default font covers.
  final int capHeight;

  /// Factor for the estimated character width, relative to [medium].
  final double frameWidthScale;
}
