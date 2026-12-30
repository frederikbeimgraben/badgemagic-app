import 'dart:math';

import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// A heart monitor: a trace that is redrawn from left to right.
class HeartbeatAnimation extends LoopAnimation {
  /// Row of the trace in each column of one heartbeat.
  static const List<int> _trace = [
    6, 6, 6, 6, 5, 5, 6, 6, 7, 1, 10, //
    6, 6, 5, 4, 4, 5, 6, 6, 6, 6, 6,
  ];
  static const int _columnsPerFrame = 2;

  /// Dark columns between the new trace and the old one.
  static const int _gap = 7;

  @override
  String get label => 'Heartbeat';

  @override
  int get frameCount => 22;

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    final int width = canvas.first.length;
    final int head = frame * _columnsPerFrame + 1;
    for (int x = 0; x < width; x++) {
      final int ahead = (x - head) % width;
      if (ahead > 0 && ahead <= _gap) continue;

      final int row = _trace[x % _trace.length];
      final int previous = _trace[(x - 1) % _trace.length];
      LoopAnimation.light(canvas, x, row);
      for (int y = min(row, previous) + 1; y < max(row, previous); y++) {
        LoopAnimation.light(canvas, x, y);
      }
    }
  }
}
