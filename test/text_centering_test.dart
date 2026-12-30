import 'package:badgemagic/badge_animation/ani_down.dart';
import 'package:badgemagic/badge_animation/ani_fixed.dart';
import 'package:badgemagic/badge_animation/ani_laser.dart';
import 'package:badgemagic/badge_animation/ani_picture.dart';
import 'package:badgemagic/badge_animation/ani_snowflake.dart';
import 'package:badgemagic/badge_animation/ani_up.dart';
import 'package:badgemagic/badge_animation/animation_abstract.dart';
import 'package:badgemagic/others/badge_text_size.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/providers/font_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

const _height = 11;
const _width = 44;

/// Columns that [animation] lights at a [step] that shows the whole text.
List<int> _litColumns(BadgeAnimation animation, List<List<bool>> text,
    {int step = 0}) {
  final canvas = List.generate(_height, (_) => List.filled(_width, false));
  animation.processAnimation(_height, _width, step, text, canvas);
  return [
    for (int column = 0; column < _width; column++)
      if (canvas.any((row) => row[column])) column,
  ];
}

/// A message that is lit from the first to the last of [content] columns and
/// padded to whole bytes, as in a transfer.
List<List<bool>> _message(int content) {
  final width = (content / 8).ceil() * 8;
  return List.generate(
      _height, (_) => List.generate(width, (column) => column < content));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (animation, step) in [
    (FixedAnimation(), 0),
    (UpAnimation(), 15),
    (DownAnimation(), 15),
    (SnowFlakeAnimation(), 15),
    (PictureAnimation(), 21),
    (LaserAnimation(), 43),
  ]) {
    test('${animation.runtimeType} centers the text without its padding', () {
      for (final content in [9, 33, 38, 40]) {
        // Without the lines that sweep over the edges of the badge.
        final columns = _litColumns(animation, _message(content), step: step)
          ..removeWhere((column) => column == 0 || column == _width - 1);
        final left = columns.first;
        final right = _width - 1 - columns.last;
        expect(right - left, inInclusiveRange(0, 1), reason: '$content');
        expect(columns, hasLength(content));
      }
    });
  }

  test('Fixed text that fits on the badge is not cut off', () async {
    setupLocator();
    addTearDown(GetIt.instance.reset);
    GetIt.instance<FontProvider>().changeTextSize(BadgeTextSize.small);
    final text = hexStringToBool(
        (await Converters().messageTohex('Frederik', false)).join());
    expect(text[0].length, greaterThan(_width));

    final columns = _litColumns(FixedAnimation(), text);
    expect(columns.first, 0);
    expect(columns.last, 43);
  });
}
