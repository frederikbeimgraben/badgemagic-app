import 'dart:async';
import 'dart:math' as math;

import 'package:badgemagic/badge_animation/ani_equalizer.dart';
import 'package:badgemagic/badge_animation/ani_feet.dart';
import 'package:badgemagic/badge_animation/ani_pacman.dart';
import 'package:badgemagic/badge_animation/animation_abstract.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/image_utils.dart';
import 'package:badgemagic/l10n/app_localizations.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/theme/app_radius.dart';
import 'package:badgemagic/view/widgets/loop_animation_items.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';

const List<Map<String, String>> presetGifs = [
  {'path': 'assets/gifs/bounce.gif'},
  {'path': 'assets/gifs/coffee.gif'},
  {'path': 'assets/gifs/cosmic_cat.gif'},
  {'path': 'assets/gifs/dino_run.gif'},
  {'path': 'assets/gifs/dvd.gif'},
  {'path': 'assets/gifs/ghost.gif'},
  {'path': 'assets/gifs/invader.gif'},
  {'path': 'assets/gifs/rain.gif'},
  {'path': 'assets/gifs/rocket.gif'},
  {'path': 'assets/gifs/skull.gif'},
  {'path': 'assets/gifs/smiley.gif'},
  {'path': 'assets/gifs/wave.gif'},
];

String localizedGifLabel(AppLocalizations l10n, String path) {
  switch (path) {
    case 'assets/gifs/bounce.gif':
      return l10n.gifBounce;
    case 'assets/gifs/coffee.gif':
      return l10n.gifCoffee;
    case 'assets/gifs/cosmic_cat.gif':
      return l10n.gifCosmicCat;
    case 'assets/gifs/dino_run.gif':
      return l10n.gifDinoRun;
    case 'assets/gifs/dvd.gif':
      return l10n.gifDvd;
    case 'assets/gifs/ghost.gif':
      return l10n.gifGhost;
    case 'assets/gifs/invader.gif':
      return l10n.gifInvader;
    case 'assets/gifs/rain.gif':
      return l10n.gifRain;
    case 'assets/gifs/rocket.gif':
      return l10n.gifRocket;
    case 'assets/gifs/skull.gif':
      return l10n.gifSkull;
    case 'assets/gifs/smiley.gif':
      return l10n.gifSmiley;
    case 'assets/gifs/wave.gif':
      return l10n.gifWave;
    default:
      return '';
  }
}

/// Full-screen animations and GIFs that play instead of the text.
class ScenesTab extends StatelessWidget {
  final ValueChanged<int> onSceneSelected;
  final ValueChanged<String> onGifSelected;
  final VoidCallback onStopped;
  final String? selectedGifPath;

  const ScenesTab({
    super.key,
    required this.onSceneSelected,
    required this.onGifSelected,
    required this.onStopped,
    this.selectedGifPath,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    // The provider also reports every frame, which changes nothing here.
    final (:playsGif, :playing, :isActive, :frameDuration) = context.select(
      (AnimationBadgeProvider animations) => (
        playsGif: animations.isGifActive,
        playing: animations.getAnimationIndex(),
        isActive: animations.isSceneActive,
        frameDuration: animations.sceneFrameDuration,
      ),
    );

    final tiles = <_SceneTile>[
      for (final gif in presetGifs)
        _SceneTile(
          key: ValueKey('gif_${gif['path']}'),
          label: localizedGifLabel(l10n, gif['path']!),
          isSelected: playsGif && selectedGifPath == gif['path'],
          onTap: () => onGifSelected(gif['path']!),
          preview: _AnimatingGifLedPreview(
              assetPath: gif['path']!, frameDuration: frameDuration),
        ),
      for (final (index, label) in [
        (9, l10n.pacman),
        (10, l10n.chevron),
        (11, l10n.diamond),
        (12, l10n.brokenHearts),
        (13, l10n.cupid),
        (14, l10n.feet),
        (15, l10n.fishKiss),
        (16, l10n.diagonal),
        (17, l10n.emergency),
        (18, l10n.beatingHearts),
        (19, l10n.fireworks),
        (20, l10n.equalizer),
        for (final item in loopAnimationItems(l10n)) (item.index, item.label),
      ])
        _SceneTile(
          key: ValueKey('ani_$index'),
          label: label,
          isSelected: playing == index,
          onTap: () => onSceneSelected(index),
          preview: _AnimatingLedPreview(
              animation: animationMap[index]!, frameDuration: frameDuration),
        ),
    ]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));

    return Column(
      children: [
        _SceneStatus(
          isActive: isActive,
          onStopped: onStopped,
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 240,
              childAspectRatio: 2.4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: tiles.length,
            itemBuilder: (context, i) => tiles[i],
          ),
        ),
      ],
    );
  }
}

/// Says what scenes do and switches the running one off.
class _SceneStatus extends StatelessWidget {
  final bool isActive;
  final VoidCallback onStopped;

  const _SceneStatus({required this.isActive, required this.onStopped});

