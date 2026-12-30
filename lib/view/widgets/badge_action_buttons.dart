import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

/// The red main button "Send to badge" with an outlined "Save" beside it.
class BadgeActionButtons extends StatelessWidget {
  final VoidCallback onSend;

  /// Leaves out the save button if null.
  final VoidCallback? onSave;

  /// Replaces the text of the main button.
  final String? sendLabel;

  const BadgeActionButtons({
    super.key,
    required this.onSend,
    this.onSave,
    this.sendLabel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.medium.r),
    );
    final textStyle = TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600);
    const minimumSize = Size(0, 48);
    const padding = EdgeInsets.symmetric(horizontal: 8);
    return Row(
      children: [
        if (onSave != null) ...[
          Expanded(
            flex: 2,
            child: OutlinedButton(
              onPressed: onSave,
              style: OutlinedButton.styleFrom(
                foregroundColor: colorTextStrong,
                minimumSize: minimumSize,
                padding: padding,
                side: const BorderSide(color: colorTextSecondary),
                shape: shape,
              ),
              child: Text(l10n.save,
                  style: textStyle, textAlign: TextAlign.center),
            ),
          ),
          SizedBox(width: 12.w),
        ],
        Expanded(
          flex: 3,
          child: FilledButton(
            onPressed: onSend,
            style: FilledButton.styleFrom(
              backgroundColor: colorPrimary,
              foregroundColor: colorOnPrimary,
              minimumSize: minimumSize,
              padding: padding,
              shape: shape,
            ),
            child: Text(sendLabel ?? l10n.sendToBadge,
                style: textStyle, textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}
