import 'package:badgemagic/badge_animation/ani_down.dart';
import 'package:badgemagic/badge_animation/ani_fixed.dart';
import 'package:badgemagic/badge_animation/ani_laser.dart';
import 'package:badgemagic/badge_animation/ani_picture.dart';
import 'package:badgemagic/badge_animation/ani_snowflake.dart';
import 'package:badgemagic/badge_animation/ani_up.dart';
import 'package:badgemagic/communication/datagenerator.dart';
import 'package:badgemagic/models/data.dart';
import 'package:badgemagic/models/messages.dart';
import 'package:badgemagic/models/mode.dart';
import 'package:badgemagic/models/speed.dart';
import 'package:badgemagic/others/byte_array_utils.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/custom_transfers/common.dart';
import 'package:badgemagic/others/custom_transfers/frame_transfer.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:universal_ble/universal_ble.dart';

/// Modes in which the open firmware shows a wide text page by page.
const pagedModes = [
  Mode.up,
  Mode.down,
  Mode.fixed,
  Mode.animation,
  Mode.snowflake,
  Mode.picture,
  Mode.laser,
];

void main() {
  /// A text of [content] columns in a message of [width] columns. The last
  /// column of the text is lit in every row.
  Message text(int content, int width, {Mode mode = Mode.fixed}) {
    final grid = List.generate(
        11,
        (y) => List.generate(width,
            (x) => x < content && (x == content - 1 || (x + y) % 3 == 0)));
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

  Message forOpenFirmware(Message message) => messageForBadge(message,
      frameWidth: openFirmwareFrameWidth, isOpenFirmware: true);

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

  test('Two full pages are sent once', () {
    final message = text(87, 96);
    final sent = gridOf(forOpenFirmware(message));
    expect(sent, [for (final row in gridOf(message)) row.sublist(0, 88)]);
  });

  test('Three pages are sent twice', () {
    final message = text(130, 136);
    final pages = pagesOf(forOpenFirmware(message));
    expect(pages, hasLength(6));
    expect(pages.sublist(3), pages.sublist(0, 3));
    expect(pages.sublist(0, 3), pagesOf(message).sublist(0, 3));
  });

  test('Other messages do not change', () {
    for (final message in [
      text(40, 40),
      text(45, 48),
      text(43, 48, mode: Mode.left),
      text(43, 48, mode: Mode.right),
      // More pages than a badge can surely play.
      text(44 * 23, 44 * 23 + 4),
      Message(text: [], mode: Mode.fixed),
      // Damaged files.
      Message(text: ['abc'], mode: Mode.fixed),
      Message(text: ['[00ff]'], mode: Mode.fixed),
      Message(text: ['00' * 50], mode: Mode.fixed),
    ]) {
      expect(forOpenFirmware(message), same(message));
    }
    final message = text(43, 48);
    for (final width in [openFirmwareFrameWidth, manufacturerFrameWidth]) {
      expect(messageForBadge(message, frameWidth: width, isOpenFirmware: false),
          same(message));
    }
  });

  test('Only a badge known to have the open firmware gets the change',
      () async {
    setupLocator();
    addTearDown(GetIt.instance.reset);
    final manager = DataTransferManager(Data(messages: [text(43, 48)]));
    Future<int> columns() async {
      final bytes = (await manager.generateDataChunk()).expand((b) => b);
      // The first size in the header, in blocks of 8 columns.
      return bytes.elementAt(17) * 8;
    }

    // USB.
    expect(await columns(), 48);
    // Live updates only tell the kind of badge.
    manager.isNextGenBadge = true;
    expect(await columns(), 88);
    manager.isNextGenBadge = null;
    manager.connectedDevice = BleDevice(deviceId: 'a', name: 'LSLED');
    expect(await columns(), 48);
    manager.isNextGenBadge = true;
    expect(await columns(), 88);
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
