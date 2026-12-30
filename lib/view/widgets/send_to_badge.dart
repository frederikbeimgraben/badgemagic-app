import 'dart:io' show Platform;

import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/communication/transfer_cancellation.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/usb_transfer_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:badgemagic/view/widgets/transfer_dialog.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _SendMethod { bluetooth, usb }

/// Sends to a badge, the same way from every screen.
///
/// Asks for Bluetooth or USB if USB is turned on in the settings. [usbPayload]
/// creates the bytes to write over USB; [usbPayloadError] is shown if there
/// are none.
///
/// A single Next-Gen badge stays connected, and the nearest editor shows its
/// controls.
Future<void> sendToBadge(
  BuildContext context, {
  required Future<CompletedState?> Function() viaBluetooth,
  required Future<List<int>?> Function() usbPayload,
  required String usbPayloadError,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;

  final supportsUsb = Platform.isAndroid ||
      Platform.isWindows ||
      Platform.isLinux ||
      Platform.isMacOS;
  final usbEnabled = prefs.getBool('usb_transfer_enabled') ?? false;
  final method = supportsUsb && usbEnabled
      ? await _askSendMethod(context)
      : _SendMethod.bluetooth;
  if (method == null || !context.mounted) return;

  if (method == _SendMethod.bluetooth) {
    final editor = context.read<AnimationBadgeProvider>();
    final result = await runWithTransferDialog(context, () async {
      final cancellation = TransferCancellation.current;
      await AnimationBadgeProvider.releaseConnectedBadge();
      return cancellation.isCancelled ? null : await viaBluetooth();
    });
    final badge = result?.connectedBadge;
    if (badge != null) editor.setNgConnected(true, device: badge);
    return;
  }
  final usb = context.read<UsbTransferProvider>();
  await runWithTransferDialog<void>(
      context, () => _transferViaUsb(usb, usbPayload, usbPayloadError));
}

Future<void> _transferViaUsb(
  UsbTransferProvider usb,
  Future<List<int>?> Function() payload,
  String payloadError,
) async {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  final dialogController = GetIt.instance<BleDialogController>();
  final cancellation = TransferCancellation.startNew();

  void fail(String message) {
    if (cancellation.isCancelled) return;
    dialogController.update(BleDialogStatus.error, message);
  }

  final bytes = await payload();
  if (bytes == null || bytes.isEmpty) {
    fail(payloadError);
    return;
  }

  try {
    bool connected = false;
    const int maxAttempts = 40;
    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      if (cancellation.isCancelled) return;
      connected = await usb.connectHid(silent: true);
      if (connected) break;
      if (attempt < maxAttempts - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }

    if (!connected) {
      fail(l10n.noUsbBadgeFound);
      return;
    }

    final success = await usb.writeBytes(
      bytes,
      silent: true,
      isCancelled: () => cancellation.isCancelled,
      onProgress: (progress) => dialogController.update(
        BleDialogStatus.transferring,
        l10n.transferring,
        newProgress: progress,
      ),
    );
    if (cancellation.isCancelled) return;
    if (success) {
      dialogController.update(BleDialogStatus.success, l10n.transferSucceeded);
    } else {
      fail(l10n.usbTransferFailed);
    }
  } catch (e) {
    logger.e('USB transfer failed: $e');
    fail(l10n.usbTransferError);
  }
}

Future<_SendMethod?> _askSendMethod(BuildContext context) {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  return showModalBottomSheet<_SendMethod>(
    context: context,
    backgroundColor: colorSurface,
    showDragHandle: true,
    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(AppRadius.large.r)),
    ),
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.chooseTransferMethod,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: colorTextStrong,
              ),
            ),
            SizedBox(height: 8.h),
            ListTile(
              leading: const Icon(Icons.bluetooth, color: colorPrimary),
              title: const Text('Bluetooth'),
              onTap: () => Navigator.pop(sheetContext, _SendMethod.bluetooth),
            ),
            ListTile(
              leading: const Icon(Icons.usb, color: colorPrimary),
              title: const Text('USB'),
              onTap: () => Navigator.pop(sheetContext, _SendMethod.usb),
            ),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    ),
  );
}
