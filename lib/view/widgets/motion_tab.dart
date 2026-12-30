import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/view/widgets/animation_container.dart';
import 'package:badgemagic/view/widgets/speed_slider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get_it/get_it.dart';

/// Speed and movement of the text.
class MotionTab extends StatelessWidget {
  const MotionTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    // The position in the list is the key in animationMap.
    final motions = [
      (aniLeft, l10n.animationLeft),
      (aniRight, l10n.animationRight),
      (aniUp, l10n.animationUp),
      (aniDown, l10n.animationDown),
      (aniFixed, l10n.animationFixed),
      (aniSplitting, l10n.animationSplitting),
      (aniSnowflake, l10n.animationSnowflake),
      (aniPicture, l10n.animationPicture),
      (aniLaser, l10n.animationLaser),
    ];
    return SingleChildScrollView(
      child: Column(
        children: [
          const SpeedSlider(),
          for (var row = 0; row < motions.length; row += 3)
            Row(
              children: [
                for (var i = row; i < row + 3; i++)
                  Expanded(
                    child: AniContainer(
                      animation: motions[i].$1,
                      animationName: motions[i].$2,
                      index: i,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
