import 'package:badgemagic/badge_animation/loop/loop_animation.dart';

/// Two paddles that play an endless rally.
class PongAnimation extends LoopAnimation {
  static const int _ballSize = 2;
  static const int _paddleHeight = 5;

  @override
  String get label => 'Pong';

  @override
  int get frameCount => 26;

  /// Moves from 0 to 1 and back while [phase] grows by 1.
  double _bounce(double phase) => 1 - (2 * (phase % 1.0) - 1).abs();

  int _ballRow(double progress, int height) =>
      (_bounce(2 * progress + 0.15) * (height - _ballSize)).round();

  @override
  void drawFrame(int frame, List<List<bool>> canvas) {
    final int height = canvas.length;
    final int width = canvas.first.length;
    final double progress = frame / frameCount;

    for (int y = 0; y < height; y += 3) {
      LoopAnimation.light(canvas, width ~/ 2, y);
    }

    // The ball moves between the paddles, which take one column each.
    final double side = _bounce(progress);
    final int ballX = 1 + (side * (width - 2 - _ballSize)).round();
    final int ballY = _ballRow(progress, height);
    for (int dy = 0; dy < _ballSize; dy++) {
      for (int dx = 0; dx < _ballSize; dx++) {
        LoopAnimation.light(canvas, ballX + dx, ballY + dy);
      }
    }

    // The ball is at the left paddle at the start of the loop, and at the
    // right paddle in the middle of it.
    _drawPaddle(canvas, 0, _ballRow(0, height), ballY, 1 - side);
    _drawPaddle(canvas, width - 1, _ballRow(0.5, height), ballY, side);
  }

  /// Moves a paddle to [hitRow] as the ball comes [closeness] to it.
  void _drawPaddle(List<List<bool>> canvas, int x, int hitRow, int ballRow,
      double closeness) {
    final double row = ballRow + (hitRow - ballRow) * closeness;
    final int top = (row - (_paddleHeight - _ballSize) / 2)
        .round()
        .clamp(0, canvas.length - _paddleHeight);
    for (int y = top; y < top + _paddleHeight; y++) {
      LoopAnimation.light(canvas, x, y);
    }
  }
}
