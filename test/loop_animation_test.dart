import 'package:badgemagic/badge_animation/ani_cupid.dart';
import 'package:badgemagic/badge_animation/ani_fish.dart';
import 'package:badgemagic/badge_animation/ani_equalizer.dart';
import 'package:badgemagic/badge_animation/ani_pacman.dart';
import 'package:badgemagic/badge_animation/animation_abstract.dart';
import 'package:badgemagic/badge_animation/loop/ani_snake.dart';
import 'package:badgemagic/badge_animation/loop/loop_animation.dart';
import 'package:badgemagic/badge_effect/invert_led_effect.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/custom_transfers/badge_frames.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:badgemagic/others/custom_transfers/frame_transfer.dart';
import 'package:badgemagic/others/data_to_bytearray_converter.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/badge_message_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:image/image.dart' as img;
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

List<List<bool>> preview(BadgeAnimation animation, int index) {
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
    group('${animation.runtimeType}', () {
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
        final data = Data(
            messages: [framesToMessage(badgeFrames(animation)!, Speed.eight)]);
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

    final older = [for (int i = 9; i <= 19; i++) animationMap[i]!];
    for (final animation in [...animations, ...older]) {
      provider.setAnimationMode(animation);
      expect(provider.isSpecialAnimationSelected(), isTrue);

      final payload =
          await provider.generateAnimationUsbPayload(BadgeMessageProvider(), 3);

      expect(payload![8], 0x25, reason: 'speed 2, mode "animation"');
      final frames = badgeFrames(animation)!;
      expect(framesShownByBadge(payload).take(frames.length), frames);
    }
  });

  group('older animations', () {
    final older = [for (int i = 9; i <= 21; i++) animationMap[i]!];

    List<List<List<bool>>> shown(List<List<List<bool>>> frames, int width) {
      final data = Data(
          messages: [framesToMessage(frames, Speed.eight, frameWidth: width)]);
      final payload = DataToByteArrayConverter()
          .convert(data)
          .expand((chunk) => chunk)
          .toList();
      expect(payload[8], 0x75, reason: 'speed 7, mode "animation"');
      expect(payload.sublist(18, 32), everyElement(0), reason: 'one message');
      return framesShownByBadge(payload, frameWidth: width);
    }

    test('are shown without gaps', () {
      for (final animation in older) {
        final frames = badgeFrames(animation)!;
        expect(frames.length, inInclusiveRange(4, maxBadgeFrames));
        expect(shown(frames, 48), frames, reason: '$animation');
        if (animation is CupidAnimation) {
          // An odd number of frames that is too large to be sent twice.
          expect(shown(frames, 44), [...frames, frames.last]);
        } else {
          expect(shown(frames, 44), frames, reason: '$animation');
        }
      }
    });

    test('repeat like the preview', () {
      // Cycle (21) has fewer frames than its preview.
      for (int i = 9; i <= 20; i++) {
        final animation = animationMap[i]!;
        // Their previews have details that repeat later, or never.
        if (animation is PacmanClassicAnimation ||
            animation is FishAnimation ||
            animation is EqualizerAnimation) {
          continue;
        }
        final frames = badgeFrames(animation)!;
        final previews = List.generate(400, (j) => preview(animation, j));
        final start = List.generate(100, (j) => 200 + j).firstWhere(
            (j) => List.generate(frames.length, (k) => k).every(
                (k) => previews[j + k].toString() == frames[k].toString()),
            orElse: () => -1);
        expect(start, isNot(-1), reason: '$animation');
        expect(
            previews.sublist(start + frames.length, start + 2 * frames.length),
            frames,
            reason: '$animation');
      }
    });

    test('the firmware still draws the text animations', () {
      for (int i = 0; i <= 8; i++) {
        expect(badgeFrames(animationMap[i]!), isNull);
      }
    });

    test('a GIF with few or many frames fits', () {
      List<List<bool>> numbered(int number) =>
          blankFrame()..[number ~/ 44][number % 44] = true;

      final three = List.generate(3, numbered);
      expect(shown(three, 44), [...three, ...three]);
      expect(shown(three, 48), three);

      final many = limitFrames(List.generate(100, numbered));
      expect(many.length, maxBadgeFrames);
      expect(many.first, numbered(0));
      expect(shown(many, 44), many);
    });
  });

  test('a badge with the manufacturer firmware gets frames of 48 columns',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupLocator();
    addTearDown(GetIt.instance.reset);

    Future<List<int>> payloadFor(LoopAnimation animation, String? badgeName,
        {required bool isNextGen}) async {
      final manager = DataTransferManager(Data(messages: [
        framesToMessage(badgeFrames(animation)!, Speed.one,
            frameWidth: manufacturerFrameWidth)
      ]));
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
      framesToMessage(badgeFrames(animation)!, Speed.one,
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
    final snake = animations.singleWhere((a) => a is SnakeAnimation);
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

  final gif = List.generate(3, (i) => blankFrame()..[i][i] = true);

  test('a GIF is sent as frames, until another animation is selected',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupLocator();
    addTearDown(GetIt.instance.reset);
    final provider = AnimationBadgeProvider();
    addTearDown(provider.dispose);

    provider.playGif(gif);
    final payload =
        await provider.generateAnimationUsbPayload(BadgeMessageProvider(), 8);
    expect(payload![8], 0x75, reason: 'speed 7, mode "animation"');
    expect(framesShownByBadge(payload), [...gif, ...gif]);

    final feet = animationMap[14]!;
    provider.setAnimationMode(feet);
    final next =
        await provider.generateAnimationUsbPayload(BadgeMessageProvider(), 8);
    expect(framesShownByBadge(next!), badgeFrames(feet));
  });

  testWidgets('older animations and GIFs follow the speed dial and invert',
      (tester) async {
    final provider = AnimationBadgeProvider();
    final chevron = animationMap[10]!;
    final starts = <void Function(), List<List<List<bool>>>>{
      () => provider.setAnimationMode(chevron): badgeFrames(chevron)!,
      () => provider.playGif(gif): gif,
    };
    for (final MapEntry(key: start, value: frames) in starts.entries) {
      provider.calculateDuration(8);
      start();
      await tester.pump(const Duration(milliseconds: 2 * 125));
      expect(provider.getPaintGrid(), frames[1]);

      provider.calculateDuration(1);
      await tester.pump(const Duration(milliseconds: 999));
      expect(provider.getPaintGrid(), frames[1]);

      provider.addEffect(InvertLEDEffect());
      await tester.pump(const Duration(milliseconds: 1));
      final inverted = [
        for (final row in frames[2]) [...row]
      ];
      LoopAnimation.invert(inverted);
      expect(provider.getPaintGrid(), inverted);
      provider.clearAllEffects();
    }
    provider.dispose();
  });

  test('a GIF is centred on the badge', () {
    final image = img.Image(width: 44, height: 11);
    for (int x = 0; x < 4; x++) {
      image.setPixelRgb(x, 5, 255, 255, 255);
    }
    final row = ImageUtils().decodeGifFramesToBool(img.encodeGif(image))[0][5];
    expect([
      for (int x = 0; x < row.length; x++)
        if (row[x]) x
    ], [
      20,
      21,
      22,
      23
    ]);
  });

  test('the preview runs at the speed of the badge', () {
    expect(LoopAnimation.frameDuration(1), const Duration(seconds: 1));
    expect(LoopAnimation.frameDuration(8), const Duration(milliseconds: 125));
  });
}
