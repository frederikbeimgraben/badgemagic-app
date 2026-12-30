import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/data_to_bytearray_converter.dart';
import 'package:badgemagic/others/glyph_fitter.dart';
import 'package:badgemagic/others/small_badge_font.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FontProvider fontProvider;

  setUp(() {
    setupLocator();
    fontProvider = GetIt.instance<FontProvider>();
  });

  tearDown(() => GetIt.instance.reset());

  Future<List<List<bool>>> render(String text, BadgeTextSize size) async {
    fontProvider.changeTextSize(size);
    return hexStringToBool(
        (await Converters().messageTohex(text, false)).join());
  }

  List<int> litRows(List<List<bool>> pixels) => [
        for (int row = 0; row < pixels.length; row++)
          if (pixels[row].contains(true)) row,
      ];

  test('Capital letters cover 7, 9 or 11 rows', () async {
    const expected = {
      BadgeTextSize.small: (2, 8),
      BadgeTextSize.medium: (1, 9),
      BadgeTextSize.large: (0, 10),
    };
    for (final MapEntry(key: size, value: (top, bottom)) in expected.entries) {
      final rows = litRows(await render('HEXAGON', size));
      expect((rows.first, rows.last), (top, bottom), reason: size.name);
      expect(rows, hasLength(size.capHeight));
    }
  });

  test('Small text is narrower, so more of it fits on the badge', () async {
    final small = await render('Hello World', BadgeTextSize.small);
    final medium = await render('Hello World', BadgeTextSize.medium);
    expect(small[0].length, lessThan(medium[0].length));
  });

  test('Every character of the default font exists in all sizes', () {
    for (final MapEntry(key: char, value: hex)
        in DataToByteArrayConverter().charCodes.entries) {
      final small = SmallBadgeFont.glyph(char);
      expect(small, isNotNull, reason: 'small $char');
      expect(small, hasLength(11));
      expect(litRows(small!).isEmpty, char == ' ', reason: 'small $char');

      final medium = [
        for (int row = 0; row < 11; row++)
          [
            for (int column = 7; column >= 0; column--)
              int.parse(hex.substring(row * 2, row * 2 + 2), radix: 16) >>
                          column &
                      1 ==
                  1
          ],
      ];
      final large = GlyphFitter.stretchToFullHeight(char, medium);
      expect(large, hasLength(11), reason: 'large $char');
      expect(
          litRows(large).length, greaterThanOrEqualTo(litRows(medium).length),
          reason: 'large $char');
    }
  });

  test('Small accented letters differ from their base letters', () {
    for (final (accented, base) in [('Ä', 'A'), ('ü', 'u'), ('ç', 'c')]) {
      expect(SmallBadgeFont.glyph(accented), isNot(SmallBadgeFont.glyph(base)));
    }
  });

  test('Large descender letters stay close to the other letters', () async {
    final n = litRows(await render('n', BadgeTextSize.large));
    for (final letter in ['g', 'p', 'q', 'y']) {
      final rows = litRows(await render(letter, BadgeTextSize.large));
      expect(n.first - rows.first, 1, reason: letter);
      expect(rows.last, 10, reason: letter);
    }
  });

  group('cropToBadge', () {
    // A drawing whose last row before the empty line is on the baseline.
    List<List<bool>> glyph(List<String> above,
        [List<String> below = const []]) {
      const baseline = 21;
      final width = above.first.length;
      final rows = List.generate(33, (_) => List.filled(width, false));
      final drawing = [...above, ...below];
      for (int i = 0; i < drawing.length; i++) {
        rows[baseline - above.length + 1 + i] = [
          for (final pixel in drawing[i].split('')) pixel == '#',
        ];
      }
      return rows;
    }

    List<String> crop(List<List<bool>> pixels) => [
          for (final row in GlyphFitter.cropToBadge(pixels,
              baseline: 21, targetBaseline: 10))
            row.map((lit) => lit ? '#' : '.').join(),
        ];

    test('puts the baseline on the target row', () {
      expect(crop(glyph(['###', '#.#', '###'])),
          [...List.filled(8, '...'), '###', '#.#', '###']);
    });

    test('moves a descender up instead of cutting it off', () {
      expect(crop(glyph(['###', '#.#', '###'], ['#..', '#..'])),
          [...List.filled(6, '...'), '###', '#.#', '###', '#..', '#..']);
    });

    test('shortens a long descender but keeps the bowl', () {
      expect(crop(glyph(['###', '#.#', '###'], ['#..', '#..', '#..', '#..'])),
          [...List.filled(6, '...'), '###', '#.#', '###', '#..', '#..']);
    });

    test('removes repeated rows from a glyph that is too tall', () {
      final result =
          crop(glyph(['#.#', '...', '###', ...List.filled(11, '#.#'), '###']));
      expect(result, ['#.#', '...', '###', ...List.filled(7, '#.#'), '###']);
    });

    test('keeps a space empty', () {
      expect(crop(glyph(['...'])), List.filled(11, '...'));
    });
  });

  test('Text size scales the selectable fonts and notifies once', () {
    fontProvider.changeFont('Roboto');
    int notifications = 0;
    fontProvider.addListener(() => notifications++);
    final medium = fontProvider.selectedTextStyle.fontSize!;
    fontProvider.changeTextSize(BadgeTextSize.large);
    fontProvider.changeTextSize(BadgeTextSize.large);
    expect(fontProvider.selectedTextStyle.fontSize, greaterThan(medium));
    expect(notifications, 1);
  });
}
