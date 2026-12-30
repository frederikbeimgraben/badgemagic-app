import 'package:badgemagic/communication/bluetooth_check.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog.dart';
import 'package:badgemagic/view/widgets/ble_progress_dialog_controller.dart';
import 'package:get_it/get_it.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/app_logger.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/custom_transfers/badge_frames.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';

/// Columns per frame in the "animation" mode of the open badge firmware.
const int openFirmwareFrameWidth = animationBadgeWidth;

/// Columns per frame in the "animation" mode of the manufacturer's firmware.
/// The last 4 do not fit on the display.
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

/// Creates the data that is sent once the badge is connected, because the width
/// of a frame depends on its firmware. Over USB the firmware is unknown, and the
/// badge is taken for one with the open firmware.
class FrameTransferManager extends DataTransferManager {
  final Message Function(int frameWidth) createMessage;

  /// [data] has the frames for the open firmware, whatever the badge is.
  FrameTransferManager(this.createMessage)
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

Future<void> transferFrames(
  List<List<List<bool>>> frames,
  Future<void> Function(DataTransferManager) transferData,
  Speed speed, {
  bool flash = false,
  bool marquee = false,
  bool invert = false,
  bool skipAdapterCheck = false,
}) async {
  if (!skipAdapterCheck) {
    final problem = await prepareBluetooth();
    if (problem != null) {
      GetIt.instance<BleDialogController>()
          .update(BleDialogStatus.error, problem);
      return;
    }
  }

  logger.i('Starting animation transfer (${frames.length} frames)...');
  try {
    await transferData(FrameTransferManager(
      (frameWidth) => framesToMessage(
        frames,
        speed,
        frameWidth: frameWidth,
        flash: flash,
        marquee: marquee,
        invert: invert,
      ),
    ));
    logger.i('Animation transfer completed successfully!');
  } catch (e, st) {
    logger.e('Animation transfer failed: $e\n$st');
  }
}
