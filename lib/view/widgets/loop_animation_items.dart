import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Tiles of the loop animations. The index is the key in `animationMap`.
List<({int index, IconData icon, String label})> loopAnimationItems(
        AppLocalizations l10n) =>
    [
      (index: 22, icon: Icons.monitor_heart, label: l10n.heartbeat),
      (index: 23, icon: Icons.auto_awesome, label: l10n.starfield),
      (index: 24, icon: Icons.local_fire_department, label: l10n.fire),
      (index: 25, icon: Icons.biotech, label: l10n.dna),
      (index: 26, icon: Icons.gesture, label: l10n.snake),
      (index: 27, icon: Icons.sports_tennis, label: l10n.pong),
      (index: 28, icon: Icons.terminal, label: l10n.digitalRain),
      (index: 29, icon: Icons.battery_charging_full, label: l10n.charging),
    ];
