import 'package:badgemagic/others/badge_emojis.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps the emojis a badge can show and replaces all others with a space.
class EmojiInputFormatter extends TextInputFormatter {
  static final RegExp _emojiRegex = RegExp(
    r'(\u00a9|\u00ae|[\u2000-\u3300]|\ud83c[\udc00-\udfff]|\ud83d[\udc00-\udfff]|\ud83e[\udc00-\udfff]|[\uFE00-\uFE0F])',
  );

  final VoidCallback onUnsupported;

  EmojiInputFormatter({required this.onUnsupported});

  static String _replaceUnsupported(String text) => text.characters
      .map((character) =>
          _emojiRegex.hasMatch(character) && !BadgeEmojis.supports(character)
              ? ' '
              : character)
      .join();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final text = _replaceUnsupported(newValue.text);
    if (text == newValue.text) return newValue;

    onUnsupported();
    final cursor = newValue.selection.isValid
        ? newValue.selection.baseOffset
        : newValue.text.length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: _replaceUnsupported(newValue.text.substring(0, cursor)).length,
      ),
    );
  }
}
