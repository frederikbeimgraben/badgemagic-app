import 'dart:math' as math;

/// Fits single characters into the rows of the badge.
class GlyphFitter {
  static const int badgeRows = 11;

  static const String _descenderLetters = 'gpqyýÿ';

  /// Rows of a descender letter when it is large. The bowl gets a row more and
  /// the descender a row less, which keeps it close to the other letters.
  static const List<int> _descenderRows = [0, 1, 2, 3, 4, 5, 5, 6, 7, 8, 10];

  static const int _capTop = 1;
  static const int _capBottom = 9;

  /// Letters that move up further than this no longer line up with the others.
  static const int _maxShift = 2;

  /// A row with a longer line than this looks too bold when it is repeated.
  static const int _maxRepeatedRun = 3;

  /// Stretches a glyph of the default font, whose capital letters cover the
  /// rows 1 to 9, to the full height of the badge.
  static List<List<bool>> stretchToFullHeight(
      String char, List<List<bool>> glyph) {
    if (_descenderLetters.contains(char)) {
      return [for (final row in _descenderRows) glyph[row]];
    }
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
  /// long descender moves up a little. If a glyph is still too tall, it loses
  /// the rows that differ least from a neighbor, so that it keeps its width
  /// and stroke weight.
  static List<List<bool>> cropToBadge(
    List<List<bool>> glyph, {
    required int baseline,
    required int targetBaseline,
  }) {
    final blank = List.filled(glyph.first.length, false);
    final rows = [...glyph];

    int lastInk() => rows.lastIndexWhere((row) => row.contains(true));
    final unshifted = baseline - targetBaseline;
    final lowest = unshifted + _maxShift + badgeRows - 1;
    while (lastInk() > lowest) {
      rows.removeAt(_mostRedundantRow(rows, baseline + 1, lastInk()));
      rows.add(blank);
    }

    final top = math.max(unshifted, lastInk() - badgeRows + 1);
    int firstInk() => rows.indexWhere((row) => row.contains(true));
    while (firstInk() != -1 && firstInk() < top) {
      rows.removeAt(_mostRedundantRow(rows, firstInk(), baseline));
      rows.insert(0, blank);
    }
    return rows.sublist(top, top + badgeRows);
  }

  /// The row from [first] to [last] that differs least from a neighbor. If
  /// several do, the one closest to the middle.
  static int _mostRedundantRow(List<List<bool>> rows, int first, int last) {
    int difference(int a, int b) {
      if (a < first || b > last) return rows[first].length + 1;
      int count = 0;
      for (int column = 0; column < rows[a].length; column++) {
        if (rows[a][column] != rows[b][column]) count++;
      }
      return count;
    }

    int cost(int row) =>
        math.min(difference(row - 1, row), difference(row, row + 1));
    int distance(int row) => (2 * row - first - last).abs();

    int best = first;
    for (int row = first + 1; row <= last; row++) {
      final order = cost(row).compareTo(cost(best));
      if (order < 0 || (order == 0 && distance(row) < distance(best))) {
        best = row;
      }
    }
    return best;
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
