import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:badgemagic/others/badge_emojis.dart';
import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/clipart_image_processor.dart';
import 'package:badgemagic/others/data_to_bytearray_converter.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/glyph_fitter.dart';
import 'package:badgemagic/others/glyph_rasterizer.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:badgemagic/others/small_badge_font.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get_it/get_it.dart';

String getFontKey(
    String fontFamily, double fontSize, FontWeight weight, bool italic) {
  return '$fontFamily-${fontSize.round()}-${weight.value}-$italic';
}

class Converters {
  InlineImageProvider controllerData =
      GetIt.instance.get<InlineImageProvider>();
  DataToByteArrayConverter converter = DataToByteArrayConverter();
  ImageUtils imageUtils = ImageUtils();
  FileHelper fileHelper = FileHelper();

  static final Map<String, List<List<bool>>> _characterCache = {};

  /// A clipart in the message text, such as `<<07>>` or `<<100>>`.
  static final RegExp placeholder = RegExp(r'<<(\d{2,})>>');

  List<List<int>> _buildClipartMatrix(List<List<int>> imageData) {
    imageData = ClipartImageProcessor.normalizeClipartHeight(imageData);
    imageData = ClipartImageProcessor.trimEmptyPadding(imageData);
    if (imageData.isEmpty) return const [];
    return ClipartImageProcessor.addClipartSideMargins(imageData);
  }

  /// Loads the pixels of an image segment, which is an emoji or the clipart
  /// behind a `<<00>>` placeholder.
  Future<List<List<int>>> _loadSegmentImage(
      Map<String, dynamic> segment) async {
    final BadgeEmoji? emoji = segment['emoji'];
    if (emoji != null) {
      return controllerData.ledsOf(emoji) ??
          await imageUtils.generateLedHexMatrix(emoji.asset!);
    }

    final int index = segment['index'];
    final key = controllerData.imageCache.keys.firstWhere(
      (cacheKey) =>
          cacheKey == index ||
          (cacheKey is List && cacheKey.length > 1 && cacheKey[1] == index),
      orElse: () => index,
    );
    if (key is List) {
      final List<dynamic>? decodedData = await fileHelper.readFromFile(key[0]);
      return decodedData!
          .cast<List<dynamic>>()
          .map((row) => row.cast<int>())
          .toList();
    }
    return imageUtils.generateLedHexMatrix(controllerData.vectors[index]);
  }

  List<List<bool>> _charCodeToBoolMatrix(String hex) {
    return List.generate(11, (r) {
      final byte = int.parse(hex.substring(r * 2, r * 2 + 2), radix: 16);
      return List.generate(8, (c) => ((byte >> (7 - c)) & 1) == 1);
    });
  }

  List<List<bool>> _trimAndPadCharMatrix(List<List<bool>> matrix) {
    if (matrix.isEmpty || matrix[0].isEmpty) return matrix;
    final int height = matrix.length;
    final int width = matrix[0].length;
    int left = 0;
    while (left < width) {
      bool inked = false;
      for (int r = 0; r < height; r++) {
        if (matrix[r][left]) {
          inked = true;
          break;
        }
      }
      if (inked) break;
      left++;
    }
    if (left == width) {
      return List.generate(height, (_) => List.filled(3, false));
    }
    int right = width - 1;
    while (right > left) {
      bool inked = false;
      for (int r = 0; r < height; r++) {
        if (matrix[r][right]) {
          inked = true;
          break;
        }
      }
      if (inked) break;
      right--;
    }
    return List.generate(
        height, (r) => [...matrix[r].sublist(left, right + 1), false]);
  }

  List<String> _matrixToHex(List<List<bool>> matrix) {
    return List.generate(matrix.length, (i) {
      final binary = matrix[i].map((b) => b ? '1' : '0').join();
      return int.parse(binary, radix: 2).toRadixString(16).padLeft(2, '0');
    });
  }

  List<List<bool>>? _defaultFontMatrix(String char, BadgeTextSize size) {
    final hex = converter.charCodes[char];
    if (hex == null) return null;
    final medium = _charCodeToBoolMatrix(hex);
    return switch (size) {
      BadgeTextSize.small => SmallBadgeFont.glyph(char) ?? medium,
      BadgeTextSize.medium => medium,
      BadgeTextSize.large => GlyphFitter.stretchToFullHeight(char, medium),
    };
  }

