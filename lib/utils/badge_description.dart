import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';

/// Describes how a saved badge plays, such as "Left, speed 4, flash".
String describeBadge(AppLocalizations l10n, Message message,
        {required bool inverted}) =>
    [
      _modeName(l10n, message.mode),
      l10n.speedLevel(Speed.getIntValue(message.speed)),
      if (message.flash) l10n.flashEffect.toLowerCase(),
      if (message.marquee) l10n.marqueeEffect.toLowerCase(),
      if (inverted) l10n.invertEffect.toLowerCase(),
    ].join(', ');

String _modeName(AppLocalizations l10n, Mode mode) => switch (mode) {
      Mode.left => l10n.animationLeft,
      Mode.right => l10n.animationRight,
      Mode.up => l10n.animationUp,
      Mode.down => l10n.animationDown,
      Mode.fixed => l10n.animationFixed,
      Mode.animation => l10n.animationSplitting,
      Mode.snowflake => l10n.animationSnowflake,
      Mode.picture => l10n.animationPicture,
      Mode.laser => l10n.animationLaser,
      Mode.pacman => l10n.pacman,
      Mode.chevronleft => l10n.chevron,
      Mode.diamond => l10n.diamond,
      Mode.feet => l10n.feet,
      Mode.brokenhearts => l10n.brokenHearts,
      Mode.cupid => l10n.cupid,
      Mode.cycle => l10n.animation,
    };
