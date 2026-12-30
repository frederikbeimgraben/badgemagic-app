import 'package:badgemagic/others/badge_emojis.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps the emojis a badge can show and replaces all others with a space.
class EmojiInputFormatter extends TextInputFormatter {
  static final RegExp _emojiRegex = RegExp(
    r'(\u00a9|\u00ae|[\u2000-\u3300]|\ud83c[\udc00-\udfff]|\ud83d[\udc00-\udfff]|\ud83e[\udc00-\udfff]|[\uFE00-\uFE0F])+',
  );

  final VoidCallback onUnsupported;

  EmojiInputFormatter({required this.onUnsupported});

  /// Half of an emoji, which some keyboards leave behind when deleting.
  static final RegExp _loneSurrogate = RegExp(
    r'[\ud800-\udbff](?![\udc00-\udfff])|(?<![\ud800-\udbff])[\udc00-\udfff]',
  );

  static String _removeLoneSurrogates(String text) =>
      text.replaceAll(_loneSurrogate, '');

  static String _replaceUnsupported(String text) =>
      text.characters.map((character) {
        if (BadgeEmojis.supports(character)) return character;
        // An emoji sequence becomes one space. In other scripts, only the
        // joiners are replaced and the letters stay.
        return _emojiRegex.matchAsPrefix(character) != null
            ? ' '
            : character.replaceAll(_emojiRegex, ' ');
      }).join();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final wellFormed = _removeLoneSurrogates(newValue.text);
    final text = _replaceUnsupported(wellFormed);
    if (text == newValue.text) return newValue;

    if (text != wellFormed) onUnsupported();
    final cursor = newValue.selection.isValid
        ? newValue.selection.baseOffset
        : newValue.text.length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: _replaceUnsupported(
                _removeLoneSurrogates(newValue.text.substring(0, cursor)))
            .length,
      ),
    );
  }
}
