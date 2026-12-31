import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/toast_utils.dart';
import 'package:badgemagic/constants.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:get_it/get_it.dart';
import 'package:badgemagic/providers/draw_badge_provider.dart';
import 'package:badgemagic/view/widgets/common_scaffold_widget.dart';
import 'package:badgemagic/view/widgets/draw_badge.dart';
import 'package:badgemagic/view/widgets/draw_shape_options_bar.dart';
import 'package:badgemagic/view/widgets/draw_tool_button.dart';
import 'package:badgemagic/view/widgets/save_clipart_name_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../providers/image_converter_provider.dart';
import '../utils/image_crop_screen.dart';

class DrawBadge extends StatefulWidget {
  final String? filename;
  final bool? isSavedCard;
  final bool? isSavedClipart;
  final List<List<int>>? badgeGrid;

  const DrawBadge({
    super.key,
    this.filename,
    this.isSavedCard = false,
    this.isSavedClipart = false,
    this.badgeGrid,
  });

  @override
  State<DrawBadge> createState() => _DrawBadgeState();
}

class _DrawBadgeState extends State<DrawBadge> {
  late final DrawBadgeProvider drawToggle =
      DrawBadgeProvider.forDrawing(widget.badgeGrid);
  bool _showShapeOptions = false;

  final l10n = GetIt.instance.get<LocalizationService>().l10n;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A square grid fits a phone held upright, a wide drawing does not.
    if (!drawToggle.isSquare) _setLandscapeOrientation();
  }

  @override
  void dispose() {
    _resetPortraitOrientation();
    drawToggle.dispose();
    super.dispose();
  }

  void _resetPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  void _setLandscapeOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeRight,
      DeviceOrientation.landscapeLeft,
    ]);
  }

  bool _isBadgeGridEmpty(List<List<int>> grid) {
    return grid.every((row) => row.every((cell) => cell == 0));
  }

  Future<void> _saveBadge(FileHelper fileHelper) async {
    List<List<int>> badgeGrid = drawToggle
        .getDrawViewGrid()
        .map((e) => e.map((e) => e ? 1 : 0).toList())
        .toList();

    if (_isBadgeGridEmpty(badgeGrid)) {
      ToastUtils().showToast(l10n.pleaseSelectClipart);
      return;
    }

    List<String> hexString = Converters.convertBitmapToLEDHex(badgeGrid, false);

    if (widget.isSavedCard!) {
      await fileHelper.updateBadgeText(widget.filename!, hexString);
    } else if (widget.isSavedClipart!) {
      await fileHelper.updateClipart(widget.filename!, badgeGrid);
    } else {
      if (!mounted) return;
      String? customName = await showSaveClipartNameDialog(context);

      if (customName == null || customName.isEmpty) {
        return;
      }

      await fileHelper.saveImageWithName(
          drawToggle.getDrawViewGrid(), customName);
    }

    await fileHelper.generateClipartCache();
    ToastUtils().showToast(l10n.clipartSavedSuccessfully);
  }

  Future<void> _importImage() async {
    final imageBytes = await ImageToBadgeConverter.pickImageBytes();
    if (imageBytes == null) return;

    if (!mounted) return;
    final croppedBytes = await showImageCropScreen(
      context,
      imageBytes,
      aspectRatio: drawToggle.cols / drawToggle.rows,
    );
    if (croppedBytes == null) return;

    final convertedGrid = ImageToBadgeConverter.convertBytesToGrid(
      croppedBytes,
      targetRows: drawToggle.rows,
      targetCols: drawToggle.cols,
    );

    if (convertedGrid != null) {
      setState(() {
        drawToggle.updateDrawViewGrid(convertedGrid);
      });
      ToastUtils().showToast(l10n.imageImportedSuccessfully);
    }
  }

  @override
  Widget build(BuildContext context) {
    FileHelper fileHelper = FileHelper();
    final l10n = GetIt.instance.get<LocalizationService>().l10n;

    return CommonScaffold(
      resizeToAvoidBottomInset: false,
      title: l10n.drawClipart,
      body: LayoutBuilder(
        builder: (context, constraints) {
          double width = constraints.maxWidth;

          // A phone held upright has no room for all tools in one row.
          final bool isNarrow = width < 600 && constraints.maxHeight > width;
          double buttonTextSize =
              isNarrow ? 12 : (width * 0.012).clamp(9.0, 14.0);
          double iconSize = isNarrow ? 24 : (width * 0.025).clamp(18.0, 26.0);
          final tools = _tools(fileHelper, iconSize, buttonTextSize);
          final int toolsPerRow = isNarrow ? 4 : tools.length;

          return Column(
            key: const Key(drawBadgeScreen),
            children: [
              const SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: drawToggle.cols / drawToggle.rows,
                      child: BMBadge(provider: drawToggle),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (int i = 0; i < tools.length; i += toolsPerRow)
                Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: isNarrow ? 8.0 : 20.0),
                  child: Row(
                    spacing: 4,
                    children: [
                      for (final tool in tools.skip(i).take(toolsPerRow))
                        Expanded(child: tool),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              if (_showShapeOptions)
                DrawShapeOptionsBar(
                  isNarrow: isNarrow,
                  selectedShape: drawToggle.selectedShape,
                  onSelect: (shape) => setState(() {
                    drawToggle.setShape(shape);
                  }),
                  iconSize: iconSize,
                  fontSize: buttonTextSize,
                ),
              const SizedBox(height: 8),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _tools(
      FileHelper fileHelper, double iconSize, double buttonTextSize) {
    return [
      DrawToolButton(
        icon: Icons.edit,
        label: l10n.draw,
        tint: drawToggle.isDrawing ? colorPrimary : colorOnSurface,
        iconSize: iconSize,
        fontSize: buttonTextSize,
        onPressed: () => setState(() {
          drawToggle.toggleIsDrawing(true);
        }),
      ),
      DrawToolButton(
        iconAsset: 'assets/icons/eraser.svg',
        label: l10n.erase,
        tint: !drawToggle.isDrawing ? colorPrimary : colorOnSurface,
        iconSize: iconSize,
        fontSize: buttonTextSize,
        onPressed: () => setState(() {
          drawToggle.toggleIsDrawing(false);
        }),
      ),
      DrawToolButton(
        icon: Icons.refresh,
        label: l10n.reset,
        tint: colorOnSurface,
        iconSize: iconSize,
        fontSize: buttonTextSize,
        onPressed: () => setState(() {
          drawToggle.resetDrawViewGrid();
        }),
      ),
      DrawToolButton(
        icon: Icons.save,
        label: l10n.save,
        tint: colorOnSurface,
        iconSize: iconSize,
        fontSize: buttonTextSize,
        onPressed: () => _saveBadge(fileHelper),
      ),
      DrawToolButton(
        icon: Icons.image,
        label: l10n.import,
        tint: colorOnSurface,
        iconSize: iconSize,
        fontSize: buttonTextSize,
        onPressed: _importImage,
      ),
      DrawToolButton(
        icon: Icons.category,
        label: l10n.shapes,
        tint: _showShapeOptions ? colorPrimary : colorOnSurface,
        iconSize: iconSize,
        fontSize: buttonTextSize,
        onPressed: () => setState(() {
          _showShapeOptions = !_showShapeOptions;
          if (!_showShapeOptions) {
            drawToggle.setShape(DrawShape.freehand);
          }
        }),
      ),
      AnimatedBuilder(
        animation: drawToggle,
        builder: (context, _) {
          final bool canUndo = drawToggle.canUndo;
          return DrawToolButton(
            icon: Icons.undo,
            label: l10n.undo,
            tint: canUndo ? colorOnSurface : colorDisabled,
            iconSize: iconSize,
            fontSize: buttonTextSize,
            onPressed: canUndo ? () => drawToggle.undo() : null,
          );
        },
      ),
      AnimatedBuilder(
        animation: drawToggle,
        builder: (context, _) {
          final bool canRedo = drawToggle.canRedo;
          return DrawToolButton(
            icon: Icons.redo,
            label: l10n.redo,
            tint: canRedo ? colorOnSurface : colorDisabled,
            iconSize: iconSize,
            fontSize: buttonTextSize,
            onPressed: canRedo ? drawToggle.redo : null,
          );
        },
      ),
    ];
  }
}
