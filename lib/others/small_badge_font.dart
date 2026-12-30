/// A 5x7 pixel font for small text in the default font.
///
/// Capital letters cover the rows 2 to 8 of the badge, which leaves two rows
/// above for accents and two rows below for descenders.
class SmallBadgeFont {
  static const int _badgeRows = 11;
  static const int _columns = 5;
  static const int _capTop = 2;
  static const int _descenderTop = 9;

  /// Returns the pixels of [char], or null if the font does not contain it.
  static List<List<bool>>? glyph(String char) {
    final accented = _accentedGlyphs[char];
    final base = _glyphs[accented?.$1 ?? char];
    if (base == null) return null;

    final rows = List<int>.filled(_badgeRows, 0);
    _drawRows(rows, base, _capTop);
    if (accented != null) {
      final mark = accented.$2;
      if (mark == _Mark.cedilla) {
        _drawRows(rows, mark.tall, _descenderTop);
      } else if (base.startsWith('0000')) {
        _drawRows(rows, mark.low, 1);
      } else {
        _drawRows(rows, mark.tall, 0);
      }
    }
    return [
      for (final row in rows)
        [for (int c = _columns - 1; c >= 0; c--) (row >> c) & 1 == 1],
    ];
  }

  static void _drawRows(List<int> rows, String hex, int top) {
    for (int i = 0; i < hex.length ~/ 2; i++) {
      rows[top + i] |= int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
  }

  /// Two hex digits per row, for seven rows or nine rows with a descender.
  static const Map<String, String> _glyphs = {
    '0': '0E11131519110E',
    '1': '040C040404040E',
    '2': '0E11010204081F',
    '3': '1F02040201110E',
    '4': '02060A121F0202',
    '5': '1F101E0101110E',
    '6': '0608101E11110E',
    '7': '1F010204080808',
    '8': '0E11110E11110E',
    '9': '0E11110F01020C',
    '#': '0A0A1F0A1F0A0A',
    '&': '0C12140815120D',
    '_': '00000000000000001F',
    '-': '0000001F000000',
    '?': '0E110102040004',
    '@': '0E11010D15150E',
    '(': '02040808080402',
    ')': '08040202020408',
    '=': '00001F001F0000',
    '+': '0004041F040400',
    '!': '04040404040004',
    '\'': '04040800000000',
    ':': '000C0C000C0C00',
    '%': '18190204081303',
    '/': '00010204081000',
    '"': '0A0A0A00000000',
    '[': '0E08080808080E',
    ']': '0E02020202020E',
    ' ': '00000000000000',
    '*': '0004150E150400',
    ',': '00000000000C0C0408',
    '.': '00000000000C0C',
    '\$': '040F140E051E04',
    '~': '00000815020000',
    '{': '02040408040402',
    '}': '08040402040408',
    '<': '02040810080402',
    '>': '08040201020408',
    '^': '040A1100000000',
    '`': '08040200000000',
    ';': '000C0C00000C0C0408',
    '\\': '00100804020100',
    '|': '04040404040404',
    'a': '00000E010F110F',
    'b': '1010161911111E',
    'c': '00000E1110110E',
    'd': '01010D1311110F',
    'e': '00000E111F100E',
    'f': '0609081C080808',
    'g': '00000F1111110F010E',
    'h': '10101619111111',
    'i': '04000C0404040E',
    'j': '02000602020202120C',
    'k': '10101214181412',
    'l': '0C04040404040E',
    'm': '00001A15151515',
    'n': '00001619111111',
    'o': '00000E1111110E',
    'p': '00001E1111111E1010',
    'q': '00000F1111110F0101',
    'r': '00001619101010',
    's': '00000F100E011E',
    't': '08081C08080906',
    'u': '0000111111130D',
    'v': '00001111110A04',
    'w': '0000111115150A',
    'x': '0000110A040A11',
    'y': '0000111111110F010E',
    'z': '00001F0204081F',
    'A': '0E1111111F1111',
    'B': '1E11111E11111E',
    'C': '0E11101010110E',
    'D': '1C12111111121C',
    'E': '1F10101E10101F',
    'F': '1F10101E101010',
    'G': '0E11101711110F',
    'H': '1111111F111111',
    'I': '0E04040404040E',
    'J': '0702020202120C',
    'K': '11121418141211',
    'L': '1010101010101F',
    'M': '111B1515111111',
    'N': '11111915131111',
    'O': '0E11111111110E',
    'P': '1E11111E101010',
    'Q': '0E11111115120D',
    'R': '1E11111E141211',
    'S': '0F10100E01011E',
    'T': '1F040404040404',
    'U': '1111111111110E',
    'V': '11111111110A04',
    'W': '1111111515150A',
    'X': '11110A040A1111',
    'Y': '1111110A040404',
    'Z': '1F01020408101F',
    'ı': '00000C0404040E',
  };

  static const Map<String, (String, _Mark)> _accentedGlyphs = {
    'Á': ('A', _Mark.acute),
    'É': ('E', _Mark.acute),
    'Í': ('I', _Mark.acute),
    'Ó': ('O', _Mark.acute),
    'Ú': ('U', _Mark.acute),
    'Ý': ('Y', _Mark.acute),
    'á': ('a', _Mark.acute),
    'é': ('e', _Mark.acute),
    'í': ('ı', _Mark.acute),
    'ó': ('o', _Mark.acute),
    'ú': ('u', _Mark.acute),
    'ý': ('y', _Mark.acute),
    'À': ('A', _Mark.grave),
    'È': ('E', _Mark.grave),
    'Ì': ('I', _Mark.grave),
    'Ò': ('O', _Mark.grave),
    'Ù': ('U', _Mark.grave),
    'à': ('a', _Mark.grave),
    'è': ('e', _Mark.grave),
    'ì': ('ı', _Mark.grave),
    'ò': ('o', _Mark.grave),
    'ù': ('u', _Mark.grave),
    'Â': ('A', _Mark.circumflex),
    'Ê': ('E', _Mark.circumflex),
    'Î': ('I', _Mark.circumflex),
    'Ô': ('O', _Mark.circumflex),
    'Û': ('U', _Mark.circumflex),
    'â': ('a', _Mark.circumflex),
    'ê': ('e', _Mark.circumflex),
    'î': ('ı', _Mark.circumflex),
    'ô': ('o', _Mark.circumflex),
    'û': ('u', _Mark.circumflex),
    'Ä': ('A', _Mark.diaeresis),
    'Ë': ('E', _Mark.diaeresis),
    'Ï': ('I', _Mark.diaeresis),
    'Ö': ('O', _Mark.diaeresis),
    'Ü': ('U', _Mark.diaeresis),
    'Ÿ': ('Y', _Mark.diaeresis),
    'ä': ('a', _Mark.diaeresis),
    'ë': ('e', _Mark.diaeresis),
    'ï': ('ı', _Mark.diaeresis),
    'ö': ('o', _Mark.diaeresis),
    'ü': ('u', _Mark.diaeresis),
    'ÿ': ('y', _Mark.diaeresis),
    'Å': ('A', _Mark.ring),
    'Ů': ('U', _Mark.ring),
    'å': ('a', _Mark.ring),
    'ů': ('u', _Mark.ring),
    'Ő': ('O', _Mark.doubleAcute),
    'Ű': ('U', _Mark.doubleAcute),
    'ő': ('o', _Mark.doubleAcute),
    'ű': ('u', _Mark.doubleAcute),
    'Ñ': ('N', _Mark.tilde),
    'ñ': ('n', _Mark.tilde),
    'Ě': ('E', _Mark.caron),
    'Č': ('C', _Mark.caron),
    'Ď': ('D', _Mark.caron),
    'Ň': ('N', _Mark.caron),
    'Ř': ('R', _Mark.caron),
    'Š': ('S', _Mark.caron),
    'Ť': ('T', _Mark.caron),
    'Ž': ('Z', _Mark.caron),
    'ě': ('e', _Mark.caron),
    'č': ('c', _Mark.caron),
    'ď': ('d', _Mark.caron),
    'ň': ('n', _Mark.caron),
    'ř': ('r', _Mark.caron),
    'š': ('s', _Mark.caron),
    'ť': ('t', _Mark.caron),
    'ž': ('z', _Mark.caron),
    'Ç': ('C', _Mark.cedilla),
    'ç': ('c', _Mark.cedilla),
  };
}

enum _Mark {
  acute('0204', '0204'),
  grave('0804', '0804'),
  circumflex('040A', '040A'),
  diaeresis('0A00', '000A'),
  ring('040A', '040A04'),
  doubleAcute('050A', '050A'),
  tilde('0D16', '0D16'),
  caron('0A04', '0A04'),
  cedilla('0408', '0408');

  const _Mark(this.tall, this.low);

  /// Rows to draw directly above a tall letter.
  final String tall;

  /// Rows to draw above a lowercase letter without an ascender.
  final String low;
}
