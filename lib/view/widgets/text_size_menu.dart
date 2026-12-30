import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Look of the menus for the font and the text size.
MenuStyle textOptionsMenuStyle() {
  return MenuStyle(
    alignment: AlignmentDirectional.bottomEnd,
    minimumSize: const WidgetStatePropertyAll(Size(180, 0)),
    backgroundColor: const WidgetStatePropertyAll(colorSurface),
    surfaceTintColor: const WidgetStatePropertyAll(colorSurface),
    elevation: const WidgetStatePropertyAll(6),
    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 6.h)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.large.r),
      ),
    ),
  );
}

/// Button that lets the user choose the size of the text on the badge.
class TextSizeMenu extends StatelessWidget {
  final VoidCallback onChanged;

  const TextSizeMenu({super.key, required this.onChanged});

  static String _label(AppLocalizations l10n, BadgeTextSize size) {
    return switch (size) {
      BadgeTextSize.small => l10n.textSizeSmall,
      BadgeTextSize.medium => l10n.textSizeMedium,
      BadgeTextSize.large => l10n.textSizeLarge,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final fontProvider = context.watch<FontProvider>();

    return MenuAnchor(
      alignmentOffset: const Offset(0, 8),
      style: textOptionsMenuStyle(),
      menuChildren: [
        for (final size in BadgeTextSize.values)
          _buildItem(l10n, fontProvider, size),
      ],
      builder: (context, controller, child) => Tooltip(
        message: l10n.textSize,
        child: Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.medium.r),
            onTap: () {
              FocusScope.of(context).unfocus();
              controller.isOpen ? controller.close() : controller.open();
            },
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 6.h),
              child: Icon(
                Icons.format_size,
                size: 20,
                color: fontProvider.textSize == BadgeTextSize.medium
                    ? mdGrey400
                    : colorPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(
    AppLocalizations l10n,
    FontProvider fontProvider,
    BadgeTextSize size,
  ) {
    final selected = fontProvider.textSize == size;
    return Semantics(
        selected: selected,
        child: MenuItemButton(
          onPressed: () {
            fontProvider.changeTextSize(size);
            onChanged();
          },
          trailingIcon: selected
              ? Icon(Icons.check, size: 18, color: colorPrimary)
              : const SizedBox(width: 18),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 4.h),
            child: Text(
              _label(l10n, size),
              style: TextStyle(
                fontSize: 14,
                color: selected ? colorPrimary : colorTextStrong,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        ));
  }
}
