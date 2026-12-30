import 'dart:math';

/// Turns the outline of a character into LEDs with even strokes.
class GlyphRasterizer {
  /// Columns and rows that are drawn for each LED.
  static const int samplesPerLed = 16;

  /// Widths to try, relative to the outline. The original comes first, because
  /// it wins if another one is no better.
  static const List<double> _widths = [1, 0.97, 1.03, 0.94, 1.06];

  /// Lights the LEDs of a character.
  ///
  /// [ink] tells how much of each sample is covered, from 0 to 1, and has
  /// [samplesPerLed] rows and columns of samples for each LED. The first column
  /// of LEDs and the last two have to be empty. The character moves sideways by
  /// less than one LED and changes its width a little, so that its strokes
  /// match the LEDs best. Otherwise a stroke between two columns would be lit
  /// in both or in none of them. Every separate part of the character lights at
  /// least one LED, so that small ones like the dots of an umlaut stay visible.
  ///
  /// [litCoverage] is the share of an LED that has to be covered for it to light
  /// up. Below one half, strokes a little thinner than an LED do not break up.
  static List<List<bool>> toLeds(List<List<double>> ink,
      {double litCoverage = 0.5}) {
    final sums = [
      for (int y = 0; y < ink.length; y += samplesPerLed)
        _runningSums(ink.sublist(y, y + samplesPerLed)),
    ];
    late List<List<double>> best;
    late double bestWidth;
    late int bestShift;
    double leastError = double.infinity;
    for (final width in _widths) {
      for (int shift = 0; shift < samplesPerLed; shift++) {
        final coverage = [for (final row in sums) _coverage(row, shift, width)];
        final error = _error(coverage, litCoverage);
        if (error < leastError) {
          leastError = error;
          best = coverage;
          bestWidth = width;
          bestShift = shift;
        }
      }
    }
    final leds = [
      for (final row in best) [for (final value in row) value >= litCoverage],
    ];
    for (final part in _separateParts(ink)) {
      _showPart(
        leds,
        left: (part.left * bestWidth - bestShift) / samplesPerLed,
        right: (part.right * bestWidth - bestShift) / samplesPerLed,
        top: part.top ~/ samplesPerLed,
        bottom: (part.bottom - 1) ~/ samplesPerLed,
        row: (part.top + part.bottom) ~/ 2 ~/ samplesPerLed,
      );
    }
    return leds;
  }

  /// The averages of the columns in [samples], each added to those before it.
  static List<double> _runningSums(List<List<double>> samples) {
    final width = samples.first.length;
    final sums = List.filled(width + 1, 0.0);
    for (int x = 0; x < width; x++) {
      double column = 0;
      for (final row in samples) {
        column += row[x];
      }
      sums[x + 1] = sums[x] + column / samples.length;
    }
    return sums;
  }

  /// The coverage of each LED, after changing the width of the glyph and
  /// moving it to the left by [shift] samples.
  static List<double> _coverage(List<double> sums, int shift, double width) {
    double sumUpTo(int position) {
      final sample = min(position / width, sums.length - 1.0);
      final before = sample.floor();
      final after = sample.ceil();
      return sums[before] + (sums[after] - sums[before]) * (sample - before);
    }

    return List.generate((sums.length - 1) ~/ samplesPerLed, (led) {
      final start = led * samplesPerLed + shift;
      return (sumUpTo(start + samplesPerLed) - sumUpTo(start)) *
          width /
          samplesPerLed;
    });
  }

  /// How far the LEDs are from being either fully covered or empty.
  static double _error(List<List<double>> coverage, double litCoverage) {
    double error = 0;
    for (final row in coverage) {
      for (final value in row) {
        error += value >= litCoverage
            ? (1 - value) * litCoverage / (1 - litCoverage)
            : value;
      }
    }
    return error;
  }

  /// Lights a part of the character in [row], if none of its LEDs is lit.
  ///
  /// [left] and [right] are its edges, in LEDs. It keeps a gap to the parts next
  /// to it, because two dots side by side would look like a dash.
  static void _showPart(
    List<List<bool>> leds, {
    required double left,
    required double right,
    required int top,
    required int bottom,
    required int row,
  }) {
    final columns = leds[row].length;
    final first = left.floor().clamp(0, columns);
    final end = right.ceil().clamp(first, columns);
    for (int y = top; y <= bottom; y++) {
      if (leds[y].getRange(first, end).contains(true)) return;
    }
    final length = max(1, (right - left).round());
    int start = ((left + right - length) / 2).round();
    bool isLit(int x) => x >= 0 && x < columns && leds[row][x];
    if (isLit(start - 1)) {
      start++;
    } else if (isLit(start + length)) {
      start--;
    }
    for (int x = max(0, start); x < min(columns, start + length); x++) {
      leds[row][x] = true;
    }
  }

  /// The bounds of the parts of the character that do not touch each other, from
  /// left to right.
  static List<({int left, int top, int right, int bottom})> _separateParts(
      List<List<double>> ink) {
    final isInk = [
      for (final row in ink) [for (final value in row) value >= 0.5],
    ];
    final parts = <({int left, int top, int right, int bottom})>[];
    for (int y = 0; y < isInk.length; y++) {
      for (int x = 0; x < isInk[y].length; x++) {
        if (isInk[y][x]) parts.add(_removePart(isInk, x, y));
      }
    }
    return parts..sort((a, b) => a.left.compareTo(b.left));
  }

  /// Clears the part of the character at [x], [y] and returns its bounds.
  /// The right and the bottom one are exclusive.
  static ({int left, int top, int right, int bottom}) _removePart(
      List<List<bool>> isInk, int x, int y) {
    int left = x, top = y, right = x, bottom = y;
    final open = [(x, y)];
    isInk[y][x] = false;
    while (open.isNotEmpty) {
      final (px, py) = open.removeLast();
      left = min(left, px);
      top = min(top, py);
      right = max(right, px);
      bottom = max(bottom, py);
      for (final (nx, ny) in [
        (px - 1, py),
        (px + 1, py),
        (px, py - 1),
        (px, py + 1),
      ]) {
        if (ny < 0 || ny >= isInk.length || nx < 0 || nx >= isInk[ny].length) {
          continue;
        }
        if (isInk[ny][nx]) {
          isInk[ny][nx] = false;
          open.add((nx, ny));
        }
      }
    }
    return (left: left, top: top, right: right + 1, bottom: bottom + 1);
  }
}
