import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/data_to_bytearray_converter.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/badge_slot_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/utils/badge_description.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/widgets/badge_delete_dialog.dart';
import 'package:badgemagic/view/widgets/qr_share_dialog.dart';
import 'package:badgemagic/view/widgets/rename_badge_dialog.dart';
import 'package:badgemagic/view/widgets/saved_badge_preview.dart';
import 'package:badgemagic/view/widgets/send_to_badge.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum _BadgeAction { play, edit, rename, select, shareFile, shareQr, delete }

/// Sends the messages in [data] as they were saved.
Future<void> sendSavedBadge(BuildContext context, Map<String, dynamic> data) {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  return sendToBadge(
    context,
    viaBluetooth: () => BadgeMessageProvider().checkAndTransfer(
        null, null, null, null, null, null, data, true, context),
    usbPayload: () async {
      final chunks =
          DataToByteArrayConverter().convert(FileHelper().jsonToData(data));
      return [for (final chunk in chunks) ...chunk];
    },
    usbPayloadError: l10n.usbTransferFailed,
  );
}

class SaveBadgeCard extends StatelessWidget {
  final MapEntry<String, Map<String, dynamic>> badgeData;
  final Future<void> Function(MapEntry<String, Map<String, dynamic>>)
      refreshBadgesCallback;
  final bool isPlaying;
  final bool isSelected;

  /// Whether badges are being selected, so that a tap only selects.
  final bool isSelecting;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleSelection;

  const SaveBadgeCard({
    super.key,
    required this.badgeData,
    required this.refreshBadgesCallback,
    required this.isPlaying,
    required this.isSelected,
    required this.isSelecting,
    required this.onTogglePlay,
    required this.onToggleSelection,
  });

  String get _name => badgeData.key.endsWith('.json')
      ? badgeData.key.substring(0, badgeData.key.length - 5)
      : badgeData.key;

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final radius = BorderRadius.circular(AppRadius.medium.r);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
          child: Semantics(
            selected: isSelecting ? isSelected : null,
            child: Material(
              color: isSelected ? colorSurfaceMuted : colorSurface,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: isSelected
                    ? const BorderSide(color: colorPrimary, width: 2)
                    : const BorderSide(color: colorBorder),
              ),
              child: InkWell(
                borderRadius: radius,
                onTap: isSelecting ? onToggleSelection : null,
                onLongPress: onToggleSelection,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      _buildPreview(l10n.playPreview),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(child: _buildLabels(context)),
                          if (isSelecting)
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Icon(
                                isSelected
                                    ? Icons.check_circle
                                    : Icons.circle_outlined,
                                color: isSelected
                                    ? colorPrimary
                                    : colorTextSecondary,
                              ),
                            )
                          else ...[
                            FilledButton.tonal(
                              onPressed: () =>
                                  sendSavedBadge(context, badgeData.value),
                              style: FilledButton.styleFrom(
                                backgroundColor: colorSurfaceMuted,
                                foregroundColor: colorPrimaryDark,
                                shape: RoundedRectangleBorder(
                                    borderRadius: radius),
                              ),
                              child: Text(l10n.send),
                            ),
                            _buildMenu(context),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreview(String playLabel) {
    final preview = SavedBadgePreview(
      badge: badgeData.value,
      isPlaying: isPlaying,
    );
    if (isSelecting) return preview;
    return Semantics(
      button: true,
      label: playLabel,
      child: GestureDetector(onTap: onTogglePlay, child: preview),
    );
  }

  Widget _buildLabels(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final message = FileHelper().jsonToData(badgeData.value).messages.first;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          Text(
            describeBadge(l10n, message,
                inverted: badgeData.value['messages'][0]['invert'] == true),
            style: const TextStyle(color: colorTextSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    PopupMenuItem<_BadgeAction> item(
            _BadgeAction action, IconData icon, String label,
            {Color color = colorTextStrong}) =>
        PopupMenuItem(
          value: action,
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Flexible(child: Text(label, style: TextStyle(color: color))),
            ],
          ),
        );
    return PopupMenuButton<_BadgeAction>(
      icon: const Icon(Icons.more_vert, color: colorTextStrong),
      onSelected: (action) => _onAction(context, action),
      itemBuilder: (_) => [
        item(_BadgeAction.play, Icons.play_arrow, l10n.playPreview),
        item(_BadgeAction.edit, Icons.edit, l10n.editBadge),
        item(_BadgeAction.rename, Icons.drive_file_rename_outline, l10n.rename),
        item(_BadgeAction.select, Icons.check_circle_outline, l10n.select),
        item(_BadgeAction.shareFile, Icons.insert_drive_file, l10n.shareAsFile),
        item(_BadgeAction.shareQr, Icons.qr_code, l10n.shareViaQrCode),
        item(_BadgeAction.delete, Icons.delete, l10n.delete,
            color: colorPrimary),
      ],
    );
  }

  void _onAction(BuildContext context, _BadgeAction action) {
    switch (action) {
      case _BadgeAction.play:
        onTogglePlay();
      case _BadgeAction.edit:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HomeScreen(savedBadgeFilename: badgeData.key),
          ),
        );
      case _BadgeAction.rename:
        _rename(context);
      case _BadgeAction.select:
        onToggleSelection();
      case _BadgeAction.shareFile:
        FileHelper().shareBadgeData(badgeData.key);
      case _BadgeAction.shareQr:
        showBadgeQrDialog(context, badgeData.value, _name);
      case _BadgeAction.delete:
        _delete(context);
    }
  }

  void _rename(BuildContext context) {
    final slots = context.read<BadgeSlotProvider>();
    showDialog<void>(
      context: context,
      builder: (_) => RenameBadgeDialog(
        currentFilename: badgeData.key,
        badgeData: badgeData,
        refreshBadgesCallback: (renamedBadge) {
          slots.renameSelection(badgeData.key, renamedBadge.key);
          return refreshBadgesCallback(renamedBadge);
        },
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteBadgeDialog(),
    );
    if (confirmed != true) return;
    await FileHelper().deleteFile(badgeData.key);
    ToastUtils().showToast(l10n.badgeDeletedSuccessfully);
    await refreshBadgesCallback(badgeData);
  }
}
