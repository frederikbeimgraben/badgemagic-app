import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:get_it/get_it.dart';
import 'package:universal_ble/universal_ble.dart';

import 'base_ble_state.dart';
import 'transfer_cancellation.dart';

typedef SendToBadge = Future<CompletedState> Function(
    BleDevice badge, TransferCancellation cancellation);

/// Sends to the chosen badges one after the other.
///
/// A badge that fails does not keep the remaining ones from being tried.
class SendState extends NormalBleState {
  final List<BleDevice> badges;
  final TransferCancellation cancellation;
  final SendToBadge sendToBadge;
  final bleDialogController = GetIt.instance<BleDialogController>();
  final l10n = GetIt.instance.get<LocalizationService>().l10n;

  SendState({
    required this.badges,
    required this.cancellation,
    required this.sendToBadge,
  });

  @override
  Future<BleState?> processState() async {
    if (badges.length == 1) {
      bleDialogController.update(BleDialogStatus.connecting, l10n.deviceFound);
      return sendToBadge(badges.single, cancellation);
    }

    final failed = <BleDevice>[];
    for (final (index, badge) in badges.indexed) {
      bleDialogController.update(BleDialogStatus.connecting, l10n.deviceFound);
      bleDialogController.step.value =
          l10n.badgeOfTotal((index + 1).toString(), badges.length.toString());

      final result = await sendToBadge(badge, cancellation);
      // Next-Gen badges stay connected for commands, which the app supports
      // for one badge at a time only.
      if (result.connectedBadge != null) await _disconnect(badge);
      if (cancellation.isCancelled) return result;
      if (!result.isSuccess) failed.add(badge);
    }

    if (failed.isEmpty) {
      return CompletedState(isSuccess: true, message: l10n.transferSucceeded);
    }
    return CompletedState(
      isSuccess: false,
      message: l10n.transferFailedForBadges(failed.map(_describe).join('\n')),
    );
  }

  /// Badges often share one name, so the name alone does not tell them apart.
  String _describe(BleDevice badge) {
    final name = badge.name ?? '';
    return name.isEmpty ? badge.deviceId : '$name (${badge.deviceId})';
  }

  Future<void> _disconnect(BleDevice badge) async {
    try {
      await UniversalBle.disconnect(badge.deviceId);
    } catch (e) {
      logger.w('Could not disconnect ${badge.deviceId}: $e');
    }
  }
}
