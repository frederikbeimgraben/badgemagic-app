import 'package:badgemagic/badge_animation/loop/loop_animation.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:logger/logger.dart';

/// Puts all frames of [animation] side by side into one message.
///
/// In its "animation" mode, the badge cuts the bitmap of a message into pieces
/// as wide as its display and shows them one after the other. This allows more
/// than the 8 frames that fit into the 8 messages of a transfer, and plays them
/// faster than messages in "fixed" mode, which stay for 44 steps each.
Message loopAnimationToMessage(LoopAnimation animation, Speed speed) {
  final List<List<bool>> strip = blankFrame(animationBadgeHeight, 0)
      .map((row) => row.toList(growable: true))
      .toList();
  for (int i = 0; i < animation.frameCount; i++) {
    final List<List<bool>> frame = blankFrame();
    animation.drawFrame(i, frame);
    for (int y = 0; y < animationBadgeHeight; y++) {
      strip[y].addAll(frame[y]);
    }
  }
  return Message(
    text: Converters.convertBitmapToLEDHex(boolToIntBitmap(strip), false),
    mode: Mode.animation,
    speed: speed,
  );
}

Future<void> customTransferLoopAnimation(
  LoopAnimation animation,
  Future<void> Function(DataTransferManager) transferData,
  Speed speed, {
  bool skipAdapterCheck = false,
}) async {
  if (!skipAdapterCheck && !await checkAdapterState()) return;

  final logger = Logger();
  logger.i('Starting ${animation.label} animation transfer...');

  final Data data = Data(messages: [loopAnimationToMessage(animation, speed)]);
  try {
    await transferData(DataTransferManager(data));
    logger.i('${animation.label} animation transfer completed successfully!');
  } catch (e, st) {
    logger.e('${animation.label} animation transfer failed: $e\n$st');
  }
}
