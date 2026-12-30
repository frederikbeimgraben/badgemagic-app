import 'dart:io';
import 'dart:async';
import 'package:badgemagic/communication/base_ble_state.dart';
import 'package:badgemagic/communication/completed_state.dart';
import 'package:badgemagic/communication/connect_state.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/communication/scan_state.dart';
import 'package:badgemagic/communication/send_state.dart';
import 'package:badgemagic/communication/transfer_cancellation.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:badgemagic/others/custom_transfers/transfers.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';
import 'package:get_it/get_it.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:provider/provider.dart';

import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';

Map<int, Mode> modeValueMap = {
  0: Mode.left,
  1: Mode.right,
  2: Mode.up,
  3: Mode.down,
  4: Mode.fixed,
  5: Mode.animation,
  6: Mode.snowflake,
  7: Mode.picture,
  8: Mode.laser,
  9: Mode.pacman,
  10: Mode.chevronleft,
  11: Mode.diamond,
  12: Mode.brokenhearts,
  13: Mode.cupid,
  14: Mode.feet,
};

Map<int, Speed> speedMap = {
  1: Speed.one,
  2: Speed.two,
  3: Speed.three,
  4: Speed.four,
  5: Speed.five,
  6: Speed.six,
  7: Speed.seven,
  8: Speed.eight,
};

class BadgeMessageProvider {
  FileHelper fileHelper = FileHelper();
  Converters converters = Converters();
  DataTransferManager? deviceManager;

  bool isHardwareUnlocked = false;
  String? savedPin;

  Future<Data> getBadgeData(String text, bool flash, bool marq, Speed speed,
      Mode mode, bool isInverted) async {
    List<String> message = await converters.messageTohex(text, isInverted);
    Data data = Data(messages: [
      Message(
        text: message,
        flash: flash,
        marquee: marq,
        speed: speed,
        mode: mode,
      )
    ]);
    return data;
  }

  Future<Data> generateData(
      String? text,
      bool? flash,
      bool? marq,
      bool? inverted,
      Speed? speed,
      Mode? mode,
      Map<String, dynamic>? jsonData) async {
    if (jsonData != null) {
      return fileHelper.jsonToData(jsonData);
    } else {
      return getBadgeData(text ?? '', flash ?? false, marq ?? false,
          speed ?? Speed.one, mode ?? Mode.left, inverted ?? false);
    }
  }

  Future<CompletedState?> transferData(
    DataTransferManager manager, {
    BuildContext? context,
    TransferCancellation? cancellation,
  }) {
    return _transferToChosenBadges(
      context!,
      cancellation ?? TransferCancellation.current,
      (badge, cancellation) =>
          _sendToBadge(badge, manager, cancellation, context),
    );
  }

  /// Lets the user choose badges, then calls [sendToBadge] for each of them.
  Future<CompletedState?> _transferToChosenBadges(BuildContext context,
      TransferCancellation cancellation, SendToBadge sendToBadge) async {
    BleState? state = ScanState(
      scanSettings: Provider.of<BadgeScanProvider>(context, listen: false),
      cancellation: cancellation,
      sendToBadge: sendToBadge,
    );
    DateTime now = DateTime.now();
    BleState? lastState;

    while (state != null) {
      lastState = state;
      state = await state.process();
      // The dialog may already show the next transfer.
      if (cancellation.isCancelled) return null;
    }

    logger.d("Time to transfer data: ${DateTime.now().difference(now)}");
    logger.d(".......Data transfer completed.......");

    return lastState is CompletedState ? lastState : null;
  }

  Future<CompletedState> _sendToBadge(
      BleDevice badge,
      DataTransferManager manager,
      TransferCancellation cancellation,
      BuildContext context) async {
    deviceManager = manager;
    manager.clearConnectedDevice();
    final result = await ConnectState(
      cancellation: cancellation,
      scanResult: badge,
      manager: manager,
      context: context,
    ).process();
    return result as CompletedState;
  }

