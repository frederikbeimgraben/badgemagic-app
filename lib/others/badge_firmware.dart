import 'package:badgemagic/others/app_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The firmware of a badge, which decides how fast it plays.
enum BadgeFirmware {
  /// The one that badges are sold with.
  manufacturer(_manufacturerFrames),

  /// The one of the Badge Magic project.
  open(_openFrames);

  final List<Duration> _frames;

  const BadgeFirmware(this._frames);

  /// Measured by the led-name-badge-ls32 project as about 1.2, 1.3, 2, 2.4,
  /// 2.8, 4.5, 7.5 and 15 frames per second.
  static const _manufacturerFrames = [
    Duration(milliseconds: 833),
    Duration(milliseconds: 769),
    Duration(milliseconds: 500),
    Duration(milliseconds: 417),
    Duration(milliseconds: 357),
    Duration(milliseconds: 222),
    Duration(milliseconds: 133),
    Duration(milliseconds: 67),
  ];

  /// Five steps, see [stepDuration].
  static const _openFrames = [
    Duration(milliseconds: 1000),
    Duration(milliseconds: 875),
    Duration(milliseconds: 750),
    Duration(milliseconds: 625),
    Duration(milliseconds: 500),
    Duration(milliseconds: 375),
    Duration(milliseconds: 250),
    Duration(milliseconds: 125),
  ];

  /// Time for which a badge shows a frame in its "animation" mode at
  /// [speedLevel], from 1 to 8.
  Duration frameDuration(int speedLevel) => _frames[speedLevel.clamp(1, 8) - 1];

  /// Time for one step of a text, such as one column when it scrolls, at
  /// [speedLevel], from 1 to 8.
  ///
  /// This is the time of the open firmware. That of the manufacturer's is not
  /// known.
  static Duration stepDuration(int speedLevel) =>
      Duration(milliseconds: 200 - (speedLevel.clamp(1, 8) - 1) * 25);
}

const _openFirmwareKey = 'last_badge_open_firmware';

/// The firmware of the badge that last received something, for the preview.
final ValueNotifier<BadgeFirmware> lastBadgeFirmware =
    ValueNotifier(BadgeFirmware.manufacturer);

Future<void> loadLastBadgeFirmware() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    lastBadgeFirmware.value = prefs.getBool(_openFirmwareKey) ?? false
        ? BadgeFirmware.open
        : BadgeFirmware.manufacturer;
  } catch (e) {
    // The app has to start without it too.
    logger.w('Could not load the firmware of the last badge: $e');
  }
}

Future<void> rememberBadgeFirmware(BadgeFirmware firmware) async {
  lastBadgeFirmware.value = firmware;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_openFirmwareKey, firmware == BadgeFirmware.open);
  } catch (e) {
    // Only the preview needs it, so the transfer still counts as successful.
    logger.w('Could not store the firmware of the badge: $e');
  }
}
