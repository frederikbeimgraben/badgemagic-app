import 'package:badgemagic/badge_animation/ani_beating_hearts.dart';
import 'package:badgemagic/badge_animation/ani_broken_hearts.dart';
import 'package:badgemagic/badge_animation/ani_chevron_left.dart';
import 'package:badgemagic/badge_animation/ani_cupid.dart';
import 'package:badgemagic/badge_animation/ani_cycle.dart';
import 'package:badgemagic/badge_animation/ani_diagonal.dart';
import 'package:badgemagic/badge_animation/ani_diamond.dart';
import 'package:badgemagic/badge_animation/ani_emergency.dart';
import 'package:badgemagic/badge_animation/ani_equalizer.dart';
import 'package:badgemagic/badge_animation/ani_feet.dart';
import 'package:badgemagic/badge_animation/ani_fireworks.dart';
import 'package:badgemagic/badge_animation/ani_fish.dart';
import 'package:badgemagic/badge_animation/ani_pacman.dart';
import 'package:badgemagic/badge_animation/animation_abstract.dart';
import 'package:badgemagic/badge_animation/loop/loop_animation.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';

/// The most frames that the manufacturer's firmware plays completely.
const int maxBadgeFrames = 42;

/// The frames of an [animation] that the badge has to repeat to show the same
/// as the preview, or null for the animations that the firmware draws itself.
///
/// Some animations keep a state between their frames. They are drawn by a new
/// object, so that the running preview is not disturbed.
List<List<List<bool>>>? badgeFrames(BadgeAnimation animation) {
  return switch (animation) {
    LoopAnimation() => _draw(animation, count: animation.frameCount),
    // One way across the badge.
    PacmanClassicAnimation() => _draw(PacmanClassicAnimation(), count: 34),
    LeftChevronAnimation() => _draw(LeftChevronAnimation(), count: 4),
    // The first frames are left out until the shapes fill the badge. From then
    // on, a new one takes the place of the last one every few frames.
    DiamondAnimation() => _draw(DiamondAnimation(),
        first: 8, count: DiamondAnimation.spawnInterval),
    DiagonalAnimation() => _draw(DiagonalAnimation(), first: 48, count: 8),
    BrokenHeartsAnimation() => _draw(BrokenHeartsAnimation(), count: 30),
    CupidAnimation() => _draw(CupidAnimation(),
        count: CupidAnimation.frameCount(
            animationBadgeWidth, animationBadgeHeight)),
    FeetAnimation() => _draw(FeetAnimation(), count: 8),
    // The sparkles repeat after 15 of these only in the preview.
    FishAnimation() =>
      _draw(FishAnimation(), count: FishAnimation.framesPerCycle),
    EmergencyAnimation() =>
      _draw(EmergencyAnimation(), count: EmergencyAnimation.hardwareFrameCount),
    BeatingHeartsAnimation() => _draw(BeatingHeartsAnimation(),
        count: BeatingHeartsAnimation.hardwareFrameCount),
    // Three patterns that take turns.
    FireworksAnimation() => _draw(FireworksAnimation(),
        count: 3 * FireworksAnimation.hardwareFrameCount),
    // Random, so any number of frames will do.
    EqualizerAnimation() => _draw(EqualizerAnimation(), count: 24),
    // Longer than the badge can play, so it rides faster than in the preview.
    CycleAnimation() => limitFrames(
        _draw(CycleAnimation(), count: CycleAnimation.previewFramesPerCycle)),
    _ => null,
  };
}

/// Leaves out frames evenly if there are more than the badge can play.
List<List<List<bool>>> limitFrames(List<List<List<bool>>> frames) {
  if (frames.length <= maxBadgeFrames) return frames;
  return List.generate(
      maxBadgeFrames, (i) => frames[i * frames.length ~/ maxBadgeFrames]);
}

List<List<List<bool>>> _draw(BadgeAnimation animation,
    {int first = 0, required int count}) {
  return List.generate(count, (i) {
    final List<List<bool>> frame = blankFrame();
    animation.processAnimation(animationBadgeHeight, animationBadgeWidth,
        first + i, blankFrame(), frame);
    return frame;
  });
}
