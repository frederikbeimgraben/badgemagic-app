import 'dart:math' as math;

/// Fits single characters into the rows of the badge.
class GlyphFitter {
  static const int badgeRows = 11;

  static const int _capTop = 1;
  static const int _capBottom = 9;

  /// Letters that move up further than this no longer line up with the others.
  static const int _maxShift = 2;

  /// A row with a longer line than this looks too bold when it is repeated.
  static const int _maxRepeatedRun = 3;

  /// Stretches a glyph of the default font, whose capital letters cover the
  /// rows 1 to 9, to the full height of the badge.
  static List<List<bool>> stretchToFullHeight(List<List<bool>> glyph) {
    final firstInk = glyph.indexWhere((row) => row.contains(true));
    if (firstInk == -1) return glyph;
    final lastInk = glyph.lastIndexWhere((row) => row.contains(true));

    final top = math.min(firstInk, _capTop);
    final bottom = math.max(lastInk, _capBottom);
    final List<int> repeatedRows;
    if (top == _capTop && bottom == _capBottom) {
      repeatedRows = const [3, 7];
    } else if (bottom == _capBottom) {
      repeatedRows = const [3];
    } else if (top == _capTop) {
      repeatedRows = const [5];
    } else {
      return glyph;
    }

    final repeated = repeatedRows.map((row) => _rowToRepeat(glyph, row));
    return [
      for (int row = top; row <= bottom; row++) ...[
        glyph[row],
        if (repeated.contains(row)) glyph[row],
      ],
    ];
  }

  /// Cuts the rows of the badge out of a taller [glyph].
  ///
  /// The row [baseline] ends up in the row [targetBaseline]. A glyph with a
  /// long descender moves up a little so that it is not cut off. Returns null
  /// if the glyph is too tall for that.
  static List<List<bool>>? cropToBadge(
    List<List<bool>> glyph, {
    required int baseline,
    required int targetBaseline,
  }) {
    final firstInk = glyph.indexWhere((row) => row.contains(true));
    final lastInk = glyph.lastIndexWhere((row) => row.contains(true));

    final unshifted = baseline - targetBaseline;
    final top = math.max(unshifted, lastInk - badgeRows + 1);
    final isTooTall = firstInk != -1 && firstInk < top;
    if (isTooTall || top - unshifted > _maxShift) return null;
    return glyph.sublist(top, top + badgeRows);
  }

  static int _rowToRepeat(List<List<bool>> glyph, int preferred) {
    return [preferred, preferred - 1, preferred + 1].firstWhere(
      (row) => _longestRun(glyph[row]) <= _maxRepeatedRun,
      orElse: () => preferred,
    );
  }

  static int _longestRun(List<bool> row) {
    int longest = 0;
    int current = 0;
    for (final lit in row) {
      current = lit ? current + 1 : 0;
      longest = math.max(longest, current);
    }
    return longest;
  }
}
