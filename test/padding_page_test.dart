import 'package:badgemagic/badge_animation/ani_down.dart';
import 'package:badgemagic/badge_animation/ani_fixed.dart';
import 'package:badgemagic/badge_animation/ani_laser.dart';
import 'package:badgemagic/badge_animation/ani_picture.dart';
import 'package:badgemagic/badge_animation/ani_snowflake.dart';
import 'package:badgemagic/badge_animation/ani_up.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:badgemagic/others/custom_transfers/frame_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Modes in which the open firmware shows a wide text page by page.
const pagedModes = [
  Mode.up,
  Mode.down,
  Mode.fixed,
  Mode.snowflake,
  Mode.picture,
  Mode.laser,
];

void main() {
  /// A text of [content] columns in a message of [width] columns. The last
  /// column of the text is lit in every row.
  Message text(int content, int width,
      {Mode mode = Mode.fixed, bool inverted = false}) {
    final grid = List.generate(
        11,
        (y) => List.generate(
            width,
            (x) =>
                (x < content && (x == content - 1 || (x + y) % 3 == 0)) !=
                inverted));
    return Message(
      text: Converters.convertBitmapToLEDHex(boolToIntBitmap(grid), false),
      flash: true,
      marquee: true,
      speed: Speed.five,
      mode: mode,
    );
  }

  List<List<bool>> gridOf(Message message) =>
      hexStringToBool(message.text.join());

  /// The pages that the open firmware shows.
  List<List<List<bool>>> pagesOf(Message message) {
    final grid = gridOf(message);
    return [
      for (int start = 0; start < grid.first.length; start += 44)
        [for (final row in grid) row.skip(start).take(44).toList()],
    ];
  }

  Message forOpenFirmware(Message message) =>
      messageForBadge(message, frameWidth: openFirmwareFrameWidth);

  test('A text that nearly fills the badge has no empty page', () {
    for (final mode in pagedModes) {
      for (int content = 41; content <= 44; content++) {
        final message = text(content, 48, mode: mode);
        final sent = forOpenFirmware(message);
        final pages = pagesOf(sent);
        final offset = (44 - content) ~/ 2;
        expect(pages, hasLength(2));
        expect(pages.first, pages.last, reason: '$mode $content');
        expect(
            pages.first,
            [
              for (final row in gridOf(message))
                [
                  ...List.filled(offset, false),
                  ...row.take(content),
                  ...List.filled(44 - content - offset, false),
                ],
            ],
            reason: '$mode $content');
        expect(sent.mode, mode);
        expect(sent.speed, Speed.five);
        expect(sent.flash && sent.marquee, isTrue);
      }
    }
  });

  test('An inverted text has no page with only its padding', () {
    final message = text(43, 48, inverted: true);
    final pages = pagesOf(forOpenFirmware(message));
    expect(pages, hasLength(2));
    for (final page in pages) {
      expect(page, [for (final row in gridOf(message)) row.sublist(0, 44)]);
    }
  });

  test('Two full pages are sent once', () {
    final message = text(87, 96);
    final sent = gridOf(forOpenFirmware(message));
    expect(sent, [for (final row in gridOf(message)) row.sublist(0, 88)]);
  });

  test('Other messages do not change', () {
    for (final message in [
      text(40, 40),
      text(45, 48),
      text(43, 48, mode: Mode.left),
      text(43, 48, mode: Mode.right),
      Message(text: [], mode: Mode.fixed),
    ]) {
      expect(forOpenFirmware(message), same(message));
    }
    final message = text(43, 48);
    expect(messageForBadge(message, frameWidth: manufacturerFrameWidth),
        same(message));
  });

  test('The preview has no empty page', () {
    final padded = gridOf(text(43, 48));
    final exact = [for (final row in padded) row.sublist(0, 44)];
    for (final animation in [
      UpAnimation(),
      DownAnimation(),
      FixedAnimation(),
      SnowFlakeAnimation(),
      PictureAnimation(),
      LaserAnimation(),
    ]) {
      for (int index = 0; index < 200; index++) {
        final canvas = blankFrame(), expected = blankFrame();
        animation.processAnimation(11, 44, index, padded, canvas);
        animation.processAnimation(11, 44, index, exact, expected);
        expect(canvas, expected, reason: '$animation $index');
      }
    }
  });
}
