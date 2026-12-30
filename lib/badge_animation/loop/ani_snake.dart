import 'dart:math';

import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// The classic phone game: a snake that eats its way along a closed path.
class SnakeAnimation extends LoopAnimation {
  /// Pixels per side of a cell of the playing field.
  static const int _cellSize = 2;
  static const int _cellsPerFrame = 2;
  static const int _snakeLength = 13;
  static const int _marginLeft = 1;

  /// Corners of the path, in cells.
  static const List<Point<int>> _corners = [
    Point(0, 0),
    Point(6, 0),
    Point(6, 2),
    Point(12, 2),
    Point(12, 0),
    Point(15, 0),
    Point(15, 2),
    Point(18, 2),
    Point(18, 0),
    Point(20, 0),
    Point(20, 4),
    Point(0, 4),
  ];

  /// Cells of the path at which the snake finds food.
  static const List<int> _food = [10, 24, 38, 52];

  static final List<Point<int>> _path = _cellsBetweenCorners();

  static List<Point<int>> _cellsBetweenCorners() {
    final path = <Point<int>>[];
    for (int i = 0; i < _corners.length; i++) {
      final Point<int> target = _corners[(i + 1) % _corners.length];
      Point<int> cell = _corners[i];
      while (cell != target) {
        path.add(cell);
        cell += Point((target.x - cell.x).sign, (target.y - cell.y).sign);
      }
    }
    return path;
  }

  @override
  String get label => 'Snake';

  @override
  int get frameCount => _path.length ~/ _cellsPerFrame;

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    final int head = frame * _cellsPerFrame;
    for (int i = 0; i < _snakeLength; i++) {
      final Point<int> cell = _path[(head - i) % _path.length];
      for (int dy = 0; dy < _cellSize; dy++) {
        for (int dx = 0; dx < _cellSize; dx++) {
          _lightCell(canvas, cell, dx, dy);
        }
      }
    }

    for (final int food in _food) {
      // Food that was eaten comes back once the snake is half a lap away.
      final int distance = (food - head) % _path.length;
      if (distance > 0 && distance <= _path.length ~/ 2) {
        _lightCell(canvas, _path[food], 0, 0);
        _lightCell(canvas, _path[food], 1, 1);
      }
    }
  }

  void _lightCell(List<List<bool>> canvas, Point<int> cell, int dx, int dy) {
    LoopAnimation.light(
      canvas,
      _marginLeft + cell.x * _cellSize + dx,
      cell.y * _cellSize + dy,
    );
  }
}
