import 'package:badgemagic/badge_animation/ani_cycle.dart';
import 'package:badgemagic/badge_animation/animation_abstract.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/custom_transfers/badge_frames.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';

/// Columns per frame in the "animation" mode of the open badge firmware.
const int openFirmwareFrameWidth = animationBadgeWidth;

/// Columns per frame in the "animation" mode of the manufacturer's firmware.
/// The last 4 do not fit on the display. The app also stores its messages with
/// this width, and [messageForBadge] adapts them to the badge.
const int manufacturerFrameWidth = 48;

/// Default Bluetooth name of badges with the open firmware.
const String openFirmwareBadgeName = 'LED Badge Magic';

/// Puts all [frames] side by side into one message.
///
/// In its "animation" mode, the badge cuts the bitmap of a message into pieces
/// of [frameWidth] columns and shows them one after the other. This allows more
/// than the 8 frames that fit into the 8 messages of a transfer. It also plays
/// them faster than messages in "fixed" mode, and without a gap between them.
Message framesToMessage(
  List<List<List<bool>>> frames,
  Speed speed, {
  int frameWidth = openFirmwareFrameWidth,
  bool flash = false,
  bool marquee = false,
  bool invert = false,
}) {
  final strip = List.generate(animationBadgeHeight, (_) => <bool>[]);
  for (final frame in _fillLastBlock(frames, frameWidth)) {
    for (int y = 0; y < animationBadgeHeight; y++) {
      strip[y]
        ..addAll(invert ? frame[y].map((isLit) => !isLit) : frame[y])
        ..addAll(List.filled(frameWidth - animationBadgeWidth, false));
    }
  }
  return Message(
    text: Converters.convertBitmapToLEDHex(boolToIntBitmap(strip), false),
    mode: Mode.animation,
    speed: speed,
    flash: flash,
    marquee: marquee,
    frameWidth: frameWidth,
  );
}

/// The badge stores bitmaps in blocks of 8 columns, and an odd number of 44
/// column frames does not fill the last block. The badge would show the rest of
/// that block as an extra, nearly empty frame. So the frames are sent twice, or
/// the last one is if there are too many.
List<List<List<bool>>> _fillLastBlock(
    List<List<List<bool>>> frames, int frameWidth) {
  if (frames.length * frameWidth % 8 == 0) return frames;
  return frames.length * 2 <= maxBadgeFrames
      ? [...frames, ...frames]
      : [...frames, frames.last];
}

/// Returns [message] the way a badge can play it that shows [frameWidth] columns
/// per frame in its "animation" mode.
///
/// Older versions of the app saved badges in modes that no firmware knows. The
/// app draws their frames instead, as it does for scenes.
///
/// [isOpenFirmware] is false if the firmware is unknown. Texts then stay as they
/// are, because the change for one firmware would shift them on the other.
Message messageForBadge(Message message,
    {required int frameWidth, required bool isOpenFirmware}) {
  final frames = message.mode.index > Mode.laser.index
      ? badgeFrames(_sceneOf(message.mode))
      : _storedFrames(message, frameWidth);
  if (frames == null) {
    return isOpenFirmware ? _withoutPaddingPage(message) : message;
  }
  return framesToMessage(frames, message.speed,
      frameWidth: frameWidth, flash: message.flash, marquee: message.marquee);
}

/// Text modes in which the open firmware shows a wide text page by page.
const _pagedModes = {
  Mode.up,
  Mode.down,
  Mode.fixed,
  Mode.animation,
  Mode.snowflake,
  Mode.picture,
  Mode.laser,
};

/// Removes the last page of a text if it only holds padding. Otherwise the open
/// firmware would show an empty page after a text that nearly fills the badge.
///
/// An odd number of pages does not fill the last block of 8 columns, so these
/// are sent twice. The badge then repeats the same pages.
Message _withoutPaddingPage(Message message) {
  const frameWidth = openFirmwareFrameWidth;
  final hex = message.text.join();
  if (message.frameWidth != null ||
      !_pagedModes.contains(message.mode) ||
      // Empty, or from a damaged file. Blocks have 11 bytes.
      !RegExp(r'^([0-9a-fA-F]{22})+$').hasMatch(hex)) {
    return message;
  }
  final grid = hexStringToBool(hex);
  var pages = withoutPaddingPage(grid, frameWidth);
  final width = pages.first.length;
  if (width == grid.first.length) return message;
  final isOdd = width % 8 != 0;
  if (isOdd && width * 2 > maxBadgeFrames * frameWidth) return message;

  if (width == frameWidth) {
    // The firmware only centers a text that has a single page.
    final offset = centeredOffset(pages, frameWidth);
    pages = [
      for (final row in pages)
        [
          ...List.filled(offset, false),
          ...row.take(frameWidth - offset),
        ],
    ];
  }
  if (isOdd) {
    pages = [
      for (final row in pages) [...row, ...row],
    ];
  }
  return Message(
    text: Converters.convertBitmapToLEDHex(boolToIntBitmap(pages), false),
    flash: message.flash,
    marquee: message.marquee,
    speed: message.speed,
    mode: message.mode,
    animationIndex: message.animationIndex,
  );
}

BadgeAnimation _sceneOf(Mode mode) {
  for (final MapEntry(key: index, value: saved) in modeValueMap.entries) {
    if (saved == mode) return animationMap[index]!;
  }
  return CycleAnimation();
}

/// The frames of a stored message, or null if they already fit or there are
/// none.
List<List<List<bool>>>? _storedFrames(Message message, int frameWidth) {
  final int? stored = message.frameWidth;
  if (stored == null ||
      stored == frameWidth ||
      stored < animationBadgeWidth ||
      message.text.join().isEmpty) {
    return null;
  }
  final strip = hexStringToBool(message.text.join());
  // A damaged file, whose rows have different lengths.
  if (strip.last.length != strip.first.length) return null;
  return [
    for (int start = 0;
        start + animationBadgeWidth <= strip.first.length;
        start += stored)
      [
        for (final row in strip) row.sublist(start, start + animationBadgeWidth)
      ],
  ];
}
