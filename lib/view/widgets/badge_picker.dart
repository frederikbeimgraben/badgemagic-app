import 'package:badgemagic/communication/badge_scanner.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:universal_ble/universal_ble.dart';

/// Lists the badges that [scanner] finds, for use inside a dialog.
class BadgePicker extends StatelessWidget {
  final BadgeScanner scanner;

  /// The device ids of the selected badges.
  final Set<String> selected;

  /// Called with the device id of the badge that was tapped.
  final ValueChanged<String> onToggle;

  /// Whether more than one badge can be selected.
  final bool multiple;

  const BadgePicker({
    super.key,
    required this.scanner,
    required this.selected,
    required this.onToggle,
    this.multiple = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              multiple ? l10n.chooseBadges : l10n.chooseBadge,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colorTextStrong,
              ),
            ),
            const SizedBox(height: 12),
            // More badges can still show up while the list is open.
            const LinearProgressIndicator(
              backgroundColor: colorSurfaceMuted,
              color: indicatorColor,
              minHeight: 2,
            ),
            Flexible(
              child: SingleChildScrollView(
                child: ListenableBuilder(
                  listenable: scanner,
                  builder: (context, _) => Column(
                    children: [
                      for (final badge in scanner.badges)
                        _buildBadge(badge, l10n.unnamedBadge),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(BleDevice badge, String unnamedLabel) {
    final name = badge.name ?? '';
    return CheckboxListTile(
      key: ValueKey(badge.deviceId),
      value: selected.contains(badge.deviceId),
      onChanged: (_) => onToggle(badge.deviceId),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      activeColor: colorPrimary,
      checkboxShape: multiple ? null : const CircleBorder(),
      title: Text(name.isEmpty ? unnamedLabel : name,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      // Badges often share one name, so the address tells them apart.
      subtitle: Text(badge.deviceId,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: colorTextMuted)),
      secondary: SignalStrength(rssi: badge.rssi),
    );
  }
}

class SignalStrength extends StatelessWidget {
  final int? rssi;

  const SignalStrength({super.key, required this.rssi});

  @override
  Widget build(BuildContext context) {
    final rssi = this.rssi;
    if (rssi == null) return const SizedBox.shrink();
    return Tooltip(
      message: '$rssi dBm',
      child: Icon(
        rssi >= -60
            ? Icons.signal_cellular_alt
            : rssi >= -80
                ? Icons.signal_cellular_alt_2_bar
                : Icons.signal_cellular_alt_1_bar,
        color: colorNeutralDark,
      ),
    );
  }
}

/// Searches for badges and lets the user choose exactly one.
///
/// Returns null when the user cancels or no badge is found.
Future<BleDevice?> showBadgePickerDialog(
  BuildContext context, {
  required BadgeScanMode mode,
  required List<String> allowedNames,
}) {
  return showDialog<BleDevice>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BadgePickerDialog(mode: mode, allowedNames: allowedNames),
  );
}

class _BadgePickerDialog extends StatefulWidget {
  final BadgeScanMode mode;
  final List<String> allowedNames;

  const _BadgePickerDialog({required this.mode, required this.allowedNames});

  @override
  State<_BadgePickerDialog> createState() => _BadgePickerDialogState();
}

class _BadgePickerDialogState extends State<_BadgePickerDialog> {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  late final BadgeScanner _scanner =
      BadgeScanner(mode: widget.mode, allowedNames: widget.allowedNames);
  String? _selected;
  bool _closing = false;
  bool _found = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _scanner.stop();
    super.dispose();
  }

  Future<void> _search() async {
    String? error;
    try {
      await _scanner.start();
      if (!await _scanner.waitForBadge()) error = l10n.badgeNotFoundRetry;
    } catch (e) {
      logger.e('Exception during scanning: $e');
      error = l10n.scanError;
    }
    if (error != null) await _scanner.stop();
    if (!mounted) return;
    setState(() {
      _found = error == null;
      _error = error;
    });
  }

  Future<void> _confirm() async {
    // A second tap would close the screen below as well.
    setState(() => _closing = true);
    final badge =
        _scanner.badges.firstWhere((badge) => badge.deviceId == _selected);
    // The scan has to end before the caller connects.
    await _scanner.stop();
    if (mounted) Navigator.of(context).pop(badge);
  }

  @override
  Widget build(BuildContext context) {
    final labels = MaterialLocalizations.of(context);
    return PopScope(
        canPop: !_closing,
        child: AlertDialog(
          backgroundColor: colorSurface,
          surfaceTintColor: colorTransparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.large)),
          content: _found
              ? BadgePicker(
                  scanner: _scanner,
                  selected: {if (_selected != null) _selected!},
                  onToggle: (deviceId) => setState(() => _selected = deviceId),
                  multiple: false,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error == null)
                      const CircularProgressIndicator(color: indicatorColor)
                    else
                      const Icon(Icons.error_outline_rounded,
                          size: 36, color: colorError),
                    const SizedBox(height: 16),
                    Text(_error ?? l10n.searchingDeviceBLE,
                        textAlign: TextAlign.center),
                  ],
                ),
          actions: [
            TextButton(
              onPressed: _closing ? null : () => Navigator.of(context).pop(),
              child: Text(_error == null
                  ? labels.cancelButtonLabel
                  : labels.okButtonLabel),
            ),
            if (_found)
              TextButton(
                onPressed: _selected == null || _closing ? null : _confirm,
                child: Text(labels.continueButtonLabel),
              ),
          ],
        ));
  }
}
