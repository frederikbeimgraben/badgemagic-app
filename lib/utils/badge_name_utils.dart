import 'dart:convert';

import 'package:badgemagic/storage/badge_text_storage.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

const int _maxSuggestedLength = 40;

/// Most file systems allow 255 bytes. This leaves room for the number and the
/// file extension.
const int _maxSuggestedBytes = 200;

final RegExp _clipartPlaceholder = RegExp(r'<<\d+>>');
final RegExp _unsafeInFilenames = RegExp(r'[<>:"/\\|?*\x00-\x1F]');
final RegExp _whitespace = RegExp(r'\s+');
final RegExp _windowsDeviceName =
    RegExp(r'^(con|prn|aux|nul|com\d|lpt\d)(\.|$)', caseSensitive: false);
final RegExp _trailingDots = RegExp(r'[. ]+$');

/// Suggests a name for a new badge that shows [text].
///
/// The name can be used as a filename on every platform. It gets a number if
/// [existingFilenames] already has it, so that the suggestion never overwrites
/// a saved badge. Without usable text it is based on [fallback].
String suggestBadgeName(
  String text, {
  required String fallback,
  required Iterable<String> existingFilenames,
}) {
  final cleaned = text
      .replaceAll(_clipartPlaceholder, ' ')
      .replaceAll(_unsafeInFilenames, ' ')
      .replaceAll(_whitespace, ' ')
      .trim();
  var characters = cleaned.characters.take(_maxSuggestedLength);
  while (utf8.encode(characters.toString()).length > _maxSuggestedBytes) {
    characters = characters.skipLast(1);
  }
  final shortened = characters.toString().replaceAll(_trailingDots, '');
  final base = shortened.isEmpty
      ? fallback
      : _windowsDeviceName.hasMatch(shortened)
          ? '$fallback $shortened'
          : shortened;

  final taken = {
    BadgeTextStorage.textStorageFileName,
    for (final name in existingFilenames) name.toLowerCase(),
  };
  var name = base;
  for (var number = 2; taken.contains('${name.toLowerCase()}.json'); number++) {
    name = '$base $number';
  }
  return name;
}
