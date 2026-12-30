/// Height of the text on the badge, which has 11 rows of LEDs.
enum BadgeTextSize {
  small(
    capHeight: 7,
    fontScale: 0.8,
    frameWidthScale: 0.75,
    inkThreshold: 165,
  ),
  medium(capHeight: 9, fontScale: 1, frameWidthScale: 1),
  large(capHeight: 11, fontScale: 1.29, frameWidthScale: 1.25);

  const BadgeTextSize({
    required this.capHeight,
    required this.fontScale,
    required this.frameWidthScale,
    this.inkThreshold = 128,
  });

  /// Rows of LEDs that a capital letter of the default font covers.
  final int capHeight;

  /// Factor for the size of the selectable fonts, relative to [medium].
  final double fontScale;

  /// Factor for the estimated character width, relative to [medium].
  final double frameWidthScale;

  /// Brightness below which a rendered pixel of a selectable font is lit.
  ///
  /// It is higher for small text, because its thin strokes would vanish.
  final int inkThreshold;
}
