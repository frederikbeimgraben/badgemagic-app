import 'package:badgemagic/badge_animation/loop/loop_animation.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';

/// Columns per frame in the "animation" mode of the open badge firmware.
const int openFirmwareFrameWidth = animationBadgeWidth;

/// Columns per frame in the "animation" mode of the manufacturer's firmware.
/// The last 4 do not fit on the display.
const int manufacturerFrameWidth = 48;

/// Default Bluetooth name of badges with the open firmware.
const String openFirmwareBadgeName = 'LED Badge Magic';

/// Puts all frames of [animation] side by side into one message.
///
/// In its "animation" mode, the badge cuts the bitmap of a message into pieces
/// of [frameWidth] columns and shows them one after the other. This allows more
/// than the 8 frames that fit into the 8 messages of a transfer. It also plays
/// them faster than messages in "fixed" mode.
Message loopAnimationToMessage(
  LoopAnimation animation,
  Speed speed, {
  int frameWidth = openFirmwareFrameWidth,
  bool flash = false,
  bool marquee = false,
  bool invert = false,
}) {
  assert(animation.frameCount.isEven, 'See LoopAnimation.frameCount');
  final strip = List.generate(animationBadgeHeight, (_) => <bool>[]);
  for (int i = 0; i < animation.frameCount; i++) {
    final List<List<bool>> frame = blankFrame();
    animation.drawFrame(i, frame);
    if (invert) LoopAnimation.invert(frame);
    for (int y = 0; y < animationBadgeHeight; y++) {
      strip[y]
        ..addAll(frame[y])
        ..addAll(List.filled(frameWidth - animationBadgeWidth, false));
    }
  }
  return Message(
    text: Converters.convertBitmapToLEDHex(boolToIntBitmap(strip), false),
    mode: Mode.animation,
    speed: speed,
    flash: flash,
    marquee: marquee,
  );
}

/// Creates the data that is sent once the badge is connected, because the width
/// of a frame depends on its firmware. Over USB the firmware is unknown, and the
/// badge is taken for one with the open firmware.
class LoopAnimationTransferManager extends DataTransferManager {
  final Message Function(int frameWidth) createMessage;

  /// [data] has the frames for the open firmware, whatever the badge is.
  LoopAnimationTransferManager(this.createMessage)
      : super(Data(messages: [createMessage(openFirmwareFrameWidth)]));

  int get _frameWidth {
    final bool isOpenFirmware = connectedDevice == null ||
        isNextGenBadge == true ||
        // In case the open firmware is too old for the next-gen service.
        connectedDevice?.name?.trim().toLowerCase() ==
            openFirmwareBadgeName.toLowerCase();
    return isOpenFirmware ? openFirmwareFrameWidth : manufacturerFrameWidth;
  }

  @override
  Future<List<List<int>>> generateDataChunk() async {
    logger.d('Frame width of the connected badge: $_frameWidth');
    return converter.convert(Data(messages: [createMessage(_frameWidth)]));
  }
}

Future<void> customTransferLoopAnimation(
  LoopAnimation animation,
  Future<void> Function(DataTransferManager) transferData,
  Speed speed, {
  bool flash = false,
  bool marquee = false,
  bool invert = false,
  bool skipAdapterCheck = false,
}) {
  return sendAnimation(
    label: animation.label,
    createManager: () => LoopAnimationTransferManager(
      (frameWidth) => loopAnimationToMessage(
        animation,
        speed,
        frameWidth: frameWidth,
        flash: flash,
        marquee: marquee,
        invert: invert,
      ),
    ),
    transferData: transferData,
    skipAdapterCheck: skipAdapterCheck,
  );
}
