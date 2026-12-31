import 'package:material_ui/material_ui.dart';
import 'package:badgemagic/providers/draw_badge_provider.dart';
import 'package:badgemagic/view/widgets/draw_grid_paint.dart';

/// The grid that the user draws on with a finger or the mouse.
class BMBadge extends StatefulWidget {
  final DrawBadgeProvider provider;

  const BMBadge({super.key, required this.provider});

  @override
  State<BMBadge> createState() => _BMBadgeState();
}

class _BMBadgeState extends State<BMBadge> {
  DrawBadgeProvider get drawProvider => widget.provider;
  Offset? dragStart;

  Size _getBadgeRenderSize() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return Size.zero;
    return renderBox.size;
  }

  Offset _getLocalPosition(Offset globalPosition) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return Offset.zero;
    return renderBox.globalToLocal(globalPosition);
  }

  ({int x, int y}) _localToGrid(Offset localPosition) {
    final size = _getBadgeRenderSize();
    if (size == Size.zero) return (x: 0, y: 0);

    final cell = DrawGridLayout(size, drawProvider.rows, drawProvider.cols)
        .cellAt(localPosition);
    return (x: cell.row, y: cell.col);
  }

  void _handlePanStart(DragStartDetails details) {
    dragStart = _getLocalPosition(details.globalPosition);
    drawProvider.pushToUndoStack();

    if (drawProvider.selectedShape == DrawShape.freehand && dragStart != null) {
      final gridPos = _localToGrid(dragStart!);
      drawProvider.setCell(gridPos.x, gridPos.y, drawProvider.getIsDrawing(),
          preview: false);
    }
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (dragStart == null) return;

    final localPosition = _getLocalPosition(details.globalPosition);
    final shape = drawProvider.selectedShape;

    final start = _localToGrid(dragStart!);
    final end = _localToGrid(localPosition);

    drawProvider.clearPreviewGrid();

    switch (shape) {
      case DrawShape.freehand:
        _drawLine(start.x, start.y, end.x, end.y, preview: false);
        dragStart = localPosition;
        break;
      case DrawShape.square:
        int size = ((end.x - start.x).abs() + (end.y - start.y).abs()) ~/ 2;
        _drawSquare(start.x, start.y, size, preview: true);
        break;
      case DrawShape.rectangle:
        int w = (end.y - start.y).abs() ~/ 2;
        int h = (end.x - start.x).abs() ~/ 2;
        _drawRectangle(start.x, start.y, h, w, preview: true);
        break;
      case DrawShape.circle:
        int radius = ((end.x - start.x).abs() + (end.y - start.y).abs()) ~/ 2;
        _drawCircle(start.x, start.y, radius, preview: true);
        break;
      case DrawShape.triangle:
        int height = (end.x - start.x).abs();
        _drawTriangle(start.x, start.y, height, preview: true);
        break;
    }

    if (shape != DrawShape.freehand) {
      drawProvider.refreshPreviewGrid();
    }
  }

  void _handlePanEnd(DragEndDetails details) {
    if (drawProvider.selectedShape != DrawShape.freehand) {
      drawProvider.commitGridUpdate();
    }
    dragStart = null;
  }

  void _drawLine(int r1, int c1, int r2, int c2, {bool preview = false}) {
    int dx = (c2 - c1).abs(), dy = (r2 - r1).abs();
    int sx = c1 < c2 ? 1 : -1;
    int sy = r1 < r2 ? 1 : -1;
    int err = dx - dy, x = c1, y = r1;

    while (true) {
      drawProvider.setCell(y, x, drawProvider.getIsDrawing(), preview: preview);
      if (x == c2 && y == r2) break;
      int e2 = 2 * err;
      if (e2 > -dy) {
        err -= dy;
        x += sx;
      }
      if (e2 < dx) {
        err += dx;
        y += sy;
      }
    }
  }

  void _drawSquare(int row, int col, int radius, {bool preview = false}) {
    for (int i = -radius; i <= radius; i++) {
      for (int j = -radius; j <= radius; j++) {
        drawProvider.setCell(row + i, col + j, drawProvider.getIsDrawing(),
            preview: preview);
      }
    }
  }

  void _drawRectangle(int row, int col, int h, int w, {bool preview = false}) {
    for (int i = -h; i <= h; i++) {
      for (int j = -w; j <= w; j++) {
        drawProvider.setCell(row + i, col + j, drawProvider.getIsDrawing(),
            preview: preview);
      }
    }
  }

  void _drawCircle(int row, int col, int radius, {bool preview = false}) {
    for (int i = -radius; i <= radius; i++) {
      for (int j = -radius; j <= radius; j++) {
        if ((i * i + j * j) <= radius * radius) {
          drawProvider.setCell(row + i, col + j, drawProvider.getIsDrawing(),
              preview: preview);
        }
      }
    }
  }

  void _drawTriangle(int row, int col, int height, {bool preview = false}) {
    for (int i = 0; i <= height; i++) {
      for (int j = -i; j <= i; j++) {
        drawProvider.setCell(row + i, col + j, drawProvider.getIsDrawing(),
            preview: preview);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: _handlePanStart,
      onPanUpdate: _handlePanUpdate,
      onPanEnd: _handlePanEnd,
      child: ListenableBuilder(
        listenable: drawProvider,
        builder: (_, __) => CustomPaint(
          painter: DrawGridPaint(grid: drawProvider.getDrawViewGrid()),
          size: Size.infinite,
        ),
      ),
    );
  }
}
