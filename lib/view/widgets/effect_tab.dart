import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:get_it/get_it.dart';
import 'package:badgemagic/view/widgets/effects_container.dart';
import 'package:material_ui/material_ui.dart';

class EffectTab extends StatefulWidget {
  const EffectTab({
    super.key,
  });

  @override
  State<EffectTab> createState() => _EffectsTabState();
}

class _EffectsTabState extends State<EffectTab> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: EffectContainer(
            effect: effInvert,
            effectName: l10n.invertEffect,
            index: 0,
          ),
        ),
        Expanded(
          child: EffectContainer(
            effect: effFlash,
            effectName: l10n.flashEffect,
            index: 1,
          ),
        ),
        Expanded(
          child: EffectContainer(
            effect: effMarque,
            effectName: l10n.marqueeEffect,
            index: 2,
          ),
        ),
      ],
    );
  }
}
