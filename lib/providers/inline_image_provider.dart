import 'package:badgemagic/others/badge_emojis.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/clipart_image_processor.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class InlineImageProvider extends ChangeNotifier {
  InlineImageProvider();

  // Share the library but keep cursor, controller and frame selection local.
  InlineImageProvider.forEditor(InlineImageProvider library) {
    vectors = library.vectors;
    imageCache = library.imageCache;
    vectorMatrices = library.vectorMatrices;
    clipartsCache = library.clipartsCache;
  }

  Future<void> reloadSavedBadgeCache() async {
    savedBadgeCache = await FileHelper.readBadgeFiles();
    notifyListeners();
  }

  bool isCacheInitialized = false;

  List<MapEntry<String, Map<String, dynamic>>> savedBadgeCache = [];

  Set<int> availableKeys = {};

  bool isBackSpacePressed = false;

  void setBackSpacePressed(bool value) {
    isBackSpacePressed = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });
  }

  bool isSavedBadgeData = false;

  List<String> vectors = [];

  Map<String, List<List<int>>?> clipartsCache = {};

  void setIsSavedBadgeData(bool value) {
    isSavedBadgeData = value;
    notifyListeners();
  }

  bool getIsSavedBadgeData() => isSavedBadgeData;

  Future<void> initVectors() async {
    vectors.clear();
    try {
      final manifestContent =
          await AssetManifest.loadFromAssetBundle(rootBundle);
      final vectorAssets = manifestContent
          .listAssets()
          .where((key) => key.startsWith('assets/vectors/'))
          .toList();
      vectors.addAll(vectorAssets);
      notifyListeners();
    } catch (e) {
      logger.e('Error loading asset manifest: $e');
    }
  }

  int controllerLength = 0;

  ImageUtils imageUtils = ImageUtils();

  TextEditingController message = TextEditingController();

  TextEditingController? activeFrameController;

  String? savedMultiFrameText;

  int? savedActiveFrameIndex;

  TextEditingController getController() => message;

  /// Text and movement that a running scene replaces, if there was a text.
  ({String text, int motion})? hiddenText;

  /// Empties the text field for a scene and remembers what was in it.
  void hideText({required int motion}) {
    final text = message.text;
    hiddenText = text.trim().isEmpty ? null : (text: text, motion: motion);
    message.clear();
  }

  /// Puts the text from before the scene back and returns whether there was one.
  ///
  /// The editor then leaves the scene, as it does for any new text.
  bool restoreText() {
    final hidden = hiddenText;
    if (hidden == null) return false;
    message.value = TextEditingValue(
      text: hidden.text,
      selection: TextSelection.collapsed(offset: hidden.text.length),
    );
    return true;
  }

  late int selectedVector;

  BuildContext? context;

  void setContext(BuildContext context) {
    this.context = context;
  }

  BuildContext? get getContext => context;

  Map<Object, Uint8List?> imageCache = {};

  /// The LEDs of each built-in clipart, by its index in [vectors].
  Map<int, List<List<int>>> vectorMatrices = {};

  /// The LEDs that [emoji] lights up, or null while cliparts are loading.
  List<List<int>>? ledsOf(BadgeEmoji emoji) =>
      emoji.matrix ?? vectorMatrices[vectors.indexOf(emoji.asset!)];

  void notify() {
    notifyListeners();
  }

  void removeFromCache(String filename) {
    imageCache.removeWhere(
      (key, value) => key is List && key.isNotEmpty && key[0] == filename,
    );
    logger.d('Removed from cache: $filename');
    notifyListeners();
  }

  Future<void>? _loading;
  Future<void> generateImageCache() =>
      _loading ??= _generateImageCache().whenComplete(() => _loading = null);

  Future<void> _generateImageCache() async {
    imageCache.clear();
    FileHelper fileHelper = FileHelper();
    await initVectors();
    for (int x = 0; x < vectors.length; x++) {
      final matrix = await imageUtils.generateLedHexMatrix(vectors[x]);
      vectorMatrices[x] = matrix;
      imageCache[x] = await imageUtils
          .convert2DListToUint8List(ClipartImageProcessor.enlarge(matrix, 6));
    }
    await fileHelper.loadImageCacheFromFiles();
    isCacheInitialized = true;
    notifyListeners();
  }

  void insertInlineImage(Object key) {
    int index = 0;
    if (key is int) {
      index = key;
    } else if (key is List) {
      index = key[1];
    }
    logger.d('Inserting image at index: $index');
    insertText(index < 10 ? '<<0$index>>' : '<<$index>>');
  }

  /// Inserts [text] at the cursor of the active text field.
  void insertText(String text) {
    // Text that a scene hides comes back instead of getting lost.
    if (activeFrameController == null && message.text.isEmpty) restoreText();
    final target = activeFrameController ?? message;
    int cursorPos =
        target.selection.baseOffset == -1 ? 0 : target.selection.baseOffset;
    String beforeCursor = target.text.substring(0, cursorPos);
    String afterCursor = target.text.substring(cursorPos);
    target.text = beforeCursor + text + afterCursor;
    target.selection = TextSelection.fromPosition(
        TextPosition(offset: cursorPos + text.length));
  }
}
