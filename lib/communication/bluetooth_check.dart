import 'dart:io';

import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:get_it/get_it.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:universal_ble/universal_ble.dart';

/// Asks for the permission and turns Bluetooth on where that is possible.
///
/// Returns what the user has to do, or null if Bluetooth can be used.
Future<String?> prepareBluetooth() async {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  if (Platform.isAndroid) {
    final permission = await Permission.bluetoothConnect.request();
    if (!permission.isGranted) return l10n.turnBLEOn;
  }

  if (await _isBluetoothOn()) return null;
  final turnedOn = UniversalBle.availabilityStream
      .firstWhere((state) => state == AvailabilityState.poweredOn);
  // Nobody waits for it if turning on fails.
  turnedOn.ignore();
  try {
    final accepted = await UniversalBle.enableBluetooth();
    // The new state can arrive a moment later.
    if (accepted && !await _isBluetoothOn()) {
      await turnedOn.timeout(const Duration(seconds: 2));
    }
  } catch (e) {
    logger.w('Could not turn on Bluetooth: $e');
  }
  return await _isBluetoothOn() ? null : l10n.turnOnBluetoothMessage;
}

Future<bool> _isBluetoothOn() async =>
    await UniversalBle.getBluetoothAvailabilityState() ==
    AvailabilityState.poweredOn;
