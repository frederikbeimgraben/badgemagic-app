import 'package:badgemagic/badge_animation/loop/loop_animation.dart';
import 'package:badgemagic/badge_effect/invert_led_effect.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:badgemagic/others/custom_transfers/loop_transfer.dart';
import 'package:badgemagic/others/data_to_bytearray_converter.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:universal_ble/universal_ble.dart';

/// Reads a payload like a badge does in its "animation" mode: the bitmap is cut
/// into pieces of [frameWidth] columns, whatever is in them.
List<List<List<bool>>> framesShownByBadge(List<int> payload,
    {int frameWidth = 44}) {
  const int headerSize = 64;
  const int sizesOffset = 16;
  final int chunks = payload[sizesOffset] << 8 | payload[sizesOffset + 1];
  final int width = chunks * 8;
  return List.generate((width / frameWidth).ceil(), (frame) {
    return List.generate(animationBadgeHeight, (y) {
      return List.generate(animationBadgeWidth, (column) {
        final int x = frame * frameWidth + column;
        if (x >= width) return false;
        final int byte =
            payload[headerSize + x ~/ 8 * animationBadgeHeight + y];
        return byte >> (7 - x % 8) & 1 == 1;
      });
    });
  });
}

List<List<bool>> preview(LoopAnimation animation, int index) {
  final canvas = blankFrame();
  animation.processAnimation(
      animationBadgeHeight, animationBadgeWidth, index, blankFrame(), canvas);
  return canvas;
}

void main() {
  final animations = animationMap.values.whereType<LoopAnimation>().toList();

  test('there are eight loop animations', () {
    expect(animations.length, 8);
  });

  for (final animation in animations) {
    group(animation.label, () {
      final frames =
          List.generate(animation.frameCount, (i) => preview(animation, i));

      test('has an even number of frames', () {
        expect(animation.frameCount.isEven, isTrue);
      });

      test('moves in every frame, also when it repeats', () {
        for (int i = 0; i < frames.length; i++) {
          expect(frames[i], isNot(frames[(i + 1) % frames.length]),
              reason: 'frame $i');
          expect(frames[i].any((row) => row.contains(true)), isTrue);
        }
        expect(preview(animation, animation.frameCount), frames.first);
      });

      test('is shown by the badge exactly like in the preview', () {
        final data =
            Data(messages: [loopAnimationToMessage(animation, Speed.eight)]);
        final payload = DataToByteArrayConverter()
            .convert(data)
            .expand((chunk) => chunk)
            .toList();

        expect(payload[8], 0x75, reason: 'speed 7, mode "animation"');
        expect(payload.sublist(9, 16), everyElement(0));
        expect(framesShownByBadge(payload), frames);
      });
    });
  }

  test('the provider sends the selected animation at the selected speed',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupLocator();
    addTearDown(GetIt.instance.reset);
    final provider = AnimationBadgeProvider();
    addTearDown(provider.dispose);

    for (final animation in animations) {
      provider.setAnimationMode(animation);
      expect(provider.isSpecialAnimationSelected(), isTrue);

      final payload =
          await provider.generateAnimationUsbPayload(BadgeMessageProvider(), 3);

      expect(payload![8], 0x25, reason: 'speed 2, mode "animation"');
      expect(framesShownByBadge(payload),
          List.generate(animation.frameCount, (i) => preview(animation, i)));
    }
  });

  test('a badge with the manufacturer firmware gets frames of 48 columns',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupLocator();
    addTearDown(GetIt.instance.reset);

    Future<List<int>> payloadFor(LoopAnimation animation, String? badgeName,
        {required bool isNextGen}) async {
      final manager = LoopAnimationTransferManager((frameWidth) =>
          loopAnimationToMessage(animation, Speed.one, frameWidth: frameWidth));
      manager.connectedDevice = BleDevice(deviceId: 'id', name: badgeName);
      manager.isNextGenBadge = isNextGen;
      final chunks = await manager.generateDataChunk();
      return chunks.expand((chunk) => chunk).toList();
    }

    for (final animation in animations) {
      final frames =
          List.generate(animation.frameCount, (i) => preview(animation, i));

      for (final name in ['LSLED', 'VBLAB', null]) {
        final payload = await payloadFor(animation, name, isNextGen: false);
        expect(framesShownByBadge(payload, frameWidth: 48), frames);
      }
      for (final name in ['LED Badge Magic', 'My badge', 'LSLED', null]) {
        final payload = await payloadFor(animation, name, isNextGen: true);
        expect(framesShownByBadge(payload), frames);
      }
      expect(
          framesShownByBadge(
              await payloadFor(animation, 'LED Badge Magic', isNextGen: false)),
          frames);
    }
  });

  test('effects are sent', () {
    final animation = animations.first;
    final data = Data(messages: [
      loopAnimationToMessage(animation, Speed.one,
          flash: true, marquee: true, invert: true)
    ]);
    final payload = DataToByteArrayConverter()
        .convert(data)
        .expand((chunk) => chunk)
        .toList();
    final inverted = preview(animation, 0);
    LoopAnimation.invert(inverted);

    expect(payload.sublist(6, 8), [1, 1]);
    expect(framesShownByBadge(payload).first, inverted);
  });

  testWidgets('the preview follows the speed dial and the invert effect',
      (tester) async {
    final provider = AnimationBadgeProvider();
    final snake = animations.singleWhere((a) => a.label == 'Snake');
    provider.calculateDuration(8);
    provider.setAnimationMode(snake);

    await tester.pump(const Duration(milliseconds: 5 * 125));
    expect(provider.getPaintGrid(), preview(snake, 4));

    provider.calculateDuration(1);
    await tester.pump(const Duration(milliseconds: 999));
    expect(provider.getPaintGrid(), preview(snake, 4));
    await tester.pump(const Duration(milliseconds: 1));
    expect(provider.getPaintGrid(), preview(snake, 5));

    provider.addEffect(InvertLEDEffect());
    await tester.pump(const Duration(seconds: 1));
    final inverted = preview(snake, 6);
    LoopAnimation.invert(inverted);
    expect(provider.getPaintGrid(), inverted);

    provider.dispose();
  });

  test('the preview runs at the speed of the badge', () {
    expect(LoopAnimation.frameDuration(1), const Duration(seconds: 1));
    expect(LoopAnimation.frameDuration(8), const Duration(milliseconds: 125));
  });
}
