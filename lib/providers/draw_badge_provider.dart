import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:badgemagic/others/clipart_image_processor.dart';
import 'package:badgemagic/badge_animation/ani_left.dart';
import 'package:badgemagic/badge_animation/animation_abstract.dart';

enum DrawShape { freehand, square, rectangle, circle, triangle }

class DrawBadgeProvider extends ChangeNotifier {
  /// The height of the badge in LEDs.
  static const int badgeRows = 11;

  /// The width of the badge in LEDs.
  static const int badgeCols = 44;

  final int rows = badgeRows;
  final int cols;

  late List<List<bool>> _drawViewGrid =
      List.generate(rows, (_) => List.generate(cols, (_) => false));
  late final List<List<bool?>> _previewGrid =
      List.generate(rows, (_) => List.generate(cols, (_) => null));
  final List<List<List<bool>>> _undoStack = [];
  final List<List<List<bool>>> _redoStack = [];

  bool isDrawing = true;
  DrawShape _selectedShape = DrawShape.freehand;
  BadgeAnimation currentAnimation = LeftAnimation();

  /// An empty square grid, as wide as the badge is high.
  DrawBadgeProvider({this.cols = badgeRows});

  /// A grid that shows [drawing], or an empty square grid if there is none.
  ///
  /// The grid is square unless the drawing is too wide for that. Such a
  /// drawing gets at least the full badge width, so that nothing is cut off.
  factory DrawBadgeProvider.forDrawing(List<List<int>>? drawing) {
    if (drawing == null || drawing.isEmpty) return DrawBadgeProvider();
    var pixels = drawing;
    if (pixels.first.length > badgeRows) {
      // Older drawings were saved with the empty columns around them.
      pixels = ClipartImageProcessor.trimEmptyPadding(pixels);
      if (pixels.isEmpty) return DrawBadgeProvider();
    }
    final int width = pixels.first.length;
    final provider = DrawBadgeProvider(
        cols: width > badgeRows ? math.max(badgeCols, width) : badgeRows);
    provider._fillGrid([
      for (final row in pixels) [for (final pixel in row) pixel == 1],
    ]);
    return provider;
  }

  /// Whether the grid is as wide as it is high.
  bool get isSquare => cols == rows;

  List<List<bool>> getDrawViewGrid() {
    return List.generate(
      rows,
      (i) => List.generate(
        cols,
        (j) {
          final preview = _previewGrid[i][j];
          return preview ?? _drawViewGrid[i][j];
        },
      ),
    );
  }

  DrawShape get selectedShape => _selectedShape;
  bool getIsDrawing() => isDrawing;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  void toggleIsDrawing(bool drawing) {
    isDrawing = drawing;
    notifyListeners();
  }

  void setShape(DrawShape shape) {
    _selectedShape = shape;
    notifyListeners();
  }

  void setCell(int row, int col, bool value, {bool preview = false}) {
    if (row >= 0 && row < rows && col >= 0 && col < cols) {
      if (preview) {
        _previewGrid[row][col] = value;
      } else {
        _drawViewGrid[row][col] = value;
        notifyListeners();
      }
    }
  }

  void refreshPreviewGrid() {
    notifyListeners();
  }

  void clearPreviewGrid() {
    for (int i = 0; i < rows; i++) {
      for (int j = 0; j < cols; j++) {
        _previewGrid[i][j] = null;
      }
    }
  }

  void commitGridUpdate() {
    for (int i = 0; i < rows; i++) {
      for (int j = 0; j < cols; j++) {
        if (_previewGrid[i][j] != null) {
          _drawViewGrid[i][j] = _previewGrid[i][j]!;
        }
      }
    }

    clearPreviewGrid();
    notifyListeners();
  }

  void resetDrawViewGrid() {
    _pushToUndoStack();
    _drawViewGrid =
        List.generate(rows, (_) => List.generate(cols, (_) => false));
    notifyListeners();
  }

  /// Shows [badgeData] in the center of the grid.
  void updateDrawViewGrid(List<List<bool>> badgeData) {
    _pushToUndoStack();
    _fillGrid(badgeData);
    notifyListeners();
  }

  /// An imported emoji can have fewer rows or columns than the grid.
  void _fillGrid(List<List<bool>> data) {
    final int width = data.isEmpty ? 0 : data.first.length;
    final int top = math.max(0, (rows - data.length) ~/ 2);
    final int left = math.max(0, (cols - width) ~/ 2);
    for (int i = 0; i < rows; i++) {
      for (int j = 0; j < cols; j++) {
        final int row = i - top;
        final int col = j - left;
        _drawViewGrid[i][j] = row >= 0 &&
            row < data.length &&
            col >= 0 &&
            col < data[row].length &&
            data[row][col];
      }
    }
  }

  GridPosition getGridPosition(Offset position, double cellSize) {
    final row = (position.dy / cellSize).floor();
    final col = (position.dx / cellSize).floor();
    return GridPosition(row, col);
  }

  void _pushToUndoStack() {
    _undoStack.add(_copyGrid(_drawViewGrid));
    _redoStack.clear();
  }

  void pushToUndoStack() {
    _pushToUndoStack();
  }

  void undo() {
    if (_undoStack.isNotEmpty) {
      _redoStack.add(_copyGrid(_drawViewGrid));
      _drawViewGrid = _undoStack.removeLast();
      notifyListeners();
    }
  }

  void redo() {
    if (_redoStack.isNotEmpty) {
      _undoStack.add(_copyGrid(_drawViewGrid));
      _drawViewGrid = _redoStack.removeLast();
      notifyListeners();
    }
  }

  List<List<bool>> _copyGrid(List<List<bool>> grid) {
    return grid.map((row) => List<bool>.from(row)).toList();
  }
}

class GridPosition {
  final int x;
  final int y;

  GridPosition(this.x, this.y);
}
