import 'package:badgemagic/badge_effect/badge_effect_abstract.dart';

class FlashEffect extends BadgeEffect {
  @override
  int get hashCode => 'FlashEffect'.hashCode;

  @override
  bool operator ==(Object other) {
    return other is FlashEffect;
  }

  @override
  void processEffect(
      int tick, List<List<bool>> canvas, int badgeHeight, int badgeWidth) {
    for (int i = 0; i < badgeHeight; i++) {
      for (int j = 0; j < badgeWidth; j++) {
        // On for half a second, then off for half a second.
        var flashLEDOn = tick % 10 < 5;
        canvas[i][j] = canvas[i][j] && flashLEDOn;
      }
    }
  }
}
