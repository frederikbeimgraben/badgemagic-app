import 'package:flutter/foundation.dart';

/// The firmware update that was found and how far it is written to the badge.
///
/// Lives outside of the settings, because writing goes on while another page
/// is open.
class FirmwareFlashState extends ChangeNotifier {
  Map<String, dynamic>? _availableUpdate;
  Map<String, dynamic>? get availableUpdate => _availableUpdate;

  bool _isFlashing = false;
  bool get isFlashing => _isFlashing;

  String _status = '';
  String get status => _status;

  double? _progress;

  /// The written share, or null while it is unknown.
  double? get progress => _progress;

  /// Whether the settings should scroll to the update now or when they open next.
  bool showUpdate = false;

  void requestShowUpdate() {
    showUpdate = true;
    notifyListeners();
  }

  void setAvailableUpdate(Map<String, dynamic>? update) {
    _availableUpdate = update;
    notifyListeners();
  }

  /// Marks the start of flashing, or its next step or share.
  void report(String status, {double? progress}) {
    _isFlashing = true;
    _status = status;
    _progress = progress;
    notifyListeners();
  }

  void finish() {
    _isFlashing = false;
    _status = '';
    _progress = null;
    notifyListeners();
  }
}
