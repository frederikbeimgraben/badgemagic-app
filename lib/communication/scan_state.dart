import 'dart:async';

import 'package:badgemagic/communication/badge_scanner.dart';
import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/communication/send_state.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:get_it/get_it.dart';
import 'package:universal_ble/universal_ble.dart';

import 'base_ble_state.dart';
import 'transfer_cancellation.dart';

/// Searches for the badges to send to, and asks the user which ones to take
/// unless a target was chosen before.
class ScanState extends NormalBleState {
  final BadgeScanProvider scanSettings;
  final TransferCancellation cancellation;
  final SendToBadge sendToBadge;
  final bleDialogController = GetIt.instance<BleDialogController>();
  final l10n = GetIt.instance.get<LocalizationService>().l10n;

  ScanState({
    required this.scanSettings,
    required this.cancellation,
    required this.sendToBadge,
  });

  @override
  Future<BleState?> processState() async {
    if (cancellation.isCancelled) return null;
    bleDialogController.update(
        BleDialogStatus.searching, l10n.searchingDeviceBLE);
    final target = scanSettings.targetBadge;
    final scanner = BadgeScanner(
      mode: scanSettings.mode,
      allowedNames: scanSettings.getSelectedBadgeNames(),
      onlyDeviceId: target?.id,
    );

    try {
      await scanner.start();
      final found = await Future.any([
        scanner.waitForBadge(),
        cancellation.whenCancelled.then((_) => false),
      ]);
      if (cancellation.isCancelled) return null;
      if (!found) {
        return CompletedState(
            isSuccess: false,
            message: target == null
                ? l10n.badgeNotFoundRetry
                : l10n.targetBadgeNotFound(
                    target.name.isEmpty ? target.id : target.name));
      }

      final badges = scanSettings.sendTarget == SendTarget.ask
          ? await Future.any([
              bleDialogController.chooseBadges(scanner),
              cancellation.whenCancelled.then((_) => <BleDevice>[]),
            ])
          : [scanner.badges.first];
      if (cancellation.isCancelled || badges.isEmpty) return null;

      for (final badge in badges) {
        scanSettings.addBadgeName((badge.name ?? '').toLowerCase());
      }
      return SendState(
        badges: badges,
        cancellation: cancellation,
        sendToBadge: sendToBadge,
      );
    } catch (e) {
      logger.e('Exception during scanning: $e');
      throw Exception(l10n.scanError);
    } finally {
      await scanner.stop();
    }
  }
}
