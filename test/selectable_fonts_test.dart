import 'dart:math';

import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/glyph_rasterizer.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FontProvider fonts;

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    setupLocator();
    fonts = GetIt.instance<FontProvider>();
  });

  tearDown(() => GetIt.instance.reset());

  Future<List<List<bool>>> render(String text) async =>
      hexStringToBool((await Converters().messageTohex(text, false)).join());

  /// The lengths of the lit runs in [row].
  List<int> runs(List<bool> row) => row
      .map((lit) => lit ? '#' : ' ')
      .join()
      .split(' ')
      .where((run) => run.isNotEmpty)
      .map((run) => run.length)
      .toList();

  test('Every font is in the app and looks different', () async {
    for (final size in BadgeTextSize.values) {
      fonts.changeTextSize(size);
      final looks = <String>{};
      for (final font in fonts.availableFonts) {
        fonts.changeFont(font);
        // The first drawing has to use the font already.
        final first = await render('Frederik 0123');
        await GoogleFonts.pendingFonts();
        looks.add('$first');
      }
      expect(looks, hasLength(fonts.availableFonts.length), reason: size.name);
    }
  });

  test('Upright strokes of small text are one LED wide', () async {
    fonts.changeTextSize(BadgeTextSize.small);
    for (final font in fonts.availableFonts) {
      fonts.changeFont(font);
      for (final letter in ['H', 'i', 'l', 'n', 'u', 'h', 'd', 'b', 'r']) {
        final rows = await render(letter);
        // A row without curves or serifs.
        final row = rows[letter == 'd' || letter == 'b' ? 3 : 6];
        expect(runs(row), everyElement(1), reason: '$font $letter');
      }
      final h = await render('H');
      expect([
        for (int i = 0; i < 11; i++)
          if (h[i].contains(true)) i
      ], [
        2,
        3,
        4,
        5,
        6,
        7,
        8
      ], reason: font);
    }
  });

  test('The license of every font is in the app', () async {
    final assets =
        (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets();
    for (final font in fonts.availableFonts) {
      expect(
          assets,
          contains('assets/fonts/licenses/'
              '${font.replaceAll(' ', '')}-OFL.txt'));
    }
  });

  test('A stroke between two LEDs lights only one of them', () {
    const samples = GlyphRasterizer.samplesPerLed;
    for (int start = samples; start < 2 * samples; start++) {
      final row = [
        for (int i = 0; i < 4 * samples; i++)
          i >= start && i < start + samples ? 1.0 : 0.0,
      ];
      final ink = List.filled(samples, row);
      expect(runs(GlyphRasterizer.toLeds(ink).single), [1], reason: '$start');
    }
  });

  test('Capital umlauts of small text keep both dots', () async {
    fonts.changeTextSize(BadgeTextSize.small);
    for (final font in fonts.availableFonts) {
      fonts.changeFont(font);
      for (final letter in ['Ä', 'Ö', 'Ü']) {
        final dots = (await render(letter)).take(2).expand(runs);
        expect(dots, [1, 1], reason: '$font $letter');
      }
    }
  });

  test('Capital letters of large text are 11 rows tall and even', () async {
    fonts.changeTextSize(BadgeTextSize.large);
    for (final font in fonts.availableFonts) {
      fonts.changeFont(font);
      final rows = await render('H');
      final width = rows.map((row) => row.lastIndexOf(true) + 1).reduce(max);
      for (final row in rows) {
        final leds = row.take(width).toList();
        expect(leds, contains(true), reason: font);
        expect(leds, leds.reversed.toList(), reason: font);
      }
    }
  });

  test('The dot of a large i is separate from its stem', () async {
    fonts.changeTextSize(BadgeTextSize.large);
    for (final font in fonts.availableFonts) {
      fonts.changeFont(font);
      final rows = await render('i');
      final first = rows.indexWhere((row) => row.contains(true));
      expect(rows.skip(first).take(5).where((row) => !row.contains(true)),
          isNotEmpty,
          reason: font);
    }
  });
}
