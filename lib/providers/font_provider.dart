import 'package:badgemagic/others/badge_text_size.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class FontProvider extends ChangeNotifier {
  String? _selectedFont;
  BadgeTextSize _textSize = BadgeTextSize.medium;
  final List<String> availableFonts = const [
    'Roboto',
    'Open Sans',
    'Lato',
    'Poppins',
    'Montserrat',
    'Orbitron',
    'Lexend',
  ];

  String? get selectedFont => _selectedFont;

  void changeFont(String? newFont) {
    _selectedFont = newFont;
    notifyListeners();
  }

  BadgeTextSize get textSize => _textSize;

  void changeTextSize(BadgeTextSize newSize) {
    if (_textSize == newSize) return;
    _textSize = newSize;
    notifyListeners();
  }

  /// The font and the text size, as stored in the message of a saved badge.
  Map<String, String?> get badgeStyle =>
      {'font': _selectedFont, 'textSize': _textSize.name};

  /// Selects the font and size of a saved badge.
  ///
  /// Badges from older versions have neither and keep the current selection.
  void applyBadgeStyle(Map<String, dynamic> message) {
    if (!message.containsKey('textSize')) return;
    final font = message['font'];
    _selectedFont = availableFonts.contains(font) ? font as String : null;
    _textSize = BadgeTextSize.values.asNameMap()[message['textSize']] ??
        BadgeTextSize.medium;
    notifyListeners();
  }

  TextStyle get selectedTextStyle {
    final style = _mediumTextStyle;
    return style.copyWith(fontSize: style.fontSize! * _textSize.fontScale);
  }

  TextStyle get _mediumTextStyle {
    const baseStyle = TextStyle(fontSize: 12, color: Colors.black);
    if (_selectedFont == null) return baseStyle;

    switch (_selectedFont!) {
      case 'Roboto':
        return GoogleFonts.roboto(
            textStyle: baseStyle.copyWith(fontWeight: FontWeight.w700));
      case 'Open Sans':
        return GoogleFonts.openSans(
            textStyle: baseStyle.copyWith(fontWeight: FontWeight.w700));
      case 'Lato':
        return GoogleFonts.lato(
            textStyle: baseStyle.copyWith(fontWeight: FontWeight.w700));
      case 'Poppins':
        return GoogleFonts.poppins(
            textStyle: baseStyle.copyWith(fontWeight: FontWeight.w500));
      case 'Montserrat':
        return GoogleFonts.montserrat(
            textStyle: baseStyle.copyWith(fontWeight: FontWeight.w700));
      case 'Orbitron':
        return GoogleFonts.orbitron(
            textStyle:
                baseStyle.copyWith(fontSize: 10, fontWeight: FontWeight.w700));
      case 'Lexend':
        return GoogleFonts.lexend(
            textStyle: baseStyle.copyWith(fontWeight: FontWeight.w700));
      default:
        return baseStyle;
    }
  }
}
