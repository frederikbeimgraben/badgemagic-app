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

  /// Size and weight of the small fonts. Bold strokes are between one and two
  /// LEDs wide at this size, so lighter ones look more even.
  static const Map<String, (double, FontWeight)> _smallFonts = {
    'Roboto': (9.85, FontWeight.w500),
    'Open Sans': (9.4, FontWeight.w500),
    'Lato': (9.7, FontWeight.w400),
    'Poppins': (9.65, FontWeight.w500),
    'Montserrat': (10, FontWeight.w500),
    'Orbitron': (9.35, FontWeight.w500),
    'Lexend': (9.6, FontWeight.w400),
  };

  /// Sizes of the large fonts. With these, capital letters are 11 rows tall and
  /// their strokes match the LEDs best.
  static const Map<String, double> _largeFonts = {
    'Roboto': 15.1,
    'Open Sans': 15.7,
    'Lato': 15.3,
    'Poppins': 15.8,
    'Montserrat': 15.9,
    'Orbitron': 15.5,
    'Lexend': 15.6,
  };

  /// The style for drawing the text on the badge.
  ///
  /// Every variant that this uses has to be in `assets/fonts`, so that it is
  /// also there without a network connection.
  TextStyle get selectedTextStyle {
    final font = _selectedFont;
    if (font == null) return styleOf(null);
    switch (_textSize) {
      case BadgeTextSize.small:
        final (size, weight) = _smallFonts[font]!;
        return styleOf(font, fontSize: size, fontWeight: weight);
      case BadgeTextSize.medium:
        return styleOf(font);
      case BadgeTextSize.large:
        return styleOf(font, fontSize: _largeFonts[font]);
    }
  }

  /// The style of [font] at medium size, unless another size is given.
  static TextStyle styleOf(String? font,
      {double? fontSize, FontWeight? fontWeight}) {
    final style = TextStyle(
      fontSize: fontSize ?? (font == 'Orbitron' ? 10 : 12),
      fontWeight:
          fontWeight ?? (font == 'Poppins' ? FontWeight.w500 : FontWeight.w700),
      color: Colors.black,
    );
    return switch (font) {
      'Roboto' => GoogleFonts.roboto(textStyle: style),
      'Open Sans' => GoogleFonts.openSans(textStyle: style),
      'Lato' => GoogleFonts.lato(textStyle: style),
      'Poppins' => GoogleFonts.poppins(textStyle: style),
      'Montserrat' => GoogleFonts.montserrat(textStyle: style),
      'Orbitron' => GoogleFonts.orbitron(textStyle: style),
      'Lexend' => GoogleFonts.lexend(textStyle: style),
      _ => const TextStyle(fontSize: 12, color: Colors.black),
    };
  }

  static final Set<String> _loadedFamilies = {};

  /// Waits until the font of [style] can be drawn. Until then, text appears in
  /// a font of the system.
  static Future<void> ensureLoaded(TextStyle style) async {
    final family = style.fontFamily;
    if (family == null || _loadedFamilies.contains(family)) return;
    try {
      // This also waits for the downloaded fonts of other pages.
      await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Another font could not be downloaded. The ones here are in the app.
    }
    _loadedFamilies.add(family);
  }
}
