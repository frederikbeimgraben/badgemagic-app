import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/badge_effect/flash_effect.dart';
import 'package:badgemagic/badge_effect/marquee_effect.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/main_navigation.dart';
import 'package:badgemagic/providers/saved_badge_provider.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/utils/badge_name_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:get_it/get_it.dart';

class SaveBadgeDialog extends StatefulWidget {
  final SpeedDialProvider speed;
  final bool isInverse;
  final AnimationBadgeProvider animationProvider;
  final TextEditingController textController;

  const SaveBadgeDialog({
    super.key,
    required this.textController,
    required this.isInverse,
    required this.animationProvider,
    required this.speed,
  });

  @override
  State<SaveBadgeDialog> createState() => _SaveBadgeDialogState();
}

class _SaveBadgeDialogState extends State<SaveBadgeDialog> {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  late final TextEditingController _nameController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final name = suggestBadgeName(
      widget.textController.text,
      fallback: l10n.badge,
      existingFilenames: GetIt.instance<InlineImageProvider>()
          .savedBadgeCache
          .map((entry) => entry.key),
    );
    _nameController = TextEditingController(text: name)
      ..selection = TextSelection(baseOffset: 0, extentOffset: name.length);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() => _isSaving = true);
    try {
      await _save();
    } catch (e, st) {
      debugPrint('Failed to save badge: $e\n$st');
      ToastUtils().showToast(l10n.couldNotSaveBadge);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ToastUtils().showToast(l10n.badgeNameEmpty);
      return;
    }
    if (FileHelper.hasPathSeparator(name)) {
      ToastUtils().showToast(l10n.badgeNameInvalidCharacters);
      return;
    }

    final existing = await _findExistingBadge(name);
    if (!mounted) return;
    if (existing != null) {
      final overwrite = await _confirmOverwrite(name, existing);
      if (overwrite == null || !mounted) return;
      if (!overwrite) {
        ToastUtils().showToast(l10n.pleaseEnterNewBadgeName);
        return;
      }
    }

    final saved = await SavedBadgeProvider().saveBadgeData(
      existing ?? name,
      widget.textController.text,
      widget.animationProvider.isEffectActive(FlashEffect()),
      widget.animationProvider.isEffectActive(MarqueeEffect()),
      widget.isInverse,
      widget.speed.getOuterValue(),
      widget.animationProvider.getAnimationIndex() ?? 1,
    );
    if (!mounted) return;
    if (!saved) {
      ToastUtils().showToast(l10n.couldNotSaveBadge);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(existing == null
              ? l10n.badgeSavedSuccessfully
              : l10n.badgeUpdatedSuccessfully)),
    );
    if (existing == null) {
      Navigator.of(context).pop();
    } else {
      GetIt.instance<MainNavigation>()
          .open(AppPage.library, libraryTab: LibraryTab.badges);
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  /// Returns the name of the saved badge that [name] would replace. An exact
  /// match wins over one that differs in upper and lower case.
  Future<String?> _findExistingBadge(String name) async {
    final directory = await getApplicationDocumentsDirectory();
    if (await File('${directory.path}/$name.json').exists()) return name;

    for (final file in directory.listSync().whereType<File>()) {
      final filename = file.path.split(Platform.pathSeparator).last;
      if (!filename.toLowerCase().endsWith('.json')) continue;
      final baseName = filename.substring(0, filename.length - 5);
      if (baseName.trim().toLowerCase() == name.toLowerCase()) return baseName;
    }
    return null;
  }

  /// Returns true to overwrite, false to rename and null if dismissed.
  Future<bool?> _confirmOverwrite(String name, String existing) {
    final isExactMatch = name == existing;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title:
            Text(isExactMatch ? l10n.badgeNameExists : l10n.similarBadgeExists),
        content: Text(isExactMatch
            ? l10n.badgeExistsMessage
            : l10n.similarBadgeExistsMessage(existing)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.rename),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.overwrite),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Closing the dialog during a save would make the save close the screen
    // below it.
    return PopScope(
      canPop: !_isSaving,
      child: Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.small.r),
        ),
        child: Container(
          height: 180.h,
          width: 300.w,
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Expanded(
                flex: 1,
                child: Text(
                  l10n.saveBadge,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                l10n.badgeName,
                style: const TextStyle(
                  fontWeight: FontWeight.w400,
                  color: colorError,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                autofocus: true,
                maxLength: 200,
                decoration: const InputDecoration(
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: colorError),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: colorError, width: 2),
                  ),
                ),
                buildCounter: (context,
                    {required currentLength, required isFocused, maxLength}) {
                  return Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '$currentLength/${maxLength ?? 0}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: colorTextSecondary,
                      ),
                    ),
                  );
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                  TextButton(
                    onPressed: _isSaving ? null : _handleSave,
                    child: Text(l10n.save),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}
