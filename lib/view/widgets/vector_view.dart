import 'dart:math' as math;

import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/badge_emojis.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const List<List<String>> _clipartGroups = [
  [
    'smile_face',
    'face',
    'sad_face',
    'expressionless',
    'without_mouth',
    'mustache',
  ],
  ['thumbs_up', 'thumb_up', 'thumb_down'],
  ['heart_filled', 'heart'],
  ['star_outline', 'star'],
  [
    'up_arrow',
    'down_arrow',
    'left_arrow',
    'right_arrow',
    'arrow_left',
    'north_east_arrow',
    'north_west_arrow',
    'south_east_arrow',
    'south_west_arrow',
    'arrow',
    'subdirectory',
  ],
  ['play_pause', 'play', 'pause'],
  ['music'],
  ['clock'],
  ['sun', 'moon', 'lightning', 'bolt'],
  ['check', 'tick', 'cross', 'block', 'info'],
  ['diamond', 'hexagon', 'square', 'triangle', 'bar'],
  ['mail', 'bell', 'camera', 'flag', 'home', 'gift'],
  ['invader', 'oneup', 'spider', 'mushroom', 'apple'],
  ['mix', 'dustbin'],
];

const Set<String> _hiddenDuplicateAssets = {
  'assets/vectors/clip_arrow_left.svg',
  'assets/vectors/clip_thumbs_up.SVG',
  // Replaced by the 📷 drawing. Saved badges can still refer to it.
  'assets/vectors/clip_camera.SVG',
};

List<int> _groupRank(String assetPath) {
  final name = assetPath.toLowerCase();
  for (int g = 0; g < _clipartGroups.length; g++) {
    final keywords = _clipartGroups[g];
    for (int k = 0; k < keywords.length; k++) {
      if (name.contains(keywords[k])) {
        return [g, k];
      }
    }
  }
  return [_clipartGroups.length, 0];
}

class VectorGridView extends StatefulWidget {
  final ScrollController? controller;
  final InlineImageProvider editor;

  const VectorGridView({super.key, this.controller, required this.editor});

  @override
  State<VectorGridView> createState() => _VectorGridViewState();
}

class _VectorGridViewState extends State<VectorGridView> {
  late final ScrollController _scrollController;
  late final TextEditingController _messageController;
  Set<int> _selectedIndices = {};
  Set<BadgeEmoji> _selectedEmojis = {};

  static final RegExp _placeholderRegExp = RegExp(r'<<(\d+)>>');

  @override
  void initState() {
    super.initState();
    _scrollController = widget.controller ?? ScrollController();
    _messageController = widget.editor.getController();
    _messageController.addListener(_updateSelectionFromText);
    _updateSelectionFromText();
  }

  void _updateSelectionFromText() {
    final indices = _placeholderRegExp
        .allMatches(_messageController.text)
        .map((m) => int.parse(m.group(1)!))
        .toSet();
    final emojis = BadgeEmojis.findAll(_messageController.text);
    if (!setEquals(indices, _selectedIndices) ||
        !setEquals(emojis, _selectedEmojis)) {
      setState(() {
        _selectedIndices = indices;
        _selectedEmojis = emojis;
      });
    }
  }

  int _indexForKey(dynamic key) {
    if (key is int) return key;
    if (key is List && key.length > 1 && key[1] is int) return key[1] as int;
    return -1;
  }

  int _columnsForWidth(double width) {
    if (width < 300) return (width / 48).round().clamp(3, 6);
    if (width <= 520) return 7;
    return (width / 54).round();
  }