  Future<List<List<bool>>> _customFontMatrix(
      String char, TextStyle style, BadgeTextSize size) async {
    if (size == BadgeTextSize.medium) {
      final matrixData = await renderTextToMatrix(char, style,
          hasDescender: 'ypgqj'.contains(char));
      return matrixData['matrix'];
    }

    // Draw with spare rows, then choose the rows that show the whole glyph.
    const baseline = GlyphFitter.badgeRows * 2;
    return GlyphFitter.cropToBadge(
      await _rasterize(char, style,
          rows: GlyphFitter.badgeRows * 3,
          baseline: baseline,
          litCoverage: size == BadgeTextSize.small ? 0.45 : 0.5),
      baseline: baseline - 1,
      targetBaseline: (GlyphFitter.badgeRows + size.capHeight) ~/ 2 - 1,
    );
  }

  /// Draws [char] many times larger than on the badge and picks its LEDs.
  Future<List<List<bool>>> _rasterize(String char, TextStyle style,
      {required int rows,
      required int baseline,
      required double litCoverage}) async {
    final cacheKey = '${style.fontFamily}-${style.fontSize}-$rows-$char';
    if (_characterCache[cacheKey] case final cached?) return cached;

    const scale = GlyphRasterizer.samplesPerLed;
    final painter = TextPainter(
      text: TextSpan(
        text: char,
        style: style.copyWith(fontSize: style.fontSize! * scale),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // One empty column on the left and two on the right.
    final width = ((painter.width / scale).ceil() + 3) * scale;
    final height = rows * scale;

    final recorder = ui.PictureRecorder();
    painter.paint(
      Canvas(recorder),
      Offset(
        scale.toDouble(),
        baseline * scale -
            painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
    painter.dispose();
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) {
      throw Exception('Failed to convert image to byte data.');
    }

    final ink = List.generate(
      height,
      (y) => List.generate(
          width, (x) => data.getUint8((y * width + x) * 4 + 3) / 255),
    );
    return _characterCache[cacheKey] =
        GlyphRasterizer.toLeds(ink, litCoverage: litCoverage);
  }

  Future<Map<String, dynamic>> renderTextToMatrix(
    String message,
    TextStyle textStyle, {
    int rows = 11,
    required bool hasDescender, // for characters like j, g, p, q, y
  }) async {
    final fontKey = getFontKey(
      textStyle.fontFamily ?? 'default',
      textStyle.fontSize ?? 14.0,
      textStyle.fontWeight ?? FontWeight.normal,
      textStyle.fontStyle == FontStyle.italic,
    );
    final cacheKey = '$fontKey-$message';

    if (_characterCache.containsKey(cacheKey)) {
      return {
        'matrix': _characterCache[cacheKey]!,
      };
    }

    int cols = 1;
    int scale = 1;
    TextPainter widthCheckPainter = TextPainter(
      text: TextSpan(
        text: message,
        style: textStyle.copyWith(
            color: Colors.black, fontSize: (textStyle.fontSize ?? 14) * scale),
      ),
      textDirection: TextDirection.ltr,
    );
    widthCheckPainter.layout();
    final rawWidth = widthCheckPainter.width;

    final actualCols = (rawWidth / scale).ceil().clamp(1, 16);

    cols = actualCols;

    final int width = cols * scale;
    final int height = rows * scale;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(
        recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));

    final Paint bgPaint = Paint()..color = Colors.white;
    canvas.drawRect(
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), bgPaint);

    final TextPainter textPainter = TextPainter(
      text: TextSpan(
        text: message,
        style: textStyle.copyWith(
            color: Colors.black, fontSize: (textStyle.fontSize ?? 14) * scale),
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout(maxWidth: width.toDouble());
    Offset offset;
    if (hasDescender) {
      final baselinePosition = height - 2;
      offset = Offset(
        0,
        baselinePosition -
            textPainter
                .computeDistanceToActualBaseline(TextBaseline.alphabetic),
      );
    } else {
      offset = Offset(
        0,
        (height - 1) -
            textPainter
                .computeDistanceToActualBaseline(TextBaseline.alphabetic),
      );
    }

    textPainter.paint(canvas, offset);

    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(width, height);
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.rawRgba);

    if (byteData == null) {
      throw Exception("Failed to convert image to byte data.");
    }
    final Uint8List data = byteData.buffer.asUint8List();

    List<List<bool>> matrix =
        List.generate(rows, (_) => List.generate(cols, (_) => false));
    for (int row = 0; row < rows; row++) {
      for (int col = 0; col < cols; col++) {
        final int pixelIndex = (row * width + col) * 4;

        if (pixelIndex + 3 < data.length) {
          final int r = data[pixelIndex];
          final int g = data[pixelIndex + 1];
          final int b = data[pixelIndex + 2];
          final int brightness = ((r + g + b) / 3).round();

          matrix[row][col] = brightness < 128;
        }
      }
    }

    _characterCache[cacheKey] = matrix;
    return {'matrix': matrix};
  }

  Future<List<String>> _processCustomFontMessage(
      String text, TextStyle style, BadgeTextSize size) async {
    try {
      List<Map<String, dynamic>> segments = [];
      String currentText = '';
      int i = 0;
      while (i < text.length) {
        if (placeholder.matchAsPrefix(text, i) case final match?) {
          if (currentText.isNotEmpty) {
            segments.add({'type': 'text', 'content': currentText});
            currentText = '';
          }
          segments.add({'type': 'image', 'index': int.parse(match.group(1)!)});
          i = match.end;
        } else if (BadgeEmojis.matchAt(text, i) case final match?) {
          if (currentText.isNotEmpty) {
            segments.add({'type': 'text', 'content': currentText});
            currentText = '';
          }
          segments.add({'type': 'image', 'emoji': match.emoji});
          i += match.length;
        } else if (text[i] == '|') {
          if (currentText.trim().isNotEmpty) {
            segments.add({'type': 'text', 'content': currentText.trim()});
            currentText = '';
          }
          segments.add({'type': 'frame_break'});
          i++;
        } else {
          currentText += text[i];
          i++;
        }
      }
      if (currentText.isNotEmpty) {
        String content = text.contains('|') ? currentText.trim() : currentText;
        if (content.isNotEmpty) {
          segments.add({'type': 'text', 'content': content});
        }
      }

      final bool hasFrameBreak =
          segments.any((s) => s['type'] == 'frame_break');
      List<List<bool>> combinedMatrix = List.generate(11, (_) => []);
      int frameStartCol = 0;

      for (var segment in segments) {
        if (segment['type'] == 'frame_break') {
          _padMatrixToNextFrame(combinedMatrix);
          frameStartCol = combinedMatrix[0].length;
        } else if (segment['type'] == 'text') {
          String text = segment['content'];
          for (int i = 0; i < text.length; i++) {
            String char = text[i];
            final charMatrix = _trimAndPadCharMatrix(
                await _customFontMatrix(char, style, size));
            final charWidth = charMatrix.isNotEmpty ? charMatrix[0].length : 0;
            if (hasFrameBreak &&
                combinedMatrix[0].length - frameStartCol + charWidth > 44) {
              _padMatrixToNextFrame(combinedMatrix);
              frameStartCol = combinedMatrix[0].length;
            }
            for (int row = 0; row < 11; row++) {
              combinedMatrix[row].addAll(charMatrix[row]);
            }
          }
        } else if (segment['type'] == 'image') {
          final imageData = await _loadSegmentImage(segment);
          final clipartMatrix = _buildClipartMatrix(imageData);
          if (clipartMatrix.isEmpty) continue;
          if (hasFrameBreak) {
            frameStartCol = _makeRoomInFrame(
                combinedMatrix, frameStartCol, clipartMatrix[0].length);
          }
          for (int row = 0; row < 11; row++) {
            combinedMatrix[row].addAll(clipartMatrix[row].map((v) => v == 1));
          }
        }
      }

      if (hasFrameBreak) {
        _padMatrixToNextFrame(combinedMatrix);
      }

      int totalColumns =
          combinedMatrix.isNotEmpty ? combinedMatrix[0].length : 0;
      if (totalColumns % 8 != 0) {
        int paddingNeeded = 8 - (totalColumns % 8);
        final padding = List.filled(paddingNeeded, false);
        for (var row in combinedMatrix) {
          row.addAll(padding);
        }
      }

      List<String> allHexStrings = [];
      int segmentsCount =
          combinedMatrix.isNotEmpty ? combinedMatrix[0].length ~/ 8 : 0;

      for (int seg = 0; seg < segmentsCount; seg++) {
        final startCol = seg * 8;
        final endCol = startCol + 8;
        final segmentMatrix = List.generate(
            11, (row) => combinedMatrix[row].sublist(startCol, endCol));

        final List<String> hexBytes = _matrixToHex(segmentMatrix);
        final String segmentHex = hexBytes.join();
        allHexStrings.add(segmentHex);
      }

      return allHexStrings;
    } catch (e, stacktrace) {
      logger.e("Error processing custom font message",
          error: e, stackTrace: stacktrace);
      return [];
    }
  }

  Future<List<String>> messageTohex(String message, bool isInverted) async {
    if (message.isEmpty) return [];

    final fontProvider = GetIt.instance<FontProvider>();
    final textSize = fontProvider.textSize;

    final List<String> hexStrings;
    if (fontProvider.selectedFont != null) {
      final style = fontProvider.selectedTextStyle;
      await FontProvider.ensureLoaded(style);
      hexStrings = await _processCustomFontMessage(message, style, textSize);
    } else {
      hexStrings = await _processDefaultFont(message, textSize);
    }

    if (isInverted) {
      return _processInversion(hexStrings);
    }

    return hexStrings;
  }

  /// Starts a new frame if an image of [width] columns does not fit in the
  /// current one, and returns the column where its frame starts.
  int _makeRoomInFrame(
      List<List<bool>> combinedMatrix, int frameStartCol, int width) {
    final int end = combinedMatrix[0].length;
    if (end == frameStartCol || end - frameStartCol + width <= 44) {
      return frameStartCol;
    }
    final isBlank = combinedMatrix
        .every((row) => !row.sublist(frameStartCol, end).contains(true));
    if (isBlank) {
      // Drop leading spaces instead of showing an empty frame.
      for (final row in combinedMatrix) {
        row.length = frameStartCol;
      }
      return frameStartCol;
    }
    _padMatrixToNextFrame(combinedMatrix);
    return combinedMatrix[0].length;
  }

  void _padMatrixToNextFrame(
    List<List<bool>> combinedMatrix, {
    int badgeScreenWidth = 48,
  }) {
    if (combinedMatrix.isEmpty) return;
    final currentWidth = combinedMatrix[0].length;

    int paddingNeeded;
    if (currentWidth == 0) {
      paddingNeeded = badgeScreenWidth;
    } else if (currentWidth % badgeScreenWidth == 0) {
      paddingNeeded = 0;
    } else {
      paddingNeeded = badgeScreenWidth - (currentWidth % badgeScreenWidth);
    }
    if (paddingNeeded == 0) return;

    final emptyCol = List<bool>.filled(11, false);
    for (int p = 0; p < paddingNeeded; p++) {
      for (int row = 0; row < 11; row++) {
        combinedMatrix[row].add(emptyCol[row]);
      }
    }
  }

  Future<List<String>> _processDefaultFont(
      String text, BadgeTextSize size) async {
    List<Map<String, dynamic>> segments = [];
    String currentText = '';

    int i = 0;
    while (i < text.length) {
      if (placeholder.matchAsPrefix(text, i) case final match?) {
        if (currentText.isNotEmpty) {
          segments.add({'type': 'text', 'content': currentText});
          currentText = '';
        }
        segments.add({'type': 'image', 'index': int.parse(match.group(1)!)});
        i = match.end;
      } else if (BadgeEmojis.matchAt(text, i) case final match?) {
        if (currentText.isNotEmpty) {
          segments.add({'type': 'text', 'content': currentText});
          currentText = '';
        }
        segments.add({'type': 'image', 'emoji': match.emoji});
        i += match.length;
      } else if (text[i] == '|') {
        if (currentText.trim().isNotEmpty) {
          segments.add({'type': 'text', 'content': currentText.trim()});
          currentText = '';
        }
        segments.add({'type': 'frame_break'});
        i++;
      } else {
        currentText += text[i];
        i++;
      }
    }
    if (currentText.isNotEmpty) {
      String content = text.contains('|') ? currentText.trim() : currentText;
      if (content.isNotEmpty) {
        segments.add({'type': 'text', 'content': content});
      }
    }

    final bool hasFrameBreak = segments.any((s) => s['type'] == 'frame_break');
    List<List<bool>> combinedMatrix = List.generate(11, (_) => []);
    int frameStartCol = 0;

    for (var segment in segments) {
      if (segment['type'] == 'frame_break') {
        _padMatrixToNextFrame(combinedMatrix);
        frameStartCol = combinedMatrix[0].length;
      } else if (segment['type'] == 'text') {
        String segmentText = segment['content'];
        for (final char in segmentText.split('')) {
          final glyph = _defaultFontMatrix(char, size);
          if (glyph == null) continue;
          final charMatrix = _trimAndPadCharMatrix(glyph);
          final charWidth = charMatrix.isNotEmpty ? charMatrix[0].length : 0;
          if (hasFrameBreak &&
              combinedMatrix[0].length - frameStartCol + charWidth > 44) {
            _padMatrixToNextFrame(combinedMatrix);
            frameStartCol = combinedMatrix[0].length;
          }
          for (int row = 0; row < 11; row++) {
            combinedMatrix[row].addAll(charMatrix[row]);
          }
        }
      } else if (segment['type'] == 'image') {
        final imageData = await _loadSegmentImage(segment);
        final clipartMatrix = _buildClipartMatrix(imageData);
        if (clipartMatrix.isEmpty) continue;
        if (hasFrameBreak) {
          frameStartCol = _makeRoomInFrame(
              combinedMatrix, frameStartCol, clipartMatrix[0].length);
        }
        for (int row = 0; row < 11; row++) {
          combinedMatrix[row].addAll(clipartMatrix[row].map((v) => v == 1));
        }
      }
    }

    if (hasFrameBreak) {
      _padMatrixToNextFrame(combinedMatrix);
    }

    if (combinedMatrix[0].isEmpty) return const [];
    final width = combinedMatrix[0].length;
    if (width % 8 != 0) {
      final pad = List<bool>.filled(8 - width % 8, false);
      for (final row in combinedMatrix) {
        row.addAll(pad);
      }
    }

    final segmentsCount = combinedMatrix[0].length ~/ 8;
    return List.generate(segmentsCount, (seg) {
      final segmentMatrix = List.generate(
          11, (row) => combinedMatrix[row].sublist(seg * 8, seg * 8 + 8));
      return _matrixToHex(segmentMatrix).join();
    });
  }

  List<String> _processInversion(List<String> hexStrings) {
    final inverted = invertHex(hexStrings.join()).split('');
    return padHexString(inverted);
  }

  static List<String> convertBitmapToLEDHex(List<List<int>> image, bool trim) {
    int height = image.length;
    int width = image.isNotEmpty ? image[0].length : 0;

    int finalSum = 0;

    for (int j = 0; j < width; j++) {
      int sum = 0;
      for (int i = 0; i < height; i++) {
        sum += image[i][j];
      }
      if (sum == 0 && trim) {
        for (int i = 0; i < height; i++) {
          image[i][j] = -1;
        }
      } else {
        finalSum += j;
        break;
      }
    }

    for (int j = width - 1; j >= 0; j--) {
      int sum = 0;
      for (int i = 0; i < height; i++) {
        sum += image[i][j];
      }
      if (sum == 0 && trim) {
        for (int i = 0; i < height; i++) {
          image[i][j] = -1;
        }
      } else {
        finalSum += (height - j - 1);
        break;
      }
    }

    int diff = 0;
    if ((height - finalSum) % 8 > 0) {
      diff = 8 - (height - finalSum) % 8;
    }

    int rOff = (diff / 2).floor();
    int lOff = (diff / 2).ceil();

    List<List<int>> list =
        List.generate(height, (i) => List.filled(width + rOff + lOff, 0));

    for (int i = 0; i < height; i++) {
      int k = 0;
      for (int j = 0; j < rOff; j++) {
        list[i][k++] = 0;
      }
      for (int j = 0; j < width; j++) {
        if (image[i][j] != -1) {
          list[i][k++] = image[i][j];
        }
      }
      for (int j = 0; j < lOff; j++) {
        list[i][k++] = 0;
      }
    }

    List<String> allHexs = [];
    for (int i = 0; i < list[0].length ~/ 8; i++) {
      StringBuffer lineHex = StringBuffer();

      for (int k = 0; k < height; k++) {
        StringBuffer stBuilder = StringBuffer();

        for (int j = i * 8; j < i * 8 + 8; j++) {
          stBuilder.write(list[k][j]);
        }

        String hex = int.parse(stBuilder.toString(), radix: 2)
            .toRadixString(16)
            .padLeft(2, '0');
        lineHex.write(hex);
      }

      allHexs.add(lineHex.toString());
    }
    return allHexs;
  }

  static String invertHex(String hex) {
    StringBuffer invertedHex = StringBuffer();
    for (int i = 0; i < hex.length; i++) {
      String invertedHexDigit =
          (~int.parse(hex[i], radix: 16) & 0xF).toRadixString(16).toUpperCase();
      invertedHex.write(invertedHexDigit);
    }
    return invertedHex.toString();
  }

  List<String> padHexString(List<String> hexString) {
    List<List<int>> hexArray = hexStringToBool(hexString.join()).map((e) {
      return e.map((e) => e ? 1 : 0).toList();
    }).toList();

    for (int i = 0; i < hexArray.length; i++) {
      hexArray[i].insert(0, 1);
      hexArray[i].add(1);
    }

    return convertBitmapToLEDHex(hexArray, true);
  }
}
