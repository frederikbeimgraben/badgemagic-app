import 'dart:async';

import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:get_it/get_it.dart';
import 'package:universal_ble/universal_ble.dart';

import 'package:badgemagic/communication/badge_scanner.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'ble_progress_dialog.dart';

class BleDialogController {
  AppLocalizations get l10n => GetIt.instance.get<LocalizationService>().l10n;

  final ValueNotifier<BleDialogStatus> status =
      ValueNotifier(BleDialogStatus.searching);
  final ValueNotifier<double> progress = ValueNotifier(0.0);
  late final ValueNotifier<String> message =
      ValueNotifier(l10n.searchingDeviceBLE);

  /// Which of several badges is being sent to, or null for a single badge.
  final ValueNotifier<String?> step = ValueNotifier(null);

  BadgeScanner? _scanner;
  Completer<List<BleDevice>>? _choice;

  /// The badges on offer while the status is [BleDialogStatus.choosing].
  BadgeScanner? get scanner => _scanner;

  /// Shows the badges of [scanner] and completes with the ones the user chose.
  Future<List<BleDevice>> chooseBadges(BadgeScanner scanner) {
    final choice = Completer<List<BleDevice>>();
    _scanner = scanner;
    _choice = choice;
    update(BleDialogStatus.choosing, l10n.chooseBadges);
    return choice.future;
  }

  void confirmBadges(List<BleDevice> badges) {
    final choice = _choice;
    if (choice != null && !choice.isCompleted) choice.complete(badges);
  }

  void update(BleDialogStatus newStatus, String newMessage,
      {double newProgress = 0.0}) {
    status.value = newStatus;
    message.value = newMessage;
    progress.value = newProgress;
  }
}
