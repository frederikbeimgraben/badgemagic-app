import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/providers/badge_slot_provider.dart';
import 'package:badgemagic/view/widgets/save_badge_card.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class BadgeListView extends StatefulWidget {
  final List<MapEntry<String, Map<String, dynamic>>> badges;
  final Future<void> Function(MapEntry<String, Map<String, dynamic>>)
      refreshBadgesCallback;

  const BadgeListView({
    super.key,
    required this.badges,
    required this.refreshBadgesCallback,
  });

  @override
  State<BadgeListView> createState() => _BadgeListViewState();
}

class _BadgeListViewState extends State<BadgeListView> {
  /// The one badge whose preview moves.
  String? _playing;

  void _toggleSelection(BadgeSlotProvider slots, String key) {
    if (!slots.isSelected(key) && !slots.canSelectMore) {
      final l10n = GetIt.instance.get<LocalizationService>().l10n;
      ToastUtils()
          .showToast(l10n.selectionLimit(BadgeSlotProvider.maxSelectedBadges));
      return;
    }
    // A preview cannot be stopped while badges are selected.
    _playing = null;
    slots.toggleSelection(key);
  }

  @override
  Widget build(BuildContext context) {
    final savedBadges = widget.badges
        .where((entry) => entry.key != 'badge_original_texts.json')
        .toList();
    return Consumer<BadgeSlotProvider>(
      builder: (context, slots, _) => ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: savedBadges.length,
        itemBuilder: (context, index) {
          final badge = savedBadges[index];
          final isPlaying = _playing == badge.key;
          return SaveBadgeCard(
            key: ValueKey(badge.key),
            badgeData: badge,
            refreshBadgesCallback: widget.refreshBadgesCallback,
            isPlaying: isPlaying,
            isSelected: slots.isSelected(badge.key),
            isSelecting: slots.selectedBadges.isNotEmpty,
            onTogglePlay: () =>
                setState(() => _playing = isPlaying ? null : badge.key),
            onToggleSelection: () => _toggleSelection(slots, badge.key),
          );
        },
      ),
    );
  }
}
