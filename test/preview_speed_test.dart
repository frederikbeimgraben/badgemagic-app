import 'package:badgemagic/badge_effect/flash_effect.dart';
import 'package:badgemagic/badge_effect/marquee_effect.dart';
import 'package:badgemagic/others/badge_firmware.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A text whose pages of 44 columns each light one row, from the first on.
List<List<bool>> pages(int count) => [
      for (int y = 0; y < 11; y++)
        [
          for (int x = 0; x < count * 44; x++) x ~/ 44 == y,
        ],
    ];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => lastBadgeFirmware.value = BadgeFirmware.open);

  /// Milliseconds until the preview changes, twice in a row.
  Future<int> interval(
      WidgetTester tester, AnimationBadgeProvider provider) async {
    Future<int> untilChange() async {
      final before = '${provider.getPaintGrid()}';
      for (int ms = 1; ms <= 3000; ms++) {
        await tester.pump(const Duration(milliseconds: 1));
        if ('${provider.getPaintGrid()}' != before) return ms;
      }
      fail('The preview does not move.');
    }

    await untilChange();
    await untilChange();
    return untilChange();
  }

  testWidgets('scenes, GIFs and splitting texts play like on the badge',
      (tester) async {
    final gif = List.generate(4, (i) => blankFrame()..[i][i] = true);
    final starts = <void Function(AnimationBadgeProvider)>[
      (provider) => provider.setAnimationMode(animationMap[10]),
      (provider) => provider.setAnimationMode(animationMap[26]),
      (provider) => provider.playGif(gif),
      (provider) => provider
        ..setAnimationMode(animationMap[5])
        ..setNewGrid(pages(4)),
    ];
    for (final (firmware, slowest, fastest) in [
      (BadgeFirmware.manufacturer, 833, 67),
      (BadgeFirmware.open, 1000, 125),
    ]) {
      lastBadgeFirmware.value = firmware;
      for (final start in starts) {
        final provider = AnimationBadgeProvider();
        start(provider);
        expect(await interval(tester, provider), slowest);
        provider.calculateDuration(8);
        expect(await interval(tester, provider), fastest);
        provider.dispose();
      }
    }
  });

  testWidgets('a text moves one column per step', (tester) async {
    final provider = AnimationBadgeProvider()
      ..setNewGrid(pages(1))
      ..setAnimationMode(animationMap[0]);
    // Also before the speed is set for the first time.
    expect(await interval(tester, provider), 200);
    provider.calculateDuration(8);
    expect(await interval(tester, provider), 25);
    provider.dispose();
  });

  testWidgets('a running scene follows the firmware of the last badge',
      (tester) async {
    final provider = AnimationBadgeProvider()
      ..calculateDuration(8)
      ..setAnimationMode(animationMap[10]);
    expect(await interval(tester, provider), 125);
    await rememberBadgeFirmware(BadgeFirmware.manufacturer);
    expect(await interval(tester, provider), 67);

    lastBadgeFirmware.value = BadgeFirmware.open;
    await loadLastBadgeFirmware();
    expect(lastBadgeFirmware.value, BadgeFirmware.manufacturer);
    provider.dispose();
  });

  testWidgets('a stopped preview stays still when the firmware changes',
      (tester) async {
    final provider = AnimationBadgeProvider()
      ..calculateDuration(8)
      ..setAnimationMode(animationMap[10]);
    await tester.pump(const Duration(seconds: 1));
    provider.stopAnimation();
    final before = provider.getPaintGrid();
    lastBadgeFirmware.value = BadgeFirmware.manufacturer;
    await tester.pump(const Duration(seconds: 1));
    expect(provider.getPaintGrid(), same(before));
    provider.dispose();
  });

  testWidgets('effects have their own speed', (tester) async {
    for (final speed in [1, 8]) {
      final provider = AnimationBadgeProvider()
        ..setNewGrid(pages(1))
        ..setAnimationMode(animationMap[4])
        ..calculateDuration(speed)
        ..addEffect(MarqueeEffect());
      expect(await interval(tester, provider), 100);
      provider
        ..removeEffect(MarqueeEffect())
        ..addEffect(FlashEffect());
      expect(await interval(tester, provider), 500);
      provider.dispose();
    }
  });

  test('a phone that is too slow leaves out frames', () async {
    final frames = <int>[];
    final provider = AnimationBadgeProvider()
      ..calculateDuration(8)
      ..playGif(List.generate(40, (i) => blankFrame()..[0][i] = true));
    provider.addListener(
        () => frames.add(provider.getPaintGrid()[0].indexOf(true)));
    // Three frames of 125 ms are due during this time.
    final busy = Stopwatch()..start();
    while (busy.elapsedMilliseconds < 400) {}
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(frames, [2]);
    provider.dispose();
  });

  test('pages of a text take as many steps as on the badge', () {
    List<List<List<bool>>> play(int animation, List<List<bool>> text) =>
        List.generate(800, (step) {
          final canvas = blankFrame();
          animationMap[animation]!.processAnimation(11, 44, step, text, canvas);
          return canvas;
        });

    // The motion, its steps per page and those after the last page.
    for (final (animation, perPage, end) in [
      (2, 33, 0),
      (3, 33, 0),
      (4, 44, 0),
      (6, 66, 0),
      (7, 44, 22),
      (8, 132, 0),
    ]) {
      for (final count in [1, 2, 3]) {
        final text = pages(count);
        final frames = play(animation, text);
        final loop = count * perPage + end;
        expect(frames.sublist(loop, 2 * loop), frames.sublist(0, loop),
            reason: 'motion $animation with $count pages');
        for (int page = 0; page < count; page++) {
          final whole = [
            for (final row in text) row.sublist(page * 44, (page + 1) * 44)
          ];
          expect(
              frames
                  .sublist(page * perPage, (page + 1) * perPage)
                  .where((frame) => '$frame' == '$whole'),
              isNotEmpty,
              reason: 'motion $animation, page $page of $count');
        }
      }
    }
  });
}