  @override
  void dispose() {
    _messageController.removeListener(_updateSelectionFromText);
    if (widget.controller == null) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inlineImageProvider = Provider.of<InlineImageProvider>(context);
    final vectors = inlineImageProvider.vectors;
    String pathFor(int key) => key < vectors.length ? vectors[key] : '';

    final allKeys = inlineImageProvider.imageCache.keys.toList();

    final savedKeys = allKeys
        .whereType<List>()
        .where((key) => inlineImageProvider.clipartsCache[key.first] != null)
        .toList()
      ..sort((a, b) {
        final aId = a.isNotEmpty ? a.first.toString() : '';
        final bId = b.isNotEmpty ? b.first.toString() : '';
        return bId.compareTo(aId);
      });

    final defaultKeys = allKeys
        .whereType<int>()
        .where((key) => key < vectors.length)
        .where((key) => !_hiddenDuplicateAssets.contains(pathFor(key)))
        .toList()
      ..sort((a, b) {
        final ra = _groupRank(pathFor(a));
        final rb = _groupRank(pathFor(b));
        if (ra[0] != rb[0]) return ra[0].compareTo(rb[0]);
        if (ra[1] != rb[1]) return ra[1].compareTo(rb[1]);
        return pathFor(a).compareTo(pathFor(b));
      });

    // The new faces follow the face cliparts, which are the first group.
    final faceKeys =
        defaultKeys.where((key) => _groupRank(pathFor(key)).first == 0);
    final keys = <dynamic>[
      ...savedKeys,
      ...faceKeys,
      ...BadgeEmojis.smileys,
      ...defaultKeys.skip(faceKeys.length),
      ...BadgeEmojis.objects,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final int crossAxisCount = _columnsForWidth(constraints.maxWidth);
        return GridView.builder(
          controller: _scrollController,
          shrinkWrap: true,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(right: 4.0),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 1.0,
            crossAxisSpacing: 2.0,
            mainAxisSpacing: 2.0,
          ),
          itemCount: keys.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return GestureDetector(
                onTap: () {
                  Navigator.pushNamed(context, '/drawBadge');
                },
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  surfaceTintColor: colorSurface,
                  color: colorSurface,
                  elevation: 2,
                  child: Center(
                    child: Icon(
                      Icons.add_circle_outline_rounded,
                      color: colorPrimary,
                    ),
                  ),
                ),
              );
            }

            final imageKey = keys[index - 1];

            final emoji = imageKey is BadgeEmoji ? imageKey : null;
            final leds = switch (imageKey) {
              BadgeEmoji() => imageKey.matrix,
              int() => inlineImageProvider.vectorMatrices[imageKey],
              _ => inlineImageProvider.clipartsCache[imageKey[0]],
            };

            if (leds == null) {
              return const SizedBox.shrink();
            }

            return _PickerTile(
              isSelected: emoji != null
                  ? _selectedEmojis.contains(emoji)
                  : _selectedIndices.contains(_indexForKey(imageKey)),
              onTap: () => emoji != null
                  ? widget.editor.insertText(emoji.characters.first)
                  : widget.editor.insertInlineImage(imageKey),
              child: Semantics(
                label: emoji?.characters.first,
                child: LedImage(leds),
              ),
            );
          },
        );
      },
    );
  }
}

class _PickerTile extends StatelessWidget {
  final bool isSelected;
  final VoidCallback onTap;
  final Widget child;

  const _PickerTile({
    required this.isSelected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          side: isSelected
              ? BorderSide(color: colorTextSecondary, width: 2)
              : BorderSide.none,
        ),
        surfaceTintColor: colorSurface,
        color: isSelected ? colorBorder : colorSurface,
        elevation: isSelected ? 4 : 2,
        child: Padding(
          padding: const EdgeInsets.all(2.0),
          child: child,
        ),
      ),
    );
  }
}

/// Shows a drawing the way the badge does, with the same LED size for every
/// drawing that is not wider than [_minColumns].
class LedImage extends StatelessWidget {
  final List<List<int>> leds;

  const LedImage(this.leds, {super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: _LedPainter(leds, MediaQuery.devicePixelRatioOf(context)),
      );
}

class _LedPainter extends CustomPainter {
  static const int _minColumns = 13;
  static const int _minRows = 11;

  final List<List<int>> leds;
  final double devicePixelRatio;

  const _LedPainter(this.leds, this.devicePixelRatio);

  @override
  void paint(Canvas canvas, Size size) {
    final columns = leds.first.length;
    double snap(double length) =>
        (length * devicePixelRatio).floorToDouble() / devicePixelRatio;

    // Whole device pixels keep all LEDs the same size.
    final fitted = math.min(size.width / math.max(columns, _minColumns),
        size.height / math.max(leds.length, _minRows));
    final cell = math.max(snap(fitted), 1 / devicePixelRatio);
    final left = snap((size.width - columns * cell) / 2);
    final top = snap((size.height - leds.length * cell) / 2);
    final path = Path();
    for (int y = 0; y < leds.length; y++) {
      for (int x = 0; x < columns; x++) {
        if (leds[y][x] == 0) continue;
        path.addRect(
            Rect.fromLTWH(left + x * cell, top + y * cell, cell, cell));
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_LedPainter oldDelegate) =>
      oldDelegate.leds != leds ||
      oldDelegate.devicePixelRatio != devicePixelRatio;
}
