import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum BadgeScanMode { any, specific }

/// Which badge a transfer goes to.
enum SendTarget {
  /// The user chooses one or several badges for every transfer.
  ask,

  /// The first badge that answers.
  first,

  /// Always the same badge.
  badge,
}

class BadgeScanProvider with ChangeNotifier {
  BadgeScanMode _mode = BadgeScanMode.any;
  List<String> _badgeNames = ['lsled', 'vblab'];
  Set<int> _selectedIndices = {};
  SendTarget _sendTarget = SendTarget.ask;
  ({String id, String name})? _targetBadge;
  bool _isLoaded = false;
  bool _isStreamingEnabled = false;

  BadgeScanMode get mode => _mode;
  List<String> get badgeNames => List.unmodifiable(_badgeNames);
  Set<int> get selectedIndices => Set.unmodifiable(_selectedIndices);
  SendTarget get sendTarget => _sendTarget;

  /// The badge that every transfer goes to, for [SendTarget.badge].
  ({String id, String name})? get targetBadge => _targetBadge;
  bool get isLoaded => _isLoaded;
  bool get isStreamingEnabled => _isStreamingEnabled;

  BadgeScanProvider() {
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();

    final modeIndex = prefs.getInt('badge_scan_mode');
    if (modeIndex != null) {
      _mode = BadgeScanMode.values[modeIndex];
    }

    _isStreamingEnabled = prefs.getBool('badge_streaming_mode') ?? false;

    final storedNames = prefs.getStringList('badge_names');
    if (storedNames != null) {
      _badgeNames = storedNames;
    }

    final targetId = prefs.getString('send_target_id');
    if (targetId != null) {
      _targetBadge =
          (id: targetId, name: prefs.getString('send_target_name') ?? '');
    }
    final target =
        SendTarget.values.asNameMap()[prefs.getString('send_target')];
    // Without its badge the target would not lead anywhere.
    if (target != null &&
        (target == SendTarget.badge) == (_targetBadge != null)) {
      _sendTarget = target;
    } else {
      _targetBadge = null;
    }

    _isLoaded = true;
    notifyListeners();
  }

  Future<void> _saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('badge_scan_mode', _mode.index);
    await prefs.setStringList('badge_names', _badgeNames);
    await prefs.setBool('badge_streaming_mode', _isStreamingEnabled);
  }

  void setMode(BadgeScanMode mode) {
    _mode = mode;
    _saveToPrefs();
    notifyListeners();
  }

  /// Sets where transfers go. [badge] is needed for [SendTarget.badge] only.
  Future<void> setSendTarget(SendTarget target,
      {({String id, String name})? badge}) async {
    assert((target == SendTarget.badge) == (badge != null));
    _sendTarget = target;
    _targetBadge = badge;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (badge == null) {
      await prefs.remove('send_target_id');
      await prefs.remove('send_target_name');
    } else {
      await prefs.setString('send_target_id', badge.id);
      await prefs.setString('send_target_name', badge.name);
    }
    await prefs.setString('send_target', target.name);
  }

  /// Shows the new name of the badge [id] if transfers go to it.
  void renameTargetBadge(String id, String name) {
    if (_targetBadge?.id == id) {
      setSendTarget(SendTarget.badge, badge: (id: id, name: name));
    }
  }

  void setBadgeNames(List<String> names) {
    final seen = <String>{};
    _badgeNames = names.map((name) => name.trim()).where((name) {
      if (name.isEmpty) return false;
      final lower = name.toLowerCase();
      if (seen.contains(lower)) return false;
      seen.add(lower);
      return true;
    }).toList();
    _selectedIndices.clear();
    _saveToPrefs();
    notifyListeners();
  }

  void setStreamingEnabled(bool enabled) {
    _isStreamingEnabled = enabled;
    _saveToPrefs();
    notifyListeners();
  }

  void addBadgeName(String name) {
    if (name.trim().isEmpty) return;
    final cleanedName = name.trim();
    if (cleanedName.isEmpty) return;

    bool alreadyExists = _badgeNames.any((existingName) =>
        existingName.toLowerCase() == cleanedName.toLowerCase());
    if (alreadyExists) return;
    _badgeNames.add(name.trim());
    _saveToPrefs();
    notifyListeners();
  }

  void removeBadgeNameAt(int index) {
    if (index < 0 || index >= _badgeNames.length) return;
    _badgeNames.removeAt(index);

    _selectedIndices.removeWhere((i) => i == index);
    _selectedIndices =
        _selectedIndices.map((i) => i > index ? i - 1 : i).toSet();

    _saveToPrefs();
    notifyListeners();
  }

  void updateBadgeName(int index, String newName) {
    if (index < 0 || index >= _badgeNames.length) return;

    final cleanedName = newName.trim();
    if (cleanedName.isEmpty) return;

    bool alreadyExists = _badgeNames.asMap().entries.any((entry) =>
        entry.key != index &&
        entry.value.toLowerCase() == cleanedName.toLowerCase());

    if (alreadyExists) return;
    _badgeNames[index] = newName.trim();
    _saveToPrefs();
    notifyListeners();
  }

  void toggleSelection(int index) {
    if (index < 0 || index >= _badgeNames.length) return;

    if (_selectedIndices.contains(index)) {
      _selectedIndices.remove(index);
    } else {
      _selectedIndices.add(index);
    }
    notifyListeners();
  }

  bool isSelected(int index) {
    return _selectedIndices.contains(index);
  }

  void clearSelection() {
    _selectedIndices.clear();
    notifyListeners();
  }

  void selectAll() {
    _selectedIndices =
        Set.from(List.generate(_badgeNames.length, (index) => index));
    notifyListeners();
  }

  void removeSelectedDevices() {
    if (_selectedIndices.isEmpty) return;

    final sortedIndices = _selectedIndices.toList()
      ..sort((a, b) => b.compareTo(a));

    for (final index in sortedIndices) {
      if (index < _badgeNames.length) {
        _badgeNames.removeAt(index);
      }
    }

    _selectedIndices.clear();
    _saveToPrefs();
    notifyListeners();
  }

  List<String> getSelectedBadgeNames() {
    return _badgeNames;
  }
}
