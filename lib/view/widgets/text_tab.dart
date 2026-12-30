import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Lets the user choose the font and the size of the text on the badge.
class TextTab extends StatelessWidget {
  final VoidCallback onChanged;

  const TextTab({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final fonts = context.watch<FontProvider>();
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ChoiceRow<String?>(
            title: l10n.font,
            // The names are not shown in their fonts, because the app would
            // have to download all of them.
            options: {
              null: l10n.defaultFont,
              for (final font in fonts.availableFonts) font: font,
            },
            selected: fonts.selectedFont,
            onSelected: (font) {
              fonts.changeFont(font);
              onChanged();
            },
          ),
          SizedBox(height: 12.h),
          _ChoiceRow<BadgeTextSize>(
            title: l10n.textSize,
            options: {
              BadgeTextSize.small: l10n.textSizeSmall,
              BadgeTextSize.medium: l10n.textSizeMedium,
              BadgeTextSize.large: l10n.textSizeLarge,
            },
            selected: fonts.textSize,
            onSelected: (size) {
              fonts.changeTextSize(size);
              onChanged();
            },
          ),
        ],
      ),
    );
  }
}

class _ChoiceRow<T> extends StatelessWidget {
  final String title;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  const _ChoiceRow({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
            color: colorTextStrong,
          ),
        ),
        SizedBox(height: 4.h),
        Wrap(
          spacing: 8,
          children: [
            for (final MapEntry(key: option, value: label) in options.entries)
              ChoiceChip(
                label: Text(
                  label,
                  style: TextStyle(
                    color:
                        option == selected ? colorOnPrimary : colorTextStrong,
                  ),
                ),
                selected: option == selected,
                showCheckmark: false,
                selectedColor: colorPrimary,
                backgroundColor: colorSurface,
                side: BorderSide(
                  color: option == selected ? colorPrimary : colorBorder,
                ),
                onSelected: (_) => onSelected(option),
              ),
          ],
        ),
      ],
    );
  }
}
