import 'dart:async';

import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/globals.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

/// Searches for badges and collects every badge that matches the scan settings.
///
/// Keeps searching until [stop] is called, so that badges which show up late
/// are listed too.
class BadgeScanner extends ChangeNotifier {
  static const Duration searchTime = Duration(seconds: 15);

  final BadgeScanMode mode;
  final Set<String> _allowedNames;

  /// Finds only this badge, whatever its name is.
  final String? onlyDeviceId;
  final Map<String, BleDevice> _badges = {};
  final Completer<bool> _firstBadge = Completer<bool>();
  StreamSubscription<BleDevice>? _subscription;
  bool _isScanning = false;
  bool _isStopped = false;

  BadgeScanner({
    required this.mode,
    required List<String> allowedNames,
    this.onlyDeviceId,
  }) : _allowedNames = allowedNames
            .map((name) => name.trim().toLowerCase())
            .where((name) => name.isNotEmpty)
            .toSet() {
    // An error can arrive before anyone waits for the first badge.
    _firstBadge.future.ignore();
  }

  /// The badges in the order they were found, so that rows never swap places
  /// under the finger of the user.
  List<BleDevice> get badges => List.unmodifiable(_badges.values);

  Future<void> start() async {
    await UniversalBle.stopScan();
    if (_isStopped) return;
    _subscription =
        UniversalBle.scanStream.listen(_onDevice, onError: _onError);
    _isScanning = true;
    await UniversalBle.startScan(
      scanFilter: ScanFilter(withServices: [serviceUuid]),
    );
  }

  /// Completes with whether a badge was found within [searchTime].
  Future<bool> waitForBadge() =>
      _firstBadge.future.timeout(searchTime, onTimeout: () => false);

  Future<void> stop() async {
    _isStopped = true;
    final subscription = _subscription;
    _subscription = null;
    if (!_firstBadge.isCompleted) _firstBadge.complete(false);
    // All scanners share one scan, so a late or second stop would end the
    // scan of the next one.
    final wasScanning = _isScanning;
    _isScanning = false;
    await subscription?.cancel();
    if (!wasScanning) return;
    try {
      await UniversalBle.stopScan();
    } catch (e) {
      logger.w('Could not stop the scan: $e');
    }
  }

  void _onDevice(BleDevice device) {
    if (_subscription == null) return;
    final known = _badges[device.deviceId];
    if (known == null && !_matches(device)) return;

    // Later advertisements can leave out the name.
    if (known != null && (device.name ?? '').isEmpty) {
      device.name = known.name;
    }
    _badges[device.deviceId] = device;
    if (!_firstBadge.isCompleted) _firstBadge.complete(true);

    if (known?.name != device.name || known?.rssi != device.rssi) {
      notifyListeners();
    }
  }

  void _onError(Object error) {
    logger.e('Scan error: $error');
    if (!_firstBadge.isCompleted) _firstBadge.completeError(error);
  }

  bool _matches(BleDevice device) {
    if (!device.services.contains(serviceUuid)) return false;
    if (onlyDeviceId != null) return device.deviceId == onlyDeviceId;
    return mode == BadgeScanMode.any ||
        _allowedNames.contains((device.name ?? '').trim().toLowerCase());
  }
}
