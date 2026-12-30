import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// A battery that fills up, with a lightning bolt in the middle.
class ChargingAnimation extends LoopAnimation {
  static const int _left = 2;
  static const int _right = 39;
  static const int _segmentCount = 9;
  static const int _segmentWidth = 4;

  static const List<String> _bolt = [
    '....##.',
    '...##..',
    '..##...',
    '.#####.',
    '...##..',
    '..##...',
    '.##....',
  ];

  @override
  String get label => 'Charging';

  /// One frame for each charge from empty to full, then the full battery
  /// blinks twice.
  @override
  int get frameCount => _segmentCount + 1 + 4;

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    final int bottom = canvas.length - 1;
    for (int x = _left; x <= _right; x++) {
      LoopAnimation.light(canvas, x, 0);
      LoopAnimation.light(canvas, x, bottom);
    }
    for (int y = 1; y < bottom; y++) {
      LoopAnimation.light(canvas, _left, y);
      LoopAnimation.light(canvas, _right, y);
    }
    for (int y = 3; y <= bottom - 3; y++) {
      LoopAnimation.light(canvas, _right + 1, y);
      LoopAnimation.light(canvas, _right + 2, y);
    }

    final int blink = frame - _segmentCount;
    final int segments = blink <= 0 ? frame : (blink.isOdd ? 0 : _segmentCount);
    final int chargeEnd = _left + 1 + segments * _segmentWidth;
    for (int y = 1; y < bottom; y++) {
      for (int x = _left + 1; x < chargeEnd; x++) {
        LoopAnimation.light(canvas, x, y);
      }
    }
    _drawBolt(canvas);
  }

  /// Inverts the pixels of the bolt, so that it shows on both the charged and
  /// the empty part of the battery.
  void _drawBolt(List<List<bool>> canvas) {
    final int left = (_left + _right + 1 - _bolt.first.length) ~/ 2;
    final int top = (canvas.length - _bolt.length) ~/ 2;
    for (int y = 0; y < _bolt.length; y++) {
      for (int x = 0; x < _bolt[y].length; x++) {
        if (_bolt[y][x] == '#') {
          canvas[top + y][left + x] = !canvas[top + y][left + x];
        }
      }
    }
  }
}
