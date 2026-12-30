import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Labelled slider for the speed of the badge, from 1 to 8.
class SpeedSlider extends StatelessWidget {
  const SpeedSlider({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final provider = context.watch<SpeedDialProvider>();
    final speed = provider.getOuterValue();
    final style = TextStyle(
      fontSize: 13.sp,
      fontWeight: FontWeight.w600,
      color: colorTextStrong,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.w),
      child: Row(
        children: [
          ExcludeSemantics(child: Text(l10n.speedTitle, style: style)),
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                label: l10n.speedTitle,
                child: Slider(
                  value: speed.toDouble(),
                  min: 1,
                  max: 8,
                  divisions: 7,
                  activeColor: colorPrimary,
                  semanticFormatterCallback: (value) => '${value.round()}',
                  onChanged: (value) {
                    if (value.round() != speed) {
                      provider.setDialValue(value.round());
                    }
                  },
                ),
              ),
            ),
          ),
          ExcludeSemantics(child: Text('$speed', style: style)),
        ],
      ),
    );
  }
}
