import 'dart:convert';

import 'package:badgemagic/utils/badge_name_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String suggest(String text, [List<String> existing = const []]) =>
      suggestBadgeName(text, fallback: 'Badge', existingFilenames: existing);

  test('uses the text of the badge', () {
    expect(suggest('  Hello   World '), 'Hello World');
  });

  test('leaves out cliparts and characters that filenames cannot have', () {
    expect(suggest('<<3>>AC/DC: live?<<12>>'), 'AC DC live');
    expect(suggest('one|two'), 'one two');
    expect(suggest('Wait...'), 'Wait');
  });

  test('uses the fallback if no text is left', () {
    expect(suggest('<<3>>'), 'Badge');
    expect(suggest('???'), 'Badge');
  });

  test('shortens long text', () {
    expect(suggest('a' * 100).length, 40);
    expect(utf8.encode(suggest('👨‍👩‍👧‍👦' * 40)).length, lessThan(230));
  });

  test('avoids names that are reserved', () {
    expect(suggest('CON'), 'Badge CON');
    expect(suggest('con.txt'), 'Badge con.txt');
    expect(suggest('Conference'), 'Conference');
    expect(suggest('badge_original_texts'), 'badge_original_texts 2');
  });

  test('never suggests the name of a saved badge', () {
    expect(suggest('Hello', ['hello.json', 'Hello 2.json']), 'Hello 3');
  });
}