  Future<CompletedState> _sendToBadgeWithPin(BleDevice badge, Data data,
      TransferCancellation cancellation, BuildContext context) async {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    const maxAttempts = 3;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      final manager =
          RawDataTransferManager(pin: savedPin ?? '', textData: data);
      final result = await _sendToBadge(badge, manager, cancellation, context);

      if (result.isSuccess) {
        savedPin = manager.pin;
        isHardwareUnlocked = true;
        return result;
      }

      // Without a connection the PIN was not used, so it may still be right.
      if (manager.connectedDevice != null && !cancellation.isCancelled) {
        savedPin = null;
      }
      isHardwareUnlocked = false;

      // Closing the PIN dialog also skips the remaining badges.
      if (manager.cancelledByUser) {
        GetIt.instance<BleDialogController>()
            .update(BleDialogStatus.error, l10n.transferCanceledByUser);
        cancellation.cancel();
      }
      if (cancellation.isCancelled) return result;
      if (attempt < maxAttempts) {
        await Future.delayed(const Duration(milliseconds: 1500));
      }
    }
    return CompletedState(isSuccess: false, message: l10n.transferFailed);
  }

  Future<CompletedState?> checkAndTransfer(
      String? text,
      bool? flash,
      bool? marq,
      bool? isInverted,
      int? speed,
      Mode? mode,
      Map<String, dynamic>? jsonData,
      bool isSavedBadge,
      BuildContext context,
      {TextStyle? textStyle}) async {
    // Taken before the first await, a later transfer has its own token.
    final cancellation = TransferCancellation.current;
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final bleDialogController = GetIt.instance<BleDialogController>();

    if (!isSavedBadge && (text == null || text.isEmpty)) {
      bool isFireworks = false;
      try {
        int fireworksIndex = 19;
        int cycleIndex = 20;
        if (mode == Mode.fixed &&
            modeValueMap.containsKey(fireworksIndex) &&
            modeValueMap[fireworksIndex] == Mode.fixed) {
          isFireworks = true;
        }
        if (mode == Mode.cycle &&
            modeValueMap.containsKey(cycleIndex) &&
            modeValueMap[cycleIndex] == Mode.cycle) {}
      } catch (_) {}
      if (mode != Mode.pacman && !isFireworks) {
        bleDialogController.update(
            BleDialogStatus.error, l10n.pleaseEnterMessage);
        return null;
      }
    }

    if (Platform.isAndroid) {
      PermissionStatus connectStatus = await Permission.bluetoothConnect.status;

      if (!connectStatus.isGranted) {
        connectStatus = await Permission.bluetoothConnect.request();

        if (!connectStatus.isGranted) {
          bleDialogController.update(BleDialogStatus.error, l10n.turnBLEOn);
          return null;
        }
      }
    }

    AvailabilityState adapterState =
        await UniversalBle.getBluetoothAvailabilityState();

    if (adapterState != AvailabilityState.poweredOn) {
      try {
        await UniversalBle.enableBluetooth();
      } catch (e) {
        bleDialogController.update(
            BleDialogStatus.error, l10n.turnOnBluetoothMessage);
      }
      logger.w('Bluetooth is currently disabled/unavailable: $adapterState');
      return null;
    }

    final prefs = await SharedPreferences.getInstance();
    bool usePin = prefs.getBool('secure_connection_pin') ?? false;

    Data data;
    if (jsonData != null) {
      data = fileHelper.jsonToData(jsonData);
    } else {
      data = await generateData(
          text, flash, marq, isInverted, speedMap[speed], mode, jsonData);
    }

    if (!context.mounted) return null;
    if (usePin) {
      return await _transferToChosenBadges(
        context,
        cancellation,
        (badge, cancellation) =>
            _sendToBadgeWithPin(badge, data, cancellation, context),
      );
    }

    return await transferData(DataTransferManager(data),
        context: context, cancellation: cancellation);
  }
}

Future<void> transferFireworksAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferFireworksAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferGifAnimation(BadgeMessageProvider badgeDataProvider,
    List<List<List<bool>>> frames, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferGifAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager),
      frames,
      speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferBeatingHeartsAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferBeatingHeartsAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferEmergencyAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferEmergencyAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferDiagonalAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferDiagonalAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferFishAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferFishAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferEqualizerAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferEqualizerAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferPacmanAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferPacmanAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferChevronAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferChevronAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferDiamondAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferDiamondAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferBrokenHeartsAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferBrokenHeartsAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferFeetAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferFeetAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferCupidAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferCupidAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}

Future<void> transferCycleAnimation(
    BadgeMessageProvider badgeDataProvider, int speedLevel,
    {Future<void> Function(DataTransferManager)? sink,
    bool skipAdapterCheck = false}) async {
  return customTransferCycleAnimation(
      sink ?? (manager) => badgeDataProvider.transferData(manager), speedLevel,
      skipAdapterCheck: skipAdapterCheck);
}
