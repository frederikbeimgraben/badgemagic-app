import 'dart:math' as math;

import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/saved_badge_provider.dart';
import 'package:badgemagic/view/widgets/animated_badge.dart';
import 'package:badgemagic/view/widgets/badge_paint.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Shows a saved badge on LEDs, either still or as it plays on the badge.
class SavedBadgePreview extends StatelessWidget {
  final Map<String, dynamic> badge;
  final bool isPlaying;

  const SavedBadgePreview({
    super.key,
    required this.badge,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    if (isPlaying) {
      return ChangeNotifierProvider(
        key: ObjectKey(badge),
        create: (context) {
          final animation = AnimationBadgeProvider();
          context
              .read<SavedBadgeProvider>()
              .savedBadgeAnimation(badge, animation);
          return animation;
        },
        child: const AnimationBadge(),
      );
    }
    return AspectRatio(
      aspectRatio: 3.2,
      child: CustomPaint(painter: BadgePaint(grid: stillBadgeGrid(badge))),
    );
  }
}

/// Returns the 11 rows of 44 LEDs that best show [badge] without movement:
/// short content in the middle, or the start of longer content.
List<List<bool>> stillBadgeGrid(Map<String, dynamic> badge) {
  const rows = 11;
  const columns = 44;
  final grid = List.generate(rows, (_) => List.filled(columns, false));
  final List<List<bool>> content;
  try {
    content =
        hexStringToBool((badge['messages'][0]['text'] as List<dynamic>).join());
  } catch (e) {
    logger.w('Could not read the saved badge for its preview: $e');
    return grid;
  }

  final width = content.map((row) => row.length).reduce(math.max);
  bool isLit(int column) =>
      content.any((row) => column < row.length && row[column]);
  var start = 0;
  while (start < width && !isLit(start)) {
    start++;
  }
  var end = width;
  while (end > start && !isLit(end - 1)) {
    end--;
  }

  final offset = math.max(0, (columns - (end - start)) ~/ 2);
  for (var row = 0; row < rows; row++) {
    for (var column = start;
        column < math.min(end, content[row].length) &&
            column - start + offset < columns;
        column++) {
      grid[row][column - start + offset] = content[row][column];
    }
  }
  return grid;
}
