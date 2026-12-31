import 'dart:math' as math;

import 'package:badgemagic/theme/app_radius.dart';
import 'package:material_ui/material_ui.dart';

/// Where the square cells of a drawing grid are inside an area of [size].
class DrawGridLayout {
  static const double _padding = 8;

  final int rows;
  final int cols;

  /// The width and height of one cell.
  final double cellSize;
  final Offset _origin;

  factory DrawGridLayout(Size size, int rows, int cols) {
    final double cellSize = math.max(
        0,
        math.min((size.width - 2 * _padding) / cols,
            (size.height - 2 * _padding) / rows));
    final origin = Offset((size.width - cellSize * cols) / 2,
        (size.height - cellSize * rows) / 2);
    return DrawGridLayout._(rows, cols, cellSize, origin);
  }

  const DrawGridLayout._(this.rows, this.cols, this.cellSize, this._origin);

  /// The black panel around the cells.
  Rect get panel =>
      (_origin & Size(cellSize * cols, cellSize * rows)).inflate(_padding);

  Rect cellRect(int row, int col) =>
      _origin + Offset(col * cellSize, row * cellSize) & Size.square(cellSize);

  /// The cell at [position], or the closest one if it is outside the grid.
  ({int row, int col}) cellAt(Offset position) {
    if (cellSize == 0) return (row: 0, col: 0);
    final Offset cell = (position - _origin) / cellSize;
    return (
      row: cell.dy.floor().clamp(0, rows - 1),
      col: cell.dx.floor().clamp(0, cols - 1),
    );
  }
}

/// Paints a drawing as square cells, unlike the slanted LEDs of the badge
/// preview, so that every cell can be seen and hit easily.
class DrawGridPaint extends CustomPainter {
  final List<List<bool>> grid;

  DrawGridPaint({required this.grid});

  @override
  void paint(Canvas canvas, Size size) {
    final layout = DrawGridLayout(size, grid.length, grid.first.length);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          layout.panel, const Radius.circular(AppRadius.medium)),
      Paint()..color = Colors.black,
    );

    final on = Paint()..color = Colors.red;
    final off = Paint()..color = Colors.grey.shade900;
    final double gap = layout.cellSize * 0.06;
    final radius = Radius.circular(layout.cellSize * 0.12);
    for (int row = 0; row < grid.length; row++) {
      for (int col = 0; col < grid[row].length; col++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              layout.cellRect(row, col).deflate(gap), radius),
          grid[row][col] ? on : off,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant DrawGridPaint oldDelegate) => true;
}
