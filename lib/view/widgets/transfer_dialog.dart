import 'package:badgemagic/communication/connect_state.dart';
import 'package:badgemagic/communication/transfer_cancellation.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/widgets/badge_picker.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

/// The transfer whose dialog is open.
TransferCancellation? _openTransfer;

void _markClosed(TransferCancellation transfer) {
  if (identical(_openTransfer, transfer)) _openTransfer = null;
}

/// Shows a small dialog while [transfer] runs.
///
/// It closes by itself on success, followed by a short message, and stays open
/// on an error until the user closes it. Does nothing if it is already open.
Future<T?> runWithTransferDialog<T>(
    BuildContext context, Future<T?> Function() transfer) async {
  if (_openTransfer != null) return null;
  final cancellation = TransferCancellation.startNew();
  _openTransfer = cancellation;
  final controller = GetIt.instance<BleDialogController>();
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  controller.update(BleDialogStatus.searching, l10n.searchingDeviceBLE);
  controller.step.value = null;

  try {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _TransferDialog(controller: controller, transfer: cancellation),
    ).whenComplete(() => _markClosed(cancellation));
  } catch (_) {
    _markClosed(cancellation);
    rethrow;
  }

  try {
    return await transfer();
  } catch (error) {
    logger.e('Transfer failed: $error');
    controller.update(BleDialogStatus.error, l10n.unknownError);
    return null;
  }
}

class _TransferDialog extends StatefulWidget {
  final BleDialogController controller;
  final TransferCancellation transfer;

  const _TransferDialog({required this.controller, required this.transfer});

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;

  final Set<String> _selectedBadges = {};

  BleDialogController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    controller.status.addListener(_closeOnSuccess);
  }

  @override
  void dispose() {
    controller.status.removeListener(_closeOnSuccess);
    _markClosed(widget.transfer);
    super.dispose();
  }

  void _closeOnSuccess() {
    if (controller.status.value != BleDialogStatus.success) return;
    controller.status.removeListener(_closeOnSuccess);
    final route = ModalRoute.of(context);
    // Already closed with Cancel, only its exit animation is still running.
    if (route == null || !route.isActive) return;
    // Another dialog may have opened on top, so close only this one.
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).removeRoute(route);
    }
    ToastUtils().showToast(l10n.transferSucceeded);
  }

  void _toggleBadge(String deviceId) {
    setState(() {
      if (!_selectedBadges.remove(deviceId)) _selectedBadges.add(deviceId);
    });
  }

  void _confirmBadges() {
    controller.confirmBadges([
      for (final badge in controller.scanner!.badges)
        if (_selectedBadges.contains(badge.deviceId)) badge,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          controller.status,
          controller.progress,
          controller.message,
          controller.step,
        ]),
        builder: (context, _) {
          final failed = controller.status.value == BleDialogStatus.error;
          final choosing = controller.status.value == BleDialogStatus.choosing;
          final step = controller.step.value;
          final labels = MaterialLocalizations.of(context);
          return AlertDialog(
            backgroundColor: colorSurface,
            surfaceTintColor: colorTransparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.large.r)),
            contentPadding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 8.h),
            actionsPadding: EdgeInsets.only(bottom: 8.h),
            content: choosing
                ? BadgePicker(
                    scanner: controller.scanner!,
                    selected: _selectedBadges,
                    onToggle: _toggleBadge,
                  )
                : SizedBox(
                    width: 180.w,
                    child: SingleChildScrollView(
                        child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (failed) ...[
                          const Icon(Icons.error_outline_rounded,
                              size: 36, color: colorError),
                          SizedBox(height: 12.h),
                        ],
                        Text(
                          failed ? controller.message.value : l10n.transferring,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: colorTextStrong,
                          ),
                        ),
                        if (!failed) ...[
                          if (step != null) ...[
                            SizedBox(height: 4.h),
                            Text(step, style: TextStyle(fontSize: 12.sp)),
                          ],
                          SizedBox(height: 16.h),
                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppRadius.small.r),
                            child: LinearProgressIndicator(
                              value: controller.status.value ==
                                      BleDialogStatus.transferring
                                  ? controller.progress.value
                                  : null,
                              backgroundColor: colorSurfaceMuted,
                              color: indicatorColor,
                              minHeight: 6.h,
                            ),
                          ),
                        ],
                      ],
                    )),
                  ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colorOnSurface,
                  textStyle:
                      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  ConnectState.stopAllBleOperations();
                  Navigator.of(context).pop();
                },
                child: Text(
                    failed ? labels.okButtonLabel : labels.cancelButtonLabel),
              ),
              if (choosing)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: colorPrimary,
                    textStyle:
                        TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
                  ),
                  onPressed: _selectedBadges.isEmpty ? null : _confirmBadges,
                  child: Text(l10n.transferButton),
                ),
            ],
          );
        },
      ),
    );
  }
}
