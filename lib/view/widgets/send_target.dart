import 'dart:async';

import 'package:badgemagic/communication/badge_scanner.dart';
import 'package:badgemagic/communication/bluetooth_check.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/badge_scan_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/utils/text_scale.dart';
import 'package:badgemagic/view/widgets/badge_picker.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

String _targetName(AppLocalizations l10n, BadgeScanProvider settings) =>
    switch (settings.sendTarget) {
      SendTarget.ask => l10n.askEveryTime,
      SendTarget.first => l10n.firstBadgeFound,
      SendTarget.badge => _badgeName(l10n, settings.targetBadge!.name),
    };

String _badgeName(AppLocalizations l10n, String name) =>
    name.isEmpty ? l10n.unnamedBadge : name;

/// Shows which badge the send buttons use and lets the user change it.
class SendTargetLine extends StatelessWidget {
  const SendTargetLine({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<BadgeScanProvider>();
    final target = Row(
      children: [
        const Icon(Icons.bluetooth, size: 18, color: colorTextSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: '${l10n.sendTo} ',
              style: const TextStyle(color: colorTextSecondary),
              children: [
                TextSpan(
                  text: _targetName(l10n, settings),
                  style: const TextStyle(
                    color: colorTextStrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    final change = TextButton(
      onPressed: () => showSendTargetSheet(context),
      style: TextButton.styleFrom(foregroundColor: colorPrimary),
      child: Text(l10n.change, semanticsLabel: l10n.changeSendTarget),
    );
    if (usesLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [target, change],
      );
    }
    return Row(children: [Expanded(child: target), change]);
  }
}

/// Lets the user choose which badge the next transfers go to.
Future<void> showSendTargetSheet(BuildContext context) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: colorSurface,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(AppRadius.large.r)),
    ),
    builder: (_) =>
        _SendTargetSheet(settings: context.read<BadgeScanProvider>()),
  );
}

class _SendTargetSheet extends StatefulWidget {
  final BadgeScanProvider settings;

  const _SendTargetSheet({required this.settings});

  @override
  State<_SendTargetSheet> createState() => _SendTargetSheetState();
}

class _SendTargetSheetState extends State<_SendTargetSheet> {
  final l10n = GetIt.instance.get<LocalizationService>().l10n;
  late BadgeScanner _scanner = _createScanner();
  bool _isSearching = true;
  bool _closing = false;
  String? _error;
  Timer? _searchEnd;

  BadgeScanProvider get _settings => widget.settings;

  BadgeScanner _createScanner() => BadgeScanner(
        mode: _settings.mode,
        allowedNames: _settings.getSelectedBadgeNames(),
      );

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _searchEnd?.cancel();
    _scanner.stop();
    super.dispose();
  }

  Future<void> _search() async {
    final scanner = _scanner;
    try {
      final problem = await prepareBluetooth();
      if (!mounted || _closing) return;
      if (problem != null) return _endSearch(problem);
      await scanner.start();
      if (!mounted || _closing) return;
      _searchEnd = Timer(BadgeScanner.searchTime, _endSearch);
    } catch (e) {
      logger.e('Exception during scanning: $e');
      _endSearch(l10n.scanError);
    }
  }

  void _endSearch([String? error]) {
    _scanner.stop();
    if (!mounted) return;
    setState(() {
      _isSearching = false;
      _error = error ?? (_scanner.badges.isEmpty ? l10n.noBadgesNearby : null);
    });
  }

  void _searchAgain() {
    setState(() {
      _scanner = _createScanner();
      _isSearching = true;
      _error = null;
    });
    _search();
  }

  /// Ends the search before the sheet slides out, because a transfer can start
  /// while it does.
  void _onPop(bool didPop) {
    if (!didPop) return;
    _closing = true;
    _searchEnd?.cancel();
    _scanner.stop();
  }

  void _choose(SendTarget target, {String? id, String? name}) {
    // A second tap would close the screen below as well.
    if (_closing) return;
    _settings.setSendTarget(target,
        badge: id == null ? null : (id: id, name: name ?? ''));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, _) => _onPop(didPop),
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_scanner, _settings]),
          builder: (context, _) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(l10n.sendTo, style: _titleStyle(18)),
                ),
                _option(
                  isSelected: _settings.sendTarget == SendTarget.ask,
                  title: l10n.askEveryTime,
                  subtitle: l10n.askEveryTimeHint,
                  onTap: () => _choose(SendTarget.ask),
                ),
                _option(
                  isSelected: _settings.sendTarget == SendTarget.first,
                  title: l10n.firstBadgeFound,
                  subtitle: l10n.firstBadgeFoundHint,
                  onTap: () => _choose(SendTarget.first),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.only(left: 16, right: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(l10n.badgesNearby, style: _titleStyle(14)),
                        if (_isSearching)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                  semanticsLabel: l10n.searchingDeviceBLE,
                                  strokeWidth: 2,
                                  color: indicatorColor),
                            ),
                          )
                        else
                          TextButton(
                            onPressed: _searchAgain,
                            style: TextButton.styleFrom(
                                foregroundColor: colorPrimary),
                            child: Text(l10n.scanAgain),
                          ),
                      ],
                    ),
                  ),
                ),
                ..._badges(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(_error!,
                        style: const TextStyle(color: colorTextSecondary)),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static TextStyle _titleStyle(double size) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: colorTextStrong,
      );

  Iterable<Widget> _badges() sync* {
    final target = _settings.targetBadge;
    final badges = _scanner.badges;
    // The chosen badge stays listed while it is out of reach.
    if (target != null && !badges.any((badge) => badge.deviceId == target.id)) {
      yield _badge(id: target.id, name: target.name);
    }
    for (final badge in badges) {
      yield _badge(
        id: badge.deviceId,
        name: badge.name ?? '',
        signal: SignalStrength(rssi: badge.rssi),
      );
    }
  }

  Widget _badge({required String id, required String name, Widget? signal}) =>
      _option(
        key: ValueKey(id),
        isSelected: _settings.targetBadge?.id == id,
        title: _badgeName(l10n, name),
        // Badges often share one name, so the address tells them apart.
        subtitle: id,
        trailing: signal,
        onTap: () => _choose(SendTarget.badge, id: id, name: name),
      );

  Widget _option({
    Key? key,
    required bool isSelected,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return ListTile(
      key: key,
      selected: isSelected,
      selectedColor: colorTextStrong,
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: isSelected ? colorPrimary : colorNeutralDark,
      ),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 12, color: colorTextMuted)),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
