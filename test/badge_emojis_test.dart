import 'dart:io';

import 'package:badgemagic/others/badge_emojis.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/emoji_input_formatter.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

void main() {
  final drawings = [...BadgeEmojis.smileys, ...BadgeEmojis.objects];

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupLocator();
  });

  test('Every drawing fits on the badge', () {
    for (final emoji in drawings) {
      final name = emoji.characters.first;
      final rows = emoji.rows!;
      expect(rows.length, inInclusiveRange(1, 11), reason: name);
      expect(rows.first.length, inInclusiveRange(1, 44), reason: name);
      for (final row in rows) {
        expect(row, matches(RegExp(r'^[#.]+$')), reason: name);
        expect(row, hasLength(rows.first.length), reason: name);
      }
      expect(rows.join(), contains('#'), reason: name);
    }
  });

  test('Every emoji is listed once and can be typed', () {
    final all = [...drawings, ...BadgeEmojis.cliparts];
    final characters = all.expand((emoji) => emoji.characters).toList();
    expect(characters.toSet(), hasLength(characters.length));
    for (final emoji in all) {
      for (final character in emoji.characters) {
        final match = BadgeEmojis.matchAt(character, 0);
        expect(match?.emoji, same(emoji), reason: character);
        expect(match?.length, character.length, reason: character);
      }
    }
  });

  test('Every mapped clipart exists', () {
    for (final emoji in BadgeEmojis.cliparts) {
      expect(File(emoji.asset!).existsSync(), isTrue, reason: emoji.asset);
    }
  });

  test('Skin tones are ignored', () {
    expect(BadgeEmojis.supports('👍🏽'), isTrue);
    expect(BadgeEmojis.supports('👨‍👩‍👧'), isFalse);
  });

  group('EmojiInputFormatter', () {
    late int warnings;
    TextEditingValue type(String text, {int? cursor}) =>
        EmojiInputFormatter(onUnsupported: () => warnings++).formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: cursor ?? text.length),
          ),
        );

    setUp(() => warnings = 0);

    test('keeps supported emojis', () {
      expect(type('Hi 😀❤️👍🏽').text, 'Hi 😀❤️👍🏽');
      expect(warnings, 0);
    });

    test('replaces unsupported emojis and keeps the cursor in place', () {
      final value = type('a👨‍👩‍👧b😀', cursor: 'a👨‍👩‍👧b'.length);
      expect(value.text, 'a b😀');
      expect(value.selection.baseOffset, 'a b'.length);
      expect(warnings, 1);
    });

    test('keeps letters that are followed by a joiner', () {
      expect(type('\u06cc\u200c\u062e').text, '\u06cc \u062e');
      expect(type('a\ufe0fb').text, 'a b');
      expect(type('1\ufe0f\u20e3').text, '1 ');
    });

    test('drops half an emoji without a warning', () {
      final value = type('A\ud83dB');
      expect(value.text, 'AB');
      expect(value.selection.baseOffset, 2);
      expect(warnings, 0);
    });
  });

  group('Converters', () {
    test('sends the drawing of a typed emoji', () async {
      // ❗ is 3 LEDs wide and gets a dark column on each side.
      expect(await Converters().messageTohex('❗', false),
          ['7070707070202000707000']);
    });

    test('moves an emoji that does not fit to the next frame', () async {
      final converters = Converters();
      expect(await converters.messageTohex('HHHHH👍|', false),
          await converters.messageTohex('HHHHH|👍|', false));
      expect(await converters.messageTohex('😀😀😀😀|', false),
          await converters.messageTohex('😀😀😀|😀|', false));
      // Without frames, the message scrolls and is not split.
      expect(await converters.messageTohex('😀😀😀😀', false), hasLength(7));
    });

    test('sends cliparts with three-digit numbers', () async {
      final images = GetIt.instance<InlineImageProvider>()
        ..vectors = List.filled(101, 'assets/vectors/clip_thumb_up.SVG');
      addTearDown(() => images.vectors = []);
      expect(await Converters().messageTohex('A<<100>>', false),
          await Converters().messageTohex('A👍', false));
    });

    test('shows no empty frame before a wide clipart', () async {
      final images = GetIt.instance<InlineImageProvider>()
        ..vectors = ['assets/vectors/clip_mix1.SVG'];
      addTearDown(() => images.vectors = []);
      expect(await Converters().messageTohex('Hi |     <<00>>', false),
          await Converters().messageTohex('Hi |<<00>>', false));
    });

    test('accepts emojis between angle brackets', () async {
      expect(await Converters().messageTohex('<😀😀>', false), isNotEmpty);
    });

    test('puts emojis on their own animation frames', () async {
      final frames = await Converters().messageTohex('😀|❤️', false);
      expect(frames, hasLength(12));
      final heart = await Converters().messageTohex('❤️', false);
      expect(frames.skip(6).take(heart.length), heart);
    });
  });
}