  @override
  Widget build(BuildContext context) {
    final l10n = GetIt.instance.get<LocalizationService>().l10n;
    final hidesText =
        isActive && context.watch<InlineImageProvider>().hiddenText != null;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                hidesText ? l10n.sceneHidesText : l10n.sceneDescription,
                style: const TextStyle(fontSize: 13, color: colorTextSecondary),
              ),
            ),
            if (isActive)
              TextButton(
                onPressed: onStopped,
                style: TextButton.styleFrom(foregroundColor: colorPrimary),
                child: Text(l10n.switchOff),
              ),
          ],
        ),
      ),
    );
  }
}

class _SceneTile extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Widget preview;

  const _SceneTile({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.preview,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.small),
            side: BorderSide(
              color: isSelected ? colorPrimary : Colors.transparent,
              width: isSelected ? 1.5 : 0,
            ),
          ),
          surfaceTintColor: Colors.white,
          color: isSelected ? const Color(0xFFFFF2F2) : Colors.white,
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(6.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: preview),
                const SizedBox(height: 4),
                _TileFooter(label: label, isSelected: isSelected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TileFooter extends StatelessWidget {
  final String label;
  final bool isSelected;

  const _TileFooter({required this.label, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          isSelected
              ? Icons.stop_circle_rounded
              : Icons.play_circle_fill_rounded,
          color: colorPrimary,
          size: 16,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSelected ? colorPrimary : Colors.black87,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _AnimatingLedPreview extends StatefulWidget {
  final BadgeAnimation animation;
  final Duration frameDuration;

  const _AnimatingLedPreview(
      {required this.animation, required this.frameDuration});

  @override
  State<_AnimatingLedPreview> createState() => _AnimatingLedPreviewState();
}

class _AnimatingLedPreviewState extends State<_AnimatingLedPreview> {
  static const _rows = 11;
  static const _cols = 44;

  // Some animations keep state, which the badge preview must not share.
  late final BadgeAnimation _animation = switch (widget.animation) {
    PacmanClassicAnimation() => PacmanClassicAnimation(),
    EqualizerAnimation() => EqualizerAnimation(),
    FeetAnimation() => FeetAnimation(),
    final animation => animation,
  };
  List<List<bool>> _grid = _blank();
  int _index = 0;
  Timer? _timer;

  static List<List<bool>> _blank() =>
      List.generate(_rows, (_) => List.filled(_cols, false));

  @override
  void initState() {
    super.initState();
    _showNextFrame();
    _startTimer();
  }

  void _showNextFrame() {
    final canvas = _blank();
    _animation.processAnimation(_rows, _cols, _index++, _blank(), canvas);
    _grid = canvas;
  }

  void _startTimer() {
    _timer?.cancel();
    _timer =
        Timer.periodic(widget.frameDuration, (_) => setState(_showNextFrame));
  }

  @override
  void didUpdateWidget(_AnimatingLedPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.frameDuration != oldWidget.frameDuration) _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _LedPainter(grid: _grid));
  }
}

class _AnimatingGifLedPreview extends StatefulWidget {
  final String assetPath;
  final Duration frameDuration;

  const _AnimatingGifLedPreview(
      {required this.assetPath, required this.frameDuration});

  @override
  State<_AnimatingGifLedPreview> createState() =>
      _AnimatingGifLedPreviewState();
}

class _AnimatingGifLedPreviewState extends State<_AnimatingGifLedPreview> {
  final _imageUtils = ImageUtils();
  List<List<List<bool>>> _frames = [];
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadFrames();
  }

  Future<void> _loadFrames() async {
    try {
      final bytes = await rootBundle.load(widget.assetPath);
      final frames =
          _imageUtils.decodeGifFramesToBool(bytes.buffer.asUint8List());
      if (!mounted || frames.isEmpty) return;
      setState(() => _frames = frames);
      _startTimer();
    } catch (_) {}
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.frameDuration,
        (_) => setState(() => _index = (_index + 1) % _frames.length));
  }

  @override
  void didUpdateWidget(_AnimatingGifLedPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The frames may still be loading.
    if (widget.frameDuration != oldWidget.frameDuration && _frames.isNotEmpty) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_frames.isEmpty) return const SizedBox.shrink();
    return CustomPaint(painter: _LedPainter(grid: _frames[_index]));
  }
}

class _LedPainter extends CustomPainter {
  final List<List<bool>> grid;

  const _LedPainter({required this.grid});

  @override
  void paint(Canvas canvas, Size size) {
    if (grid.isEmpty || grid[0].isEmpty) return;
    final rows = grid.length;
    final cols = grid[0].length;
    final cellW = size.width / cols;
    final cellH = size.height / rows;
    final r = math.min(cellW, cellH) * 0.38;

    final onPaint = Paint()..color = const Color(0xFF5C0000);
    final offPaint = Paint()..color = const Color(0xFFEEEEEE);

    for (int row = 0; row < rows; row++) {
      for (int col = 0; col < cols; col++) {
        canvas.drawCircle(
          Offset(col * cellW + cellW / 2, row * cellH + cellH / 2),
          r,
          grid[row][col] ? onPaint : offPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LedPainter old) => old.grid != grid;
}
